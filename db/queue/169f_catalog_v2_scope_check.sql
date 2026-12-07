select 'v2_def' as k, left(pg_get_functiondef('public.svc_catalog_v2(uuid)'::regprocedure), 1600) as v
union all
select 'v2_same_null_vs_area', (public.svc_catalog_v2(null)::text = public.svc_catalog_v2('a37280ec-4f92-48e5-a828-8de3f69822d7'::uuid)::text)::text
union all
select 'v2_len_null', length(public.svc_catalog_v2(null)::text)::text
union all
select 'v2_len_area', length(public.svc_catalog_v2('a37280ec-4f92-48e5-a828-8de3f69822d7'::uuid)::text)::text
union all
select 'popular_len_null', length(public.svc_popular_categories(null, 6)::text)::text
union all
select 'popular_len_area', length(public.svc_popular_categories('a37280ec-4f92-48e5-a828-8de3f69822d7'::uuid, 6)::text)::text;
