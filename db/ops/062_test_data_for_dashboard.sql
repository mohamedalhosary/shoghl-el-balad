-- ops/062_test_data_for_dashboard.sql — بيانات تجريبية is_test للوحة (2026-12-06)
-- idempotent: بيدور على الكود الأول قبل ما ينشئ.
select set_config('request.jwt.claims',
  json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, false);

-- 1) طلب + شغلانة جارية للوحة تجرّب زرار الإلغاء
do $$
declare oid uuid; jid uuid; svc uuid; cat uuid; pv uuid; rid uuid := '11111111-1111-1111-1111-111111111101';
begin
  select id into jid from public.svc_jobs where code = 'TEST-JOB-062';
  if jid is not null then
    raise notice 'EXISTS job=%', jid; return;
  end if;
  select id, category_id into svc, cat from public.svc_services where not is_test limit 1;
  select id into pv from public.svc_providers where is_test order by created_at limit 1;
  oid := gen_random_uuid(); jid := gen_random_uuid();
  insert into public.svc_orders(id, code, resident_id, service_id, category_id, description, photos,
         address_text, lat, lng, mode, status, estimate_max, response_deadline, is_test)
  values (oid, 'TEST-ORDER-062', rid, svc, cat, 'طلب تجريبي للوحة — is_test', '[]'::jsonb,
          'عنوان تجريبي', 30.1, 31.1, 'quotes', 'started', 300, now()+interval '7 days', true);
  insert into public.svc_jobs(id, code, order_id, resident_id, provider_id, service_id, agreed_price, status, is_test)
  values (jid, 'TEST-JOB-062', oid, rid, pv, svc, 300, 'in_progress', true);
  raise notice 'CREATED job=% order=% provider=%', jid, oid, pv;
end $$;

-- 2) مزوّد تجريبي pending وتوثيقه ناقص
do $$
declare pvid uuid; cat uuid;
begin
  select id into pvid from public.svc_providers where display_name = 'مزوّد تجريبي 062';
  if pvid is not null then
    raise notice 'EXISTS provider=%', pvid; return;
  end if;
  select id into cat from public.svc_categories where not is_test limit 1;
  insert into public.svc_providers(display_name, category_id, verification_status, is_test)
  values ('مزوّد تجريبي 062', cat, 'pending', true)
  returning id into pvid;
  raise notice 'CREATED provider=%', pvid;
end $$;

-- 3) التقرير
select j.id as job_id, j.code as job_code, j.status, j.is_test, o.id as order_id, o.status as order_status
  from public.svc_jobs j join public.svc_orders o on o.id = j.order_id
 where j.code = 'TEST-JOB-062';
select p.id as provider_id, p.display_name, p.verification_status, p.is_test
  from public.svc_providers p where p.display_name = 'مزوّد تجريبي 062';
select public.svc_provider_requirements_status(
  (select id from public.svc_providers where display_name = 'مزوّد تجريبي 062')) as req_status;
