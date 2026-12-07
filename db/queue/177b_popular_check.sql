-- 177b — شكل مخرجات الدوال على الحي
select * from (
  select 'catalog_full' as item,
         left(to_jsonb(public.svc_catalog_full(null))::text, 400) as v
  union all
  select 'popular', left(to_jsonb(public.svc_popular_categories(null, 3))::text, 700)
  union all
  select 'def_popular',
         (select left(pg_get_functiondef(p.oid), 1200) from pg_proc p join pg_namespace n on n.oid=p.pronamespace
           where n.nspname='public' and p.proname='svc_popular_categories' limit 1)
) t;
