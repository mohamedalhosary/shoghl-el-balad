-- 110_money_regression_and_autoclose_guard.sql
--
-- ١. الشغلانة المجانية (أول ٣ لكل مزوّد) بتتسجل «مفيش عمولة» (status='waived')
--    مش «عمولة صفر» معلّقة، ومن غير أي حركة في الدفتر.
-- ٢. svc_collection_submit بترفض تحصيل على شغلانة مجانية برسالة واضحة
--    بدل ما تكسر قيد svc_collections_amount_check.
-- ٣. svc_admin_areas_autoclose مابتنفّذش غلق حقيقي خلاص — الغلق الحقيقي في v2
--    بصلاحية super admin + نص تأكيد صريح.
--
-- التوقيعات وأشكال الردود زي ما هي. الدالة v2 جديدة بالكامل.

begin;

-- ═══ حرس: الملف ده بعد 107 و108 ═══
do $$
declare a text;
begin
  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_job_settle' and p.pronargs = 1;
  if a is null then raise exception '110: svc_job_settle مش موجودة'; end if;
  if a not like '%svc_commission_rate_for%' then
    raise exception '110: نفّذ 108 الأول (svc_job_settle مش النسخة المتوقعة)';
  end if;

  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_collection_submit' and p.pronargs = 7;
  if a is null then raise exception '110: svc_collection_submit مش موجودة'; end if;

  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_admin_areas_autoclose' and p.pronargs = 1;
  if a is null then raise exception '110: svc_admin_areas_autoclose مش موجودة'; end if;
  if a not like '%areas_autoclose%' then
    raise exception '110: نسخة svc_admin_areas_autoclose الحية مختلفة عن المتوقع — التنفيذ متوقف';
  end if;
end $$;

-- ═══ ١) التسوية: المجانية = waived ═══
create or replace function public.svc_job_settle(p_job uuid)
returns uuid
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare j svc_jobs; base numeric; rate numeric; amt numeric; st text;
begin
  select * into j from svc_jobs where id = p_job;
  if j.id is null then return null; end if;
  base := coalesce(nullif(j.agreed_price, 0), j.final_price, j.collected_amount, 0);
  rate := public.svc_commission_rate_for(j.provider_id, j.id);
  amt := public.svc_commission_for_provider(j.provider_id, base, j.id);
  -- 110: الشغلانة المجانية بتتسجل «مفيش عمولة» مش عمولة صفر معلّقة.
  st := case when amt > 0 then 'pending' else 'waived' end;
  insert into svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status, due_at)
  values (j.id, j.order_id, j.provider_id, base, rate, amt, st,
          case when amt > 0 then now() + interval '14 days' else null end)
  on conflict (job_id) do update set base_amount = excluded.base_amount, rate = excluded.rate, amount = excluded.amount
    where svc_commissions.status = 'pending' and svc_commissions.amount <> excluded.amount;
  insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
  values ('job_value', j.id, j.order_id, j.provider_id, j.resident_id, base, 'in', 'direct', 'job:' || j.id || ':value', auth.uid())
  on conflict (idempotency_key) do nothing;
  if amt > 0 then
    insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
    values ('commission', j.id, j.order_id, j.provider_id, j.provider_id, amt, 'out', 'accrual', 'job:' || j.id || ':commission', auth.uid())
    on conflict (idempotency_key) do nothing;
  end if;
  return (select id from svc_commissions where job_id = j.id);
end $function$;

-- ═══ ٢) التحصيل: مفيش تحصيل على شغلانة مجانية ═══
CREATE OR REPLACE FUNCTION public.svc_collection_submit(p_job uuid, p_amount numeric, p_method text, p_reference text DEFAULT NULL::text, p_proof_path text DEFAULT NULL::text, p_note text DEFAULT NULL::text, p_collected_amount numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs; cid uuid; cidc uuid; amt numeric; camt numeric; cst text;
begin
  select * into j from svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة' using errcode = 'P0001'; end if;
  if not svc_is_admin() then
    if svc_my_provider_id() is distinct from j.provider_id then raise exception 'المزوّد بس اللي يسجل التحصيل' using errcode = 'P0001'; end if;
  end if;
  if public.svc_dispute_open_for(j.id, j.order_id) then
    raise exception 'فيه نزاع مفتوح على الشغلانة — التحصيل موقوف لحد قرار الإدارة' using errcode = 'P0001';
  end if;
  if j.status <> 'completed' then raise exception 'التحصيل بيتسجل بعد إتمام الشغلانة' using errcode = 'P0001'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'المبلغ لازم يكون أكبر من صفر' using errcode = 'P0001'; end if;
  if p_method not in ('cash','instapay','vodafone_cash','bank_transfer','wallet','other') then raise exception 'طريقة دفع غير معروفة' using errcode = 'P0001'; end if;
  if p_proof_path is null or p_proof_path = '' then raise exception 'إثبات التحصيل مطلوب (صورة أو ملف)' using errcode = 'P0001'; end if;
  select id, amount, status into cidc, camt, cst from svc_commissions where job_id = j.id;
  -- 110: الشغلانة اللي مالهاش عمولة (أول ٣ مجانية) مفيش عليها حاجة تتحصّل.
  if cidc is not null and (coalesce(camt, 0) = 0 or cst = 'waived') then
    raise exception 'الشغلانة دي مجانية — مفيش عمولة تتحصّل' using errcode = 'P0001';
  end if;
  if p_collected_amount is not null then
    if p_collected_amount <= 0 then raise exception 'المبلغ المحصل لازم يكون أكبر من صفر' using errcode = 'P0001'; end if;
    if cidc is null then raise exception 'مفيش عمولة مسجلة على الشغلانة دي' using errcode = 'P0001'; end if;
    amt := camt;
  else
    amt := p_amount;
  end if;
  insert into svc_collections(job_id, order_id, provider_id, commission_id, amount, method, reference, proof_path,
      proof_note, submitted_by, is_test, collected_amount)
  values (j.id, j.order_id, j.provider_id, cidc, amt, p_method, p_reference, p_proof_path, p_note, auth.uid(), j.is_test, p_collected_amount)
  returning id into cid;
  perform svc_notify(j.resident_id, 'finance', 'تم تسجيل تحصيل', 'المزوّد سجل تحصيل عمولة ' || amt || ' جنيه في انتظار مراجعة الإدارة.', j.order_id);
  return jsonb_build_object('ok', true, 'collection_id', cid, 'status', 'pending', 'amount', amt, 'collected_amount', p_collected_amount);
end $function$;

-- ═══ ٣) الغلق الحقيقي للمناطق: v1 = تقرير بس ═══
create or replace function public.svc_admin_areas_autoclose(p_dry_run boolean default true)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  r record;
  v_rows jsonb := '[]'::jsonb;
  v_closed int := 0;
begin
  perform public.svc_require_permission('places.write');
  if p_dry_run is not true then
    raise exception 'الغلق الحقيقي مقفول من الدالة دي — استخدم svc_admin_areas_autoclose_v2 مع نص التأكيد'
      using errcode = 'P0001';
  end if;

  for r in
    select a.id, a.name_ar, a.is_open, g.name_ar as gov,
           coalesce(pc.n, 0) as providers,
           greatest(pc.last_seen, oc.last_seen) as last_seen
      from public.svc_areas a
      left join public.svc_governorates g on g.id = a.governorate_id
      left join lateral (
        select count(*) as n, max(p.updated_at) as last_seen
          from public.svc_providers p
         where p.verification_status = 'approved' and not p.is_test
           and (p.area_id = a.id
                or p.village_id in (select v.id from public.svc_villages v where v.area_id = a.id))) pc on true
      left join lateral (
        select max(o.created_at) as last_seen
          from public.svc_orders o
         where o.area_id = a.id
            or o.village_id in (select v.id from public.svc_villages v where v.area_id = a.id)) oc on true
     where not a.is_test and a.kind in ('markaz', 'city')
     order by g.sort, g.name_ar, a.sort, a.name_ar
  loop
    v_rows := v_rows || jsonb_build_object(
      'area_id', r.id,
      'name_ar', r.name_ar,
      'governorate_name', r.gov,
      'providers_count', r.providers,
      'last_seen', r.last_seen,
      'will_close', (r.is_open and r.providers = 0),
      'message', case
                   when not r.is_open then 'مقفولة بالفعل'
                   when r.providers > 0 then null
                   else 'هتتقفل: مفيهاش ولا مزوّد نشط'
                 end);
  end loop;

  return v_rows;
end $function$;

-- ═══ ٤) v2: الغلق الحقيقي — مدير عام + نص تأكيد ═══
create or replace function public.svc_admin_areas_autoclose_v2(p_dry_run boolean default true, p_confirm text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  r record;
  v_rows jsonb := '[]'::jsonb;
  v_closed int := 0;
begin
  perform public.svc_require_permission('places.write');
  if coalesce(public.svc_admin_level(), '') <> 'super' then
    raise exception 'الدالة دي للمدير العام بس' using errcode = 'P0001';
  end if;
  if p_dry_run is not true and coalesce(btrim(p_confirm), '') <> 'أقفل المناطق' then
    raise exception 'التأكيد مطلوب: ابعت النص «أقفل المناطق» في p_confirm عشان الغلق ينفّذ'
      using errcode = 'P0001';
  end if;

  for r in
    select a.id, a.name_ar, a.is_open, g.name_ar as gov,
           coalesce(pc.n, 0) as providers,
           greatest(pc.last_seen, oc.last_seen) as last_seen
      from public.svc_areas a
      left join public.svc_governorates g on g.id = a.governorate_id
      left join lateral (
        select count(*) as n, max(p.updated_at) as last_seen
          from public.svc_providers p
         where p.verification_status = 'approved' and not p.is_test
           and (p.area_id = a.id
                or p.village_id in (select v.id from public.svc_villages v where v.area_id = a.id))) pc on true
      left join lateral (
        select max(o.created_at) as last_seen
          from public.svc_orders o
         where o.area_id = a.id
            or o.village_id in (select v.id from public.svc_villages v where v.area_id = a.id)) oc on true
     where not a.is_test and a.kind in ('markaz', 'city')
     order by g.sort, g.name_ar, a.sort, a.name_ar
  loop
    v_rows := v_rows || jsonb_build_object(
      'area_id', r.id,
      'name_ar', r.name_ar,
      'governorate_name', r.gov,
      'providers_count', r.providers,
      'last_seen', r.last_seen,
      'will_close', (r.is_open and r.providers = 0),
      'message', case
                   when not r.is_open then 'مقفولة بالفعل'
                   when r.providers > 0 then null
                   else 'هتتقفل: مفيهاش ولا مزوّد نشط'
                 end);

    if r.is_open and r.providers = 0 and not p_dry_run then
      update public.svc_areas set is_open = false where id = r.id;
      update public.svc_villages set is_open = false where area_id = r.id;
      v_closed := v_closed + 1;
    end if;
  end loop;

  if not p_dry_run and v_closed > 0 then
    perform public.svc_audit_write('areas_autoclose', 'svc_areas', null, null,
      jsonb_build_object('closed', v_closed), null);
  end if;

  return v_rows;
end $function$;

grant execute on function public.svc_admin_areas_autoclose_v2(boolean, text) to authenticated;
revoke all on function public.svc_admin_areas_autoclose_v2(boolean, text) from public;

-- ═══ بلوك تحقق: دورة كاملة (إتمام → تحصيل ٤٠٠ → اعتماد → عمولة على المتفق عليه) ═══
do $$
declare
  u uuid := '11111111-1111-1111-1111-111111111101';
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  sid uuid; vid uuid; p1 uuid; u1 uuid;
  minamt numeric; rate numeric; price numeric;
  o jsonb; oid uuid; q jsonb; qa uuid; r jsonb; err text;
  jid uuid; jidF uuid; cid uuid; coll uuid; camt numeric; cst text; base numeric; camp numeric;
  need int; i int; closed_before int; closed_after int;
begin
  begin
    select coalesce(min_order_amount,150) into minamt from public.svc_settings where id = 1;
    rate := public.svc_commission_rate();
    select sv.id into sid from public.svc_services sv
      join public.svc_categories c on c.id = sv.category_id
     where sv.is_active and c.status = 'active' order by sv.name_ar limit 1;
    select v.id into vid from public.svc_villages v
      join public.svc_areas a on a.id = v.area_id
     where v.is_active and a.is_open order by v.name_ar limit 1;
    select p.id, p.user_id into p1, u1 from public.svc_providers p
     where p.verification_status = 'approved' and p.user_id is not null
     order by p.is_test, p.created_at limit 1;
    if sid is null or vid is null or p1 is null then
      raise notice '110: التحقق متخطّى — ناقص خدمة/قرية مفتوحة/مزوّد';
      raise exception using errcode = 'P0001', message = '__OK__';
    end if;

    -- ١. شغلانة على مزوّد لسه في الشريحة المجانية (أو أول شغلانة بعد ما الشريحة خلصت)
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 110: مجانية', vid, null, null, null, null, array[p1]);
    oid := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid, minamt + 100);
    qa := (q->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);
    select id into jidF from public.svc_jobs where order_id = oid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    perform public.svc_job_set_status(jidF, 'in_progress');
    perform public.svc_job_set_status(jidF, 'provider_done');
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_confirm_completion(oid);

    select amount, status into camt, cst from public.svc_commissions where job_id = jidF;
    if camt is null then raise exception 'التحقق فشل: مفيش صف عمولة للشغلانة المجانية'; end if;
    if camt = 0 and cst <> 'waived' then
      raise exception 'التحقق فشل: الشغلانة المجانية متسجلة % مش waived', cst;
    end if;
    if camt = 0 and exists (select 1 from public.svc_transactions where idempotency_key = 'job:' || jidF::text || ':commission') then
      raise exception 'التحقق فشل: الشغلانة المجانية عملت حركة عمولة في الدفتر';
    end if;

    -- تحصيل على شغلانة مجانية لازم يترفض برسالة واضحة
    if camt = 0 then
      perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
      begin
        r := public.svc_collection_submit(p_job => jidF, p_amount => 1, p_method => 'cash',
               p_proof_path => 'proof/110.jpg', p_collected_amount => 400);
        err := 'NO_ERROR';
      exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: تحصيل على شغلانة مجانية اتقبل!'; end if;
      if err not like '%مجانية%' then raise exception 'التحقق فشل: رسالة رفض التحصيل مختلفة: %', err; end if;
    end if;

    -- ٢. نكمّل الشريحة المجانية بدورات حقيقية
    need := greatest(0, 3 - (select count(*) from public.svc_commissions where provider_id = p1));
    for i in 1..need loop
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      o := public.svc_create_order(sid, 'تحقق 110: كمل الشريحة ' || i, vid, null, null, null, null, array[p1]);
      oid := (o->>'id')::uuid;
      perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
      q := public.svc_submit_quote(oid, minamt + 100);
      qa := (q->>'id')::uuid;
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      r := public.svc_accept_quote(qa);
      select id into jid from public.svc_jobs where order_id = oid;
      perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
      perform public.svc_job_set_status(jid, 'in_progress');
      perform public.svc_job_set_status(jid, 'provider_done');
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      r := public.svc_confirm_completion(oid);
    end loop;

    -- ٣. شغلانة مدفوعة: العمولة ١٠٪ من المتفق عليه
    price := 1000;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 110: مدفوعة 1000', vid, null, null, null, null, array[p1]);
    oid := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid, price);
    qa := (q->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);
    select id into jid from public.svc_jobs where order_id = oid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    perform public.svc_job_set_status(jid, 'in_progress');
    perform public.svc_job_set_status(jid, 'provider_done');
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_confirm_completion(oid);
    select id, amount, base_amount, status into cid, camt, base, cst from public.svc_commissions where job_id = jid;
    if camt <> round(price * rate, 2) or base <> price or cst <> 'pending' then
      raise exception 'التحقق فشل: عمولة الشغلانة المدفوعة amount=% base=% status=% (المتوقع % على %)',
        camt, base, cst, round(price * rate, 2), price;
    end if;
    if not exists (select 1 from public.svc_transactions where idempotency_key = 'job:' || jid::text || ':commission') then
      raise exception 'التحقق فشل: مفيش حركة عمولة في الدفتر للشغلانة المدفوعة';
    end if;

    -- ٤. تحصيل ٤٠٠ → اعتماد → العمولة collected → الإيصال مطابق
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_collection_submit(p_job => jid, p_amount => camt, p_method => 'cash',
             p_reference => 'REF-110', p_proof_path => 'proof/110b.jpg', p_collected_amount => 400);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err <> 'NO_ERROR' then raise exception 'التحقق فشل: تسجيل التحصيل اترفض — %', err; end if;
    coll := (r->>'collection_id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_admin_collection_review(p_id => coll, p_approve => true, p_note => 'اعتماد تحقق 110');
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err <> 'NO_ERROR' then raise exception 'التحقق فشل: اعتماد التحصيل اترفض — %', err; end if;
    if (select status from public.svc_commissions where id = cid) <> 'collected' then
      raise exception 'التحقق فشل: العمولة مابقتش collected بعد الاعتماد';
    end if;
    if (select collected_amount from public.svc_collections where id = coll) <> 400 then
      raise exception 'التحقق فشل: المبلغ المحصّل 400 ماتسجلش';
    end if;
    select commission_amount, commission_rate into camp, base from public.svc_receipts where order_id = oid;
    if camp is null then raise exception 'التحقق فشل: مفيش إيصال على الطلب'; end if;
    if camp <> camt then
      raise exception 'التحقق فشل: الإيصال (%) مش مطابق للعمولة (%)', camp, camt;
    end if;

    -- ٥. غلق المناطق: مستحيل من v1، ومحتاج super + تأكيد في v2
    closed_before := (select count(*) from public.svc_areas where not is_open);
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_admin_areas_autoclose(false);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'التحقق فشل: عميل عادي نفّذ غلق مناطق!'; end if;

    perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_admin_areas_autoclose(false);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'التحقق فشل: v1 نفّذت غلق حقيقي!'; end if;
    if err not like '%مقفول%' then raise exception 'التحقق فشل: رسالة v1 مختلفة: %', err; end if;

    begin
      r := public.svc_admin_areas_autoclose_v2(false, null);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%التأكيد مطلوب%' then raise exception 'التحقق فشل: v2 من غير تأكيد — %', err; end if;

    begin
      r := public.svc_admin_areas_autoclose_v2(false, 'تمام');
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%التأكيد مطلوب%' then raise exception 'التحقق فشل: v2 بتأكيد غلط — %', err; end if;

    r := public.svc_admin_areas_autoclose_v2(true, null);
    if jsonb_typeof(r) <> 'array' then raise exception 'التحقق فشل: v2 التقرير مش array'; end if;
    closed_after := (select count(*) from public.svc_areas where not is_open);
    if closed_after <> closed_before then
      raise exception 'التحقق فشل: الغلق التجريبي قفل % مركز', closed_after - closed_before;
    end if;

    raise notice '110: التحقق نجح — المجانية waived بدون دفتر، المدفوعة ١٠٪ على المتفق عليه، التحصيل ٤٠٠ اعتمد، والإيصال مطابق، والغلق الحقيقي مقفول.';
    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm = '__OK__' then
      raise notice '110: خلص التحقق ورجّع كل بياناته (مفيش أي صف اتسجل).';
    else
      raise exception '110: التحقق فشل — %', sqlerrm;
    end if;
  end;
end $$;

commit;
