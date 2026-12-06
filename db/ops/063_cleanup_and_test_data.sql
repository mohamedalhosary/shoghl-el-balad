-- ops/063_cleanup_and_test_data.sql — تنظيف بيانات اختبار اللوحة + شغلانة جارية جديدة (2026-12-06)
select set_config('request.jwt.claims',
  json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, false);

begin;
-- (أ) بلاغين من حساب الاختبار 01100000101 على «أسطى محمود السباك» + مرفقهم
select set_config('storage.allow_delete_query','true',true);
delete from storage.objects
 where bucket_id = 'svc-report-attachments'
   and (name like '%f26a602e-c4d0-4ecc-ba13-214a78411710%' or name like '%9ba90ea7-752e-46ef-8165-00211f61ebe7%');
delete from public.svc_report_attachments
 where report_id in ('f26a602e-c4d0-4ecc-ba13-214a78411710','9ba90ea7-752e-46ef-8165-00211f61ebe7');
delete from public.svc_reports
 where id in ('f26a602e-c4d0-4ecc-ba13-214a78411710','9ba90ea7-752e-46ef-8165-00211f61ebe7');

-- (ب) منشورات محلية تجريبية
delete from public.svc_local_posts
 where id in ('4e38d5cd-1b7f-4246-8b54-ea25a5750118','d88c602b-17e0-4f8c-93a6-a406cd23252e',
              '3202d9f4-ef35-4c17-814f-6421a703ebf2','fca6eba6-c6c7-4b3b-b880-40fbf90203bd',
              '742bd970-2e7c-468d-9123-10d2670f8c2d','ca307265-e664-458c-b78a-6ab6863af827');

-- (ج) قرية الاختبار
delete from public.svc_villages where id = 'a69b12f1-961e-4cc3-81b8-503ab7b2542d';

-- (د) طلبات مستندات على المزوّدين التجريبيين
delete from public.svc_provider_docs
 where id in ('e7c46a9e-e930-4875-a652-d07df95d9f1e','e2fe0520-eb6b-4ab7-964b-21ba9c0a65f9');
commit;

-- (هـ) شغلانة جارية تجريبية جديدة للوحة تجرّب الإلغاء
do $$
declare oid uuid := gen_random_uuid(); jid uuid := gen_random_uuid(); svc uuid; cat uuid; pv uuid;
begin
  if exists (select 1 from public.svc_jobs where code = 'TEST-JOB-063') then
    raise notice 'EXISTS TEST-JOB-063'; return;
  end if;
  select id, category_id into svc, cat from public.svc_services where not is_test limit 1;
  select id into pv from public.svc_providers where is_test order by created_at limit 1;
  insert into public.svc_orders(id, code, resident_id, service_id, category_id, description, photos,
         address_text, lat, lng, mode, status, estimate_max, response_deadline, is_test)
  values (oid, 'TEST-ORDER-063', '11111111-1111-1111-1111-111111111101', svc, cat, 'طلب تجريبي للوحة — is_test',
          '[]'::jsonb, 'عنوان تجريبي', 30.1, 31.1, 'quotes', 'started', 300, now()+interval '7 days', true);
  insert into public.svc_jobs(id, code, order_id, resident_id, provider_id, service_id, agreed_price, status, is_test)
  values (jid, 'TEST-JOB-063', oid, '11111111-1111-1111-1111-111111111101', pv, svc, 300, 'in_progress', true);
  raise notice 'CREATED job=% order=% provider=%', jid, oid, pv;
end $$;

-- التقرير
select (select count(*) from public.svc_reports where reporter_id in (select user_id from public.svc_profiles where phone='01100000101')) as reports_left,
       (select count(*) from public.svc_report_attachments) as report_attachments_left,
       (select count(*) from storage.objects where bucket_id='svc-report-attachments') as storage_objects_left,
       (select count(*) from public.svc_local_posts) as posts_left,
       (select count(*) from public.svc_villages where is_test) as test_villages_left,
       (select count(*) from public.svc_provider_docs where provider_id in ('f1617e68-ff20-4355-8f08-9a8adf9546bc','4347d5af-e604-4cff-ab2d-61bb827ac1a9')) as test_docs_left;
select j.id as job_id, j.code, j.status, j.is_test, o.id as order_id, o.status as order_status
  from public.svc_jobs j join public.svc_orders o on o.id=j.order_id where j.code='TEST-JOB-063';
