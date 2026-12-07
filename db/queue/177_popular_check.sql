-- 177 — ليه «0 خدمة متاحة»: دالة svc_popular_categories على الحي
select * from (
  select 'catalog_full_len' as item,
         coalesce((select jsonb_array_length(to_jsonb(public.svc_catalog_full(null)))::text), 'n/a') as v
  union all
  select 'popular_first',
         left(coalesce((select to_jsonb(public.svc_popular_categories(null, 3))::text), 'null'), 600)
  union all
  select 'popular_len',
         coalesce((select jsonb_array_length(to_jsonb(public.svc_popular_categories(null, 50)))::text), 'n/a')
  union all
  select 'def_popular',
         (select left(pg_get_functiondef(p.oid), 900) from pg_proc p join pg_namespace n on n.oid=p.pronamespace
           where n.nspname='public' and p.proname='svc_popular_categories' limit 1)
) t;
