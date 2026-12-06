-- 083_open_closed_areas.sql — المناطق المفتوحة/المقفولة + تسجيل الاهتمام
-- الفكرة: مكان مفيهوش مزوّدين = المستخدم بينشر ومحدش بيرد. الأفضل نقول له بصراحة
-- «لسه مشينا في مكانك» ونسجّل اهتمامه، بدل الصمت.
--
-- `svc_areas.is_open` موجود من الأول ومستخدمش للغرض ده. الملف بيستخدمه ومبيغيّرش القيد.
-- مفيش دالة موجودة اتغيّر توقيعها. مفيش منع لإنشاء الطلبات هنا — القرار ده للتطبيق
-- (بينادي `svc_area_open_status` قبل ما يفتح الفورم) أو تريجر لو محمد طلب.

begin;

-- ---------------------------------------------------------------------------
-- 1) تسجيل الاهتمام
-- ---------------------------------------------------------------------------
create table if not exists public.svc_area_interest (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  area_id uuid not null,
  note text,
  is_test boolean not null default false,
  created_at timestamp with time zone not null default now()
);

create unique index if not exists svc_area_interest_uq on public.svc_area_interest(user_id, area_id);
create index if not exists svc_area_interest_area_idx on public.svc_area_interest(area_id, created_at desc);

alter table public.svc_area_interest enable row level security;
drop policy if exists svc_area_interest_read_own on public.svc_area_interest;
create policy svc_area_interest_read_own on public.svc_area_interest for select to authenticated
  using (user_id = auth.uid());
grant select on public.svc_area_interest to authenticated;

create or replace function public.svc_area_interest_register(p_area uuid, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  v_area uuid;
begin
  if uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;

  -- لو جاله قرية/عزبة، بنسجّل الاهتمام على المركز
  select coalesce(a.parent_area_id, a.id) into v_area from public.svc_areas a where a.id = p_area;
  if v_area is null then
    select coalesce(x.area_id, x.id) into v_area from public.svc_villages x where x.id = p_area;
  end if;
  if v_area is null then
    return jsonb_build_object('ok', false, 'error', 'invalid_area');
  end if;

  insert into public.svc_area_interest(user_id, area_id, note)
  values (uid, v_area, nullif(btrim(coalesce(p_note, '')), ''))
  on conflict (user_id, area_id) do update set note = coalesce(excluded.note, public.svc_area_interest.note);

  return jsonb_build_object('ok', true, 'area_id', v_area, 'interested', true);
end $function$;

-- ---------------------------------------------------------------------------
-- 2) حالة المكان: مفتوح ولا لأ، وكام مزوّد فيه
-- ---------------------------------------------------------------------------
create or replace function public.svc_area_open_status(p_area uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  a public.svc_areas;
  v_id uuid := p_area;
  v_providers int;
  v_villages int;
  v_interest int;
  v_village_id uuid;
begin
  select * into a from public.svc_areas where id = v_id;

  if a is null then
    -- ممكن يكون قرية/عزبة في svc_villages
    select x.area_id, x.id into v_id, v_village_id from public.svc_villages x where x.id = v_id;
    if v_id is null then
      return jsonb_build_object('ok', false, 'error', 'invalid_area');
    end if;
    select * into a from public.svc_areas where id = v_id;
  end if;

  if a is null then
    return jsonb_build_object('ok', false, 'error', 'invalid_area');
  end if;

  select count(*) into v_providers
    from public.svc_providers p
   where p.verification_status = 'approved' and p.is_available
     and (p.area_id = a.id
          or (v_village_id is not null and p.village_id = v_village_id)
          or (v_village_id is null and p.village_id in (select v.id from public.svc_villages v where v.area_id = a.id)));

  select count(*) into v_villages from public.svc_villages v where v.area_id = a.id and v.is_active;
  select count(*) into v_interest from public.svc_area_interest i where i.area_id = a.id;

  return jsonb_build_object(
    'ok', true,
    'area_id', a.id,
    'name', a.name_ar,
    'kind', a.kind,
    'is_open', a.is_open,
    'providers_count', v_providers,
    'villages_count', v_villages,
    'interest_count', v_interest,
    'message', case when a.is_open then null
                    else 'لسه مشينا في المكان ده. سجّل اهتمامك وهنبلغك أول ما مزوّدين يشتغلوا فيه.' end
  );
end $function$;

-- ---------------------------------------------------------------------------
-- 3) فتح/قفل منطقة (أدمن)
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_area_set_open(p_area uuid, p_open boolean, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_before jsonb;
begin
  perform public.svc_require_permission('places.write');
  select jsonb_build_object('is_open', a.is_open) into v_before from public.svc_areas a where a.id = p_area;
  if v_before is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  update public.svc_areas set is_open = coalesce(p_open, true) where id = p_area;
  perform public.svc_audit_write('area_set_open', 'svc_areas', p_area::text, v_before,
    jsonb_build_object('is_open', p_open), nullif(btrim(coalesce(p_reason, '')), ''));
  return jsonb_build_object('ok', true, 'area_id', p_area, 'is_open', p_open);
end $function$;

-- ---------------------------------------------------------------------------
-- 4) قفل تلقائي للمناطق اللي مفيهاش مزوّدين (dry-run افتراضي)
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_areas_autoclose(p_min_providers integer default 1, p_dry_run boolean default true)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  r record;
  v_closed int := 0;
  v_list jsonb := '[]'::jsonb;
begin
  perform public.svc_require_permission('places.write');

  for r in
    select a.id, a.name_ar,
           (select count(*) from public.svc_providers p
             where p.verification_status = 'approved' and p.is_available
               and (p.area_id = a.id or p.village_id in (select v.id from public.svc_villages v where v.area_id = a.id))) as providers
      from public.svc_areas a
     where a.is_open and a.kind in ('markaz','city')
       and not a.is_test
     order by a.name_ar
  loop
    if r.providers < greatest(coalesce(p_min_providers, 1), 0) then
      v_closed := v_closed + 1;
      if jsonb_array_length(v_list) < 200 then
        v_list := v_list || jsonb_build_object('area_id', r.id, 'name', r.name_ar, 'providers', r.providers);
      end if;
      if not p_dry_run then
        update public.svc_areas set is_open = false where id = r.id;
      end if;
    end if;
  end loop;

  if not p_dry_run and v_closed > 0 then
    perform public.svc_audit_write('areas_autoclose', 'svc_areas', null, null,
      jsonb_build_object('closed', v_closed, 'min_providers', p_min_providers), null);
  end if;

  return jsonb_build_object('ok', true, 'dry_run', p_dry_run, 'to_close', v_closed, 'areas', v_list);
end $function$;

-- ---------------------------------------------------------------------------
-- 5) تقرير: عدد المزوّدين لكل مركز
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_providers_per_area()
returns jsonb
language plpgsql
stable
security definer
set search_path = 'public', 'pg_temp'
as $function$
begin
  perform public.svc_require_permission('places.read');
  return coalesce((select jsonb_agg(t order by t.providers desc, t.area) from (
    select a.id as area_id, a.name_ar as area, g.name_ar as governorate, a.is_open,
           count(distinct p.id) filter (where p.verification_status = 'approved') as providers,
           count(distinct p.id) filter (where p.verification_status = 'pending') as providers_pending,
           (select count(*) from public.svc_villages v where v.area_id = a.id) as villages,
           (select count(*) from public.svc_area_interest i where i.area_id = a.id) as interest,
           (select count(*) from public.svc_orders o
             where (o.area_id = a.id or o.village_id in (select v.id from public.svc_villages v where v.area_id = a.id))
               and o.created_at > now() - interval '30 days') as orders_30d
      from public.svc_areas a
      join public.svc_governorates g on g.id = a.governorate_id
      left join public.svc_providers p on p.area_id = a.id
                                       or p.village_id in (select v.id from public.svc_villages v where v.area_id = a.id)
     where a.kind in ('markaz','city') and not a.is_test
     group by a.id, a.name_ar, g.name_ar, a.is_open) t), '[]'::jsonb);
end $function$;

grant execute on function public.svc_area_interest_register(uuid, text) to authenticated;
grant execute on function public.svc_area_open_status(uuid) to anon, authenticated;
grant execute on function public.svc_admin_area_set_open(uuid, boolean, text) to authenticated;
grant execute on function public.svc_admin_areas_autoclose(integer, boolean) to authenticated;
grant execute on function public.svc_admin_providers_per_area() to authenticated;

commit;
