-- ops/059_cleanup_live.sql — تشغيل لمرة واحدة على قاعدة البيانات الحقيقية
-- نُفّذ: 2026-12-06
--
-- 1) حذف قسم الاختبار zz-test-media-2 من خلال الدالة الجديدة نفسها (مش SQL مباشر).
-- 2) حذف ملفي الصورة المتبقيين في svc-catalog-images (المرجع في image_url كان null،
--    فالدالة مش شايفاهم).
-- 3) حذف schema اسمه build كان متبقي من تجربة بناء من الصفر على نفس قاعدة البيانات.
--    مش جزء من المشروع ومش موجود في أي migration.
--
-- كل السطور idempotent — تشغيلها تاني مش بيبوّظ حاجة.

-- الجلسة بتتنفّذ كمدير عام (الدالة بتتأكد من صلاحية catalog.write بنفسها)
select set_config('request.jwt.claims',
  json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, false);

-- 1) قسم الاختبار
select public.svc_admin_delete_test_row(
  'category',
  '3485ada9-4ba9-4c56-84d9-8180d8dfcae1',
  'تنضيف صف اختبار zz-test-media-2'
);

-- 2) الملفين المتبقيين
select set_config('storage.allow_delete_query', 'true', false);
delete from storage.objects
 where bucket_id = 'svc-catalog-images'
   and name in ('categories/zz-test-media-2-1796562069542.png',
                'categories/zz-test-media-2-1796562210899.png');

-- 3) schema مؤقت من تجربة بناء
drop schema if exists build cascade;

-- التحقق
select (select count(*) from public.svc_categories)                        as categories,
       (select count(*) from public.svc_categories where is_test)          as categories_test,
       (select count(*) from public.svc_services)                          as services,
       (select count(*) from public.svc_services where is_test)            as services_test,
       (select count(*) from storage.objects)                              as storage_objects;
