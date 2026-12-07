select 'أ: وجود الجداول' as section, table_name as item, table_type as detail
  from information_schema.tables
 where table_schema='public'
   and table_name in ('svc_orders','svc_retention_policy','svc_order_location')
union all
select 'ب: أعمدة svc_orders', column_name, data_type || ' · null=' || is_nullable
  from information_schema.columns
 where table_schema='public' and table_name='svc_orders'
union all
select 'ج: دوال اسمها svc_order_location', p.proname, p.oid::regprocedure::text
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.proname ilike '%order_location%'
order by section, item;
