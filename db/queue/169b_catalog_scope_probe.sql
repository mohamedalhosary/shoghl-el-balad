with ids as (
  select 'منطقة فاقوس' lbl, 'a37280ec-4f92-48e5-a828-8de3f69822d7'::uuid p
  union all select 'قرية فاقوس', (select id from public.svc_villages where name_ar ilike '%فاقوس%' and is_active order by id limit 1)
  union all select 'null', null::uuid
  union all select 'مجهول', gen_random_uuid()
)
select i.lbl, i.p::text as id,
       (select count(*) from jsonb_array_elements(public.svc_catalog_summary(i.p)) c) cats,
       (select sum((c->>'services_count')::int) from jsonb_array_elements(public.svc_catalog_summary(i.p)) c) svcs,
       (select sum((c->>'available_count')::int) from jsonb_array_elements(public.svc_catalog_summary(i.p)) c) avail,
       (select sum((c->>'providers_count')::int) from jsonb_array_elements(public.svc_catalog_summary(i.p)) c) provs,
       (select sum((c->>'orders_count')::int) from jsonb_array_elements(public.svc_catalog_summary(i.p)) c) ords
from ids i;