with a as (select 'a37280ec-4f92-48e5-a828-8de3f69822d7'::uuid id)
select 'scope_area_def' as k, left(pg_get_functiondef('public.svc_scope_area(uuid)'::regprocedure), 1200) as v
union all
select 'scope_area(area) = ', coalesce(public.svc_scope_area((select id from a))::text,'NULL')
union all
select 'scope_area(village) = ', coalesce(public.svc_scope_area('c29cd298-3ef3-4bf7-9e5c-0a55be5685bf'::uuid)::text,'NULL')
union all
select 'available_svcs_in_area', count(distinct ps.service_id)::text
  from public.svc_provider_services ps
  join public.svc_providers p on p.id = ps.provider_id and p.verification_status='approved'
 where coalesce(ps.is_active,true) and public.svc_provider_in_area(p.id, (select id from a))
union all
select 'approved_providers_in_area', count(*)::text
  from public.svc_providers p
 where p.verification_status='approved' and public.svc_provider_in_area(p.id, (select id from a))
union all
select 'orders_in_area_90d', count(*)::text from public.svc_orders o
 where o.area_id = (select id from a) and o.created_at > now() - interval '90 days'
union all
select 'orders_in_area_any', count(*)::text from public.svc_orders o
 where o.area_id = (select id from a);
