-- ops/060_cleanup_test_rows.sql — تشغيل لمرة واحدة على الإنتاج (2026-12-06)
-- تنضيف صفوف اختبار أنشأتها اللوحة. idempotent.
select set_config('request.jwt.claims',
  json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, false);

-- 1) الخدمة الاختبارية (بيتشال معاها تغطية الخدمة بالـcascade)
select public.svc_admin_delete_test_row('service','af7cc951-8900-4ace-a4a1-721e77a18381','تنضيف صف اختبار zz-test-svc-1');

-- 2) القسم الاختباري
select public.svc_admin_delete_test_row('category','ff18811c-1ffc-4ea0-af34-deb4567388bd','تنضيف صف اختبار zz-test-write-1');

-- 3) المستند المطلوب id_card — كان is_test=false، بيتعلّم اختبار وبعدين يتشال
update public.svc_service_requirements set is_test = true
 where id = '946f84d6-4759-461f-9376-eb1b9dbce54b';
delete from public.svc_service_requirements where id = '946f84d6-4759-461f-9376-eb1b9dbce54b';
select public.svc_audit_write('test_row_delete','service_requirement','946f84d6-4759-461f-9376-eb1b9dbce54b',
  jsonb_build_object('doc_kind','id_card'), null, 'تنضيف مستند اختبار id_card');

-- 4) سؤال النموذج zz_test_q (svc_category_fields — مفيش عمود is_test)
delete from public.svc_category_fields where id = '5ba502a2-06cb-49d1-9e01-3bd23e07afc0';
select public.svc_audit_write('test_row_delete','category_field','5ba502a2-06cb-49d1-9e01-3bd23e07afc0',
  jsonb_build_object('label','zz_test_q'), null, 'تنضيف سؤال اختبار zz_test_q');

-- 5) أي تغطية متبقية للخدمة (احتياط لو الـcascade مش شغال)
delete from public.svc_service_areas where service_id = 'af7cc951-8900-4ace-a4a1-721e77a18381';

-- التحقق
select (select count(*) from public.svc_categories)                       as categories,
       (select count(*) from public.svc_categories where is_test)         as categories_test,
       (select count(*) from public.svc_services)                         as services,
       (select count(*) from public.svc_services where is_test)           as services_test,
       (select count(*) from public.svc_service_requirements where is_test) as reqs_test,
       (select count(*) from public.svc_category_fields)                  as fields,
       (select count(*) from public.svc_service_areas)                    as coverage,
       (select count(*) from storage.objects)                             as storage_objects;
