select 'catalog_def' as k, left(pg_get_functiondef(p.oid), 1800) as v
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.proname='svc_catalog'
union all
select 'popular_len_null', length(public.svc_popular_categories(null, 6)::text)::text
union all
select 'popular_len_area', length(public.svc_popular_categories('a37280ec-4f92-48e5-a828-8de3f69822d7'::uuid, 6)::text)::text
union all
select 'popular_same', (public.svc_popular_categories(null,6)::text = public.svc_popular_categories('a37280ec-4f92-48e5-a828-8de3f69822d7'::uuid,6)::text)::text;
