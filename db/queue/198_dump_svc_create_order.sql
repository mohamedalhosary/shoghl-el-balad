-- =====================================================================
-- 198_dump_svc_create_order.sql  (قراءة فقط — مفيش أي تعديل)
--
-- محتاج التعريف الكامل لـsvc_create_order من الكتالوج عشان أعدّله
-- بتعريف كامل (زي ما اتفقنا)، مش بتعديل نصي على prosrc.
-- =====================================================================

select p.proname || ' (' || pg_get_function_identity_arguments(p.oid) || ')'
       || ' · returns ' || pg_get_function_result(p.oid) as signature
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and p.proname = 'svc_create_order'
 order by 1;

select pg_get_functiondef(p.oid) as definition
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and p.proname = 'svc_create_order'
 order by pg_get_function_identity_arguments(p.oid);
