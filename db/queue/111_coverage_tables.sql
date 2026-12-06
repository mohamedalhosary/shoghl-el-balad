-- 111_coverage_tables.sql — التغطية المدفوعة (باقات المراكز)
--
-- **مش للتنفيذ قبل موافقة محمد.** الملف فيه:
--   ١. svc_coverage_plans — سلّم الأسعار (٥٠ / ٩٠ / ١٢٠ إجمالي شهري) كـseed.
--   ٢. svc_provider_coverage — تغطية المزوّد لكل مركز.
--   ٣. svc_coverage_price(extra) — سعر المستوى، للعرض في التطبيق قبل الدفع.
--   ٤. svc_provider_in_area / svc_provider_in_village — الفلترة تقرا من التغطية النشطة كمان.
--
-- قراءة الأرقام: `extra_areas` = عدد المراكز **الإضافية** فوق مركزه المجاني،
-- و`monthly_price` = **إجمالي** الاشتراك الشهري للمستوى ده (مش سعر المركز لوحده):
--   ١ إضافي (المركز التاني) = ٥٠ · ٢ إضافيين (التالت) = ٩٠ · ٣ إضافيين (الرابع) = ١٢٠
-- يعني الزيادة ٥٠ ثم ٤٠ ثم ٣٠. فوق ٣ إضافيين مفيش سعر — التطبيق يقول «كلم الإدارة».
--
-- مفيش أي كتابة على بيانات موجودة، ومفيش توقيع دالة اتغيّر.

begin;

-- ═══ ١) سلّم الأسعار ═══
create table if not exists public.svc_coverage_plans (
  extra_areas  integer primary key,
  monthly_price numeric(10,2) not null default 0,
  is_active    boolean not null default true,
  note         text,
  updated_at   timestamptz not null default now(),
  constraint svc_coverage_plans_extra_chk check (extra_areas between 0 and 20),
  constraint svc_coverage_plans_price_chk check (monthly_price >= 0)
);

insert into public.svc_coverage_plans(extra_areas, monthly_price, note) values
  (0,   0, 'المركز الأساسي بس — مجاني'),
  (1,  50, 'مركز إضافي واحد (المركز التاني) — إجمالي شهري'),
  (2,  90, 'مركزين إضافيين (المركز التالت) — إجمالي شهري'),
  (3, 120, 'تلاتة إضافيين (المركز الرابع) — إجمالي شهري')
on conflict (extra_areas) do nothing;

alter table public.svc_coverage_plans enable row level security;
drop policy if exists svc_coverage_plans_read on public.svc_coverage_plans;
create policy svc_coverage_plans_read on public.svc_coverage_plans
  for select to authenticated using (is_active or public.svc_is_admin());
grant select on public.svc_coverage_plans to authenticated;

-- ═══ ٢) تغطية المزوّد ═══
create table if not exists public.svc_provider_coverage (
  id           uuid primary key default gen_random_uuid(),
  provider_id  uuid not null references public.svc_providers(id) on delete cascade,
  area_id      uuid not null references public.svc_areas(id) on delete cascade,
  status       text not null default 'active',
  source       text not null default 'paid',
  paid_until   timestamptz,
  price_paid   numeric(10,2),
  wallet_tx_id uuid,
  started_at   timestamptz not null default now(),
  cancelled_at timestamptz,
  created_at   timestamptz not null default now(),
  constraint svc_provider_coverage_status_chk check (status in ('active','expired','cancelled')),
  constraint svc_provider_coverage_source_chk check (source in ('free_home','paid','admin_grant')),
  constraint svc_provider_coverage_uq unique (provider_id, area_id)
);

create index if not exists svc_provider_coverage_active_idx
  on public.svc_provider_coverage(area_id) where status = 'active';
create index if not exists svc_provider_coverage_provider_idx
  on public.svc_provider_coverage(provider_id);

alter table public.svc_provider_coverage enable row level security;
drop policy if exists svc_provider_coverage_read on public.svc_provider_coverage;
create policy svc_provider_coverage_read on public.svc_provider_coverage
  for select to authenticated
  using (public.svc_is_admin() or provider_id = public.svc_my_provider_id());
grant select on public.svc_provider_coverage to authenticated;

-- ═══ ٣) سعر المستوى (للعرض قبل الدفع) ═══
create or replace function public.svc_coverage_price(p_extra_areas integer)
returns numeric
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
  select p.monthly_price
    from public.svc_coverage_plans p
   where p.extra_areas = p_extra_areas and p.is_active;
$function$;

grant execute on function public.svc_coverage_price(integer) to authenticated;
revoke all on function public.svc_coverage_price(integer) from public;

-- ═══ ٤) الفلترة: التغطية النشطة بتحسب زي المركز ═══
create or replace function public.svc_provider_in_area(p_provider uuid, p_area uuid)
returns boolean
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
  select exists (
    select 1
      from public.svc_providers p
     where p.id = p_provider and p_area is not null
       and (p.area_id = p_area
            or p.village_id in (select x.id from public.svc_villages x where x.area_id = p_area)
            or exists (select 1
                         from public.svc_provider_areas pa
                         join public.svc_villages x2 on x2.id = pa.village_id
                        where pa.provider_id = p.id and x2.area_id = p_area)
            -- 111: تغطية مدفوعة/ممنوحة نشطة على المركز
            or exists (select 1
                         from public.svc_provider_coverage c
                        where c.provider_id = p.id and c.area_id = p_area
                          and c.status = 'active'
                          and (c.paid_until is null or c.paid_until > now()))));
$function$;

create or replace function public.svc_provider_in_village(p_provider uuid, p_village uuid)
returns boolean
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
  select exists (
    select 1
      from public.svc_providers p
     where p.id = p_provider and p.village_id is not null
       and (p.village_id = p_village
            or p.area_id = (select x.area_id from public.svc_villages x where x.id = p_village)
            or exists (select 1 from public.svc_provider_areas pa
                        where pa.provider_id = p.id and pa.village_id = p_village)
            -- 111: تغطية نشطة على المركز اللي القرية تابعة له
            or exists (select 1
                         from public.svc_provider_coverage c
                         join public.svc_villages xv on xv.area_id = c.area_id
                        where c.provider_id = p.id and xv.id = p_village
                          and c.status = 'active'
                          and (c.paid_until is null or c.paid_until > now()))));
$function$;

-- ═══ بلوك تحقق ═══
do $$
declare
  p1 uuid; a_home uuid; a2 uuid; n numeric; before_ok boolean;
begin
  begin
    -- السلّم
    if public.svc_coverage_price(0) <> 0 then raise exception 'التحقق فشل: المستوى ٠ = %', public.svc_coverage_price(0); end if;
    if public.svc_coverage_price(1) <> 50 then raise exception 'التحقق فشل: المستوى ١ = %', public.svc_coverage_price(1); end if;
    if public.svc_coverage_price(2) <> 90 then raise exception 'التحقق فشل: المستوى ٢ = %', public.svc_coverage_price(2); end if;
    if public.svc_coverage_price(3) <> 120 then raise exception 'التحقق فشل: المستوى ٣ = %', public.svc_coverage_price(3); end if;
    if public.svc_coverage_price(4) is not null then raise exception 'التحقق فشل: المستوى ٤ ليه سعر'; end if;

    -- تغطية نشطة = المزوّد بيظهر
    select p.id, p.area_id into p1, a_home from public.svc_providers p
     where p.verification_status = 'approved' and p.area_id is not null
     order by p.is_test, p.created_at limit 1;
    if p1 is null then
      raise notice '111: فحص الفلترة متخطّى — مفيش مزوّد عنده مركز';
    else
      if not public.svc_provider_in_area(p1, a_home) then
        raise exception 'التحقق فشل: المزوّد مش ظاهر في مركزه الأساسي';
      end if;
      select a.id into a2 from public.svc_areas a
       where a.id <> a_home
         and not public.svc_provider_in_area(p1, a.id)
       order by a.is_open desc, a.name_ar limit 1;
      if a2 is null then
        raise notice '111: مفيش مركز تاني متاح لفحص التغطية';
      else
        insert into public.svc_provider_coverage(provider_id, area_id, status, source, paid_until, price_paid)
        values (p1, a2, 'active', 'paid', now() + interval '30 days', 50);
        if not public.svc_provider_in_area(p1, a2) then
          raise exception 'التحقق فشل: التغطية النشطة مابتظهرش المزوّد في المركز';
        end if;
        update public.svc_provider_coverage set status = 'expired' where provider_id = p1 and area_id = a2;
        if public.svc_provider_in_area(p1, a2) then
          raise exception 'التحقق فشل: التغطية المنتهية لسه بتظهر المزوّد';
        end if;
        update public.svc_provider_coverage set status = 'active', paid_until = now() - interval '1 day'
         where provider_id = p1 and area_id = a2;
        if public.svc_provider_in_area(p1, a2) then
          raise exception 'التحقق فشل: تغطية عدّت مدتها لسه بتظهر المزوّد';
        end if;
      end if;
    end if;

    raise notice '111: التحقق نجح — السلّم ٥٠/٩٠/١٢٠، والتغطية النشطة بس اللي بتظهر المزوّد.';
    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm = '__OK__' then
      raise notice '111: خلص التحقق ورجّع كل بياناته.';
    else
      raise exception '111: التحقق فشل — %', sqlerrm;
    end if;
  end;
end $$;

commit;
