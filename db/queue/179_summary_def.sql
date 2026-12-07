-- 179 — تعريف svc_catalog_summary لمعرفة الفلتر اللي بيرجّع صفر
select pg_get_functiondef(p.oid) as def
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and p.proname = 'svc_catalog_summary';
