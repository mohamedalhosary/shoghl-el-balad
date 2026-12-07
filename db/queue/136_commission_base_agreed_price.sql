-- 136_commission_base_agreed_price.sql
--
-- قرار محمد (٦ ديسمبر ٢٠٢٦ · ٥:٥٠ م و٦:١٩ م): العمولة ١٠٪ على السعر المتفق عليه، مش على المبلغ المحصّل.
-- الثغرة اللي بيقفلها الملف: أي مسار بيقلّل «المبلغ المحصّل» بيقلّل العمولة معاه.
--
-- ١) وعاء العمولة بقى مقفول على السعر المتفق عليه: أي إدخال أو تعديل بيحاول يقلّله بيرجع تلقائيًا
--    للسعر المتفق عليه وبيتسجل في التدقيق. الاستثناء الوحيد: تصحيح إداري صريح (مدير + علامة app.commission_adjust).
-- ٢) فرق التحصيل (متفق 200 / محصّل 150) بيتسجل في جدول مستقل + التدقيق، ومتاح للوحة بقراءة واحدة.
-- ٣) تقرير بالصفوف القديمة اللي اتحسبت على المحصّل، بالفرق بالجنيه — من غير أي تعديل عليها.
--
-- مفيش توقيع دالة اتغيّر. مفيش دالة اتشالت. الدالة svc_commission_immutable اتحدّث جسمها بس
-- (نفس الاسم والتوقيع ونفس القفل على النسبة)، ومعاها حرس بيتأكد إن النسخة الحية هي المتوقعة.

begin;

create temp table if not exists _r136 (ord integer, item text, result text, detail text);
truncate _r136;

-- ═══ ٠) حرس ═══
do $$
declare v text;
begin
  select p.prosrc into v from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_is_admin' and p.pronargs = 0;
  if v is null then raise exception '136: svc_is_admin() مش موجودة'; end if;

  select p.prosrc into v from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_commission_immutable' and p.pronargs = 0;
  if v is null then raise exception '136: svc_commission_immutable() مش موجودة'; end if;
  if v not like '%app.commission_adjust%' or v not like '%مقفولة%' then
    raise exception '136: جسم svc_commission_immutable الحالي مختلف عن المتوقع — التنفيذ متوقف';
  end if;

  if not exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_commissions' and column_name='base_amount') then
    raise exception '136: svc_commissions.base_amount مش موجود';
  end if;
  if not exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_orders' and column_name='agreed_price') then
    raise exception '136: svc_orders.agreed_price مش موجود';
  end if;
  if not exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_collections' and column_name='commission_id') then
    raise exception '136: svc_collections.commission_id مش موجود';
  end if;
end $$;

-- ═══ ١) السعر المتفق عليه: مصدر واحد للوعاء ═══
create or replace function public.svc_commission_base_price(p_order uuid)
returns numeric language sql stable security definer set search_path to 'public','pg_temp' as $f$
  select coalesce(
    (select nullif(o.agreed_price, 0) from public.svc_orders o where o.id = p_order),
    (select nullif(o.final_price, 0)  from public.svc_orders o where o.id = p_order),
    (select nullif(j.agreed_price, 0) from public.svc_jobs j where j.order_id = p_order and j.agreed_price is not null limit 1)
  );
$f$;
revoke all on function public.svc_commission_base_price(uuid) from public, anon;
grant execute on function public.svc_commission_base_price(uuid) to authenticated;

-- ═══ ٢) قفل الوعاء: التعديل (نفس اسم الدالة والتوقيع) ═══
create or replace function public.svc_commission_immutable()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_agreed numeric; v_amt numeric; v_before jsonb; v_pinned boolean := false;
begin
  -- تصحيح إداري صريح: مدير + العلامة. ده المسار الوحيد اللي مسموح يغيّر الوعاء.
  if coalesce(current_setting('app.commission_adjust', true), '') = 'on'
     and coalesce(public.svc_is_admin(), false) then
    return new;
  end if;

  v_agreed := public.svc_commission_base_price(new.order_id);
  if v_agreed is not null and v_agreed > 0 then
    if new.status = 'waived' then
      v_amt := 0;
    else
      v_amt := public.svc_money_round(v_agreed * coalesce(new.rate, 0));
    end if;
    if new.base_amount <> v_agreed or new.amount <> v_amt then
      v_before := jsonb_build_object('base_amount', new.base_amount, 'amount', new.amount, 'rate', new.rate);
      new.base_amount := v_agreed;
      new.amount := v_amt;
      v_pinned := true;
      perform public.svc_audit_write('commission_base_pinned', 'commission', new.id::text, v_before,
        jsonb_build_object('base_amount', v_agreed, 'amount', v_amt, 'rate', new.rate),
        'العمولة على السعر المتفق عليه: الوعاء اترجّع من ' || coalesce(v_before->>'base_amount', '-')
        || ' لـ ' || v_agreed::text);
    end if;
  end if;

  if v_pinned then
    return new;
  end if;

  -- اللي فاضل زي الأول: أي تغيير في الوعاء أو النسبة أو المبلغ ممنوع
  if new.base_amount <> old.base_amount or new.rate <> old.rate or new.amount <> old.amount then
    raise exception 'قيمة العمولة محسوبة ومقفولة: مينفعش تتعدل' using errcode = 'P0001';
  end if;
  return new;
end $f$;

-- ═══ ٣) نفس القفل وقت الإدخال ═══
create or replace function public.svc_commission_pin_insert()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_agreed numeric; v_amt numeric; v_before jsonb;
begin
  if coalesce(current_setting('app.commission_adjust', true), '') = 'on'
     and coalesce(public.svc_is_admin(), false) then
    return new;
  end if;

  v_agreed := public.svc_commission_base_price(new.order_id);
  if v_agreed is null or v_agreed <= 0 then return new; end if;

  if new.status = 'waived' then
    v_amt := 0;
  else
    v_amt := public.svc_money_round(v_agreed * coalesce(new.rate, 0));
  end if;

  if new.base_amount = v_agreed and new.amount = v_amt then
    return new;
  end if;

  v_before := jsonb_build_object('base_amount', new.base_amount, 'amount', new.amount, 'rate', new.rate);
  new.base_amount := v_agreed;
  new.amount := v_amt;
  perform public.svc_audit_write('commission_base_pinned', 'commission', coalesce(new.id::text, new.job_id::text),
    v_before, jsonb_build_object('base_amount', v_agreed, 'amount', v_amt, 'rate', new.rate),
    'العمولة على السعر المتفق عليه: الوعاء اتظبط من ' || coalesce(v_before->>'base_amount', '-')
    || ' لـ ' || v_agreed::text);
  return new;
end $f$;

drop trigger if exists svc_commission_pin_ins on public.svc_commissions;
create trigger svc_commission_pin_ins before insert on public.svc_commissions
  for each row execute function public.svc_commission_pin_insert();

-- ═══ ٤) فروق التحصيل ═══
create table if not exists public.svc_collection_gaps (
  id                uuid primary key default gen_random_uuid(),
  collection_id     uuid not null,
  job_id            uuid,
  order_id          uuid,
  provider_id       uuid,
  agreed_amount     numeric(12,2) not null,
  collected_amount  numeric(12,2) not null,
  gap_amount        numeric(12,2) not null,
  commission_amount numeric(12,2),
  kind              text not null default 'shortfall',
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  constraint svc_collection_gaps_uq unique (collection_id),
  constraint svc_collection_gaps_kind_chk check (kind in ('shortfall','over'))
);
create index if not exists svc_collection_gaps_order_idx on public.svc_collection_gaps(order_id, created_at desc);

alter table public.svc_collection_gaps enable row level security;
revoke all on public.svc_collection_gaps from public, anon, authenticated;

create or replace function public.svc_collection_gap_trg()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_agreed numeric; v_comm numeric; v_gap numeric; v_kind text;
begin
  -- commission_id مش null = تحصيل عمولة إداري، مش تحصيل مزوّد من العميل
  if new.commission_id is not null then return new; end if;

  if new.status not in ('pending', 'approved') then
    delete from public.svc_collection_gaps where collection_id = new.id;
    return new;
  end if;

  v_agreed := public.svc_commission_base_price(new.order_id);
  if v_agreed is null or v_agreed <= 0 then return new; end if;

  if new.amount = v_agreed then
    delete from public.svc_collection_gaps where collection_id = new.id;
    return new;
  end if;

  v_gap := public.svc_money_round(v_agreed - new.amount);
  v_kind := case when new.amount < v_agreed then 'shortfall' else 'over' end;
  select c.amount into v_comm from public.svc_commissions c
   where c.order_id = new.order_id order by c.created_at desc limit 1;

  insert into public.svc_collection_gaps(collection_id, job_id, order_id, provider_id, agreed_amount,
         collected_amount, gap_amount, commission_amount, kind)
  values (new.id, new.job_id, new.order_id, new.provider_id, v_agreed, new.amount, v_gap, v_comm, v_kind)
  on conflict (collection_id) do update
     set collected_amount = excluded.collected_amount, gap_amount = excluded.gap_amount,
         commission_amount = excluded.commission_amount, kind = excluded.kind, updated_at = now();

  if tg_op = 'INSERT' then
    perform public.svc_audit_write('collection_gap', 'collection', new.id::text, null,
      jsonb_build_object('agreed', v_agreed, 'collected', new.amount, 'gap', v_gap, 'kind', v_kind,
                         'commission_on_agreed', v_comm),
      'فرق تحصيل مسجّل — العمولة بتتحسب على السعر المتفق عليه');
  elsif old.status is distinct from new.status then
    perform public.svc_audit_write('collection_gap', 'collection', new.id::text, null,
      jsonb_build_object('agreed', v_agreed, 'collected', new.amount, 'gap', v_gap, 'kind', v_kind,
                         'status', new.status),
      'تحديث حالة التحصيل — فرق التحصيل اتحدّث');
  end if;
  return new;
end $f$;

drop trigger if exists svc_collection_gap_aiu on public.svc_collections;
create trigger svc_collection_gap_aiu after insert or update of amount, status on public.svc_collections
  for each row execute function public.svc_collection_gap_trg();

-- ═══ ٥) قراءة للوحة ═══
create or replace function public.svc_admin_collection_gaps_list(p_limit integer default 200)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_items jsonb; v_sum jsonb;
begin
  perform public.svc_require_permission('finance.read');
  select coalesce(jsonb_agg(x), '[]'::jsonb) into v_items from (
    select g.id, g.order_id, o.code as order_code, g.provider_id, g.agreed_amount, g.collected_amount,
           g.gap_amount, g.commission_amount, g.kind, g.created_at
      from public.svc_collection_gaps g
      left join public.svc_orders o on o.id = g.order_id
     order by g.created_at desc
     limit greatest(1, least(coalesce(p_limit, 200), 1000))
  ) x;
  select jsonb_build_object(
           'count', count(*),
           'shortfall_total', public.svc_money_round(coalesce(sum(gap_amount) filter (where kind = 'shortfall'), 0)),
           'over_total', public.svc_money_round(coalesce(sum(gap_amount) filter (where kind = 'over'), 0))
         ) into v_sum
    from public.svc_collection_gaps;
  return jsonb_build_object('ok', true, 'summary', v_sum, 'items', v_items);
end $f$;
revoke all on function public.svc_admin_collection_gaps_list(integer) from public, anon;
grant execute on function public.svc_admin_collection_gaps_list(integer) to authenticated;

insert into _r136 values (20, '١) القفل على السعر المتفق عليه', 'PASS',
  'svc_commission_immutable اتحدّث (تعديل) + svc_commission_pin_ins (إدخال) + svc_commission_base_price هي مصدر الوعاء');

-- ═══ ٦) الصفوف القديمة اللي اتحسبت على المحصّل (قراءة بس) ═══
insert into _r136
select 30, '٢) صفوف قديمة على طريقة المحصّل', 'معلومة',
       coalesce(n, 0)::text || ' صف · ناقص من الوعاء: ' || coalesce(d_base, 0)::text
       || ' ج.م · ناقص من العمولة: ' || coalesce(d_comm, 0)::text || ' ج.م'
from (
  select count(*) as n,
         public.svc_money_round(sum(o.agreed_price - c.base_amount)) as d_base,
         public.svc_money_round(sum(public.svc_money_round(o.agreed_price * c.rate) - c.amount)) as d_comm
    from public.svc_commissions c
    join public.svc_orders o on o.id = c.order_id
   where c.status <> 'waived' and o.agreed_price is not null and o.agreed_price > 0
     and c.base_amount <> o.agreed_price
) s;

insert into _r136
select 31, '٢ب) أعلى ٥ فروق', 'معلومة',
       coalesce((select string_agg(t.code || ' (' || t.base_amount::text || ' < ' || t.agreed_price::text || ')', ' · ')
                   from (select o.code, c.base_amount, o.agreed_price
                           from public.svc_commissions c
                           join public.svc_orders o on o.id = c.order_id
                          where c.status <> 'waived' and o.agreed_price is not null and o.agreed_price > 0
                            and c.base_amount <> o.agreed_price
                          order by (o.agreed_price - c.base_amount) desc
                          limit 5) t), 'مفيش');

-- ═══ ٧) تحقق حي ═══
do $$
declare
  prov uuid; res_user uuid; svc uuid; cat uuid; vil uuid; ar uuid; adm uuid;
  o uuid; j uuid; cid uuid; v_base numeric; v_amt numeric; v_gap numeric; v_kind text; v_err text;
begin
  begin
    select p.id, p.user_id into prov, res_user from public.svc_providers p
     where p.user_id is not null order by p.is_test, p.created_at limit 1;
    select s.id, s.category_id into svc, cat from public.svc_services s
      join public.svc_categories c on c.id = s.category_id
     where s.is_active and c.status = 'active' order by s.name_ar limit 1;
    select v.id, v.area_id into vil, ar from public.svc_villages v
      join public.svc_areas a on a.id = v.area_id where v.is_active and a.is_open order by v.name_ar limit 1;
    select a.user_id into adm from public.svc_admins a where a.level = 'super' limit 1;
    if prov is null or svc is null or vil is null or adm is null then raise exception 'فيكستشر ناقص'; end if;

    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('V136' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'تحقق 136', 'direct', 'completed', 200, true) returning id into o;
    insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status)
    values ('V136J' || substr(replace(gen_random_uuid()::text,'-',''),1,8), o, res_user, prov, svc, vil, 200, 'completed')
    returning id into j;

    insert into public.svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status)
    values (j, o, prov, 150, 0.10, 15, 'pending') returning id into cid;
    select base_amount, amount into v_base, v_amt from public.svc_commissions where id = cid;
    if v_base <> 200 or v_amt <> 20 then
      raise exception '(أ) التثبيت وقت الإدخال فشل: الوعاء % والعمولة %', v_base, v_amt;
    end if;

    update public.svc_commissions set base_amount = 150, amount = 15 where id = cid;
    select base_amount, amount into v_base, v_amt from public.svc_commissions where id = cid;
    if v_base <> 200 or v_amt <> 20 then
      raise exception '(ب) تعديل الوعاء عدّى: % / %', v_base, v_amt;
    end if;

    insert into public.svc_collections(job_id, order_id, provider_id, amount, method, submitted_by, status, is_test)
    values (j, o, prov, 150, 'cash', prov, 'pending', true);
    select gap_amount, kind into v_gap, v_kind from public.svc_collection_gaps where order_id = o;
    if v_gap is null then raise exception '(ج) مفيش صف فرق تحصيل'; end if;
    if v_gap <> 50 or v_kind <> 'shortfall' then raise exception '(ج) الفرق % من نوع %', v_gap, v_kind; end if;
    select amount into v_amt from public.svc_commissions where id = cid;
    if v_amt <> 20 then raise exception '(ج) العمولة اتغيرت بعد التحصيل: %', v_amt; end if;

    perform set_config('request.jwt.claims',
      json_build_object('sub', adm, 'role', 'authenticated')::text, true);
    perform set_config('app.commission_adjust', 'on', true);
    update public.svc_commissions set base_amount = 180, amount = 18 where id = cid;
    perform set_config('app.commission_adjust', '', true);
    select base_amount, amount into v_base, v_amt from public.svc_commissions where id = cid;
    if v_base <> 180 or v_amt <> 18 then
      raise exception '(د) التصحيح الإداري اتقفل: % / %', v_base, v_amt;
    end if;
    perform set_config('request.jwt.claims', '', true);

    update public.svc_commissions set status = 'waived' where id = cid;
    select base_amount, amount into v_base, v_amt from public.svc_commissions where id = cid;
    if v_base <> 200 or v_amt <> 0 then
      raise exception '(هـ) الإعفاء غلط: % / %', v_base, v_amt;
    end if;

    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then v_err := sqlerrm; end if;
  end;

  if v_err is null then
    insert into _r136 values (40, '٣) تحقق حي', 'PASS',
      'إدخال بوعاء 150 اترجّع 200/20 · تعديل للتقليل اترجّع · تحصيل 150 من 200 عمل فرق 50 والعمولة فضلت 20 · تصحيح إداري شغّال · إعفاء 200/0');
  else
    insert into _r136 values (40, '٣) تحقق حي', 'FAIL', v_err);
  end if;
end $$;

-- ═══ ٨) الحكم ═══
do $$
declare n_pass int; n_fail int; n_other int;
begin
  select count(*) filter (where result = 'PASS'),
         count(*) filter (where result = 'FAIL'),
         count(*) filter (where result <> 'PASS' and result <> 'FAIL')
    into n_pass, n_fail, n_other from _r136;
  insert into _r136 values (90, 'النتيجة', case when n_fail = 0 then 'PASS' else 'FAIL' end,
    'نجح ' || n_pass || ' · فشل ' || n_fail || ' · معلومة ' || n_other);
end $$;

commit;

select item as "البند", result as "النتيجة", detail as "التفصيل" from _r136 order by ord;
