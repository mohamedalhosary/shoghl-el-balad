select 'service_ac965dff' as k,
       (select name_ar||' · active='||is_active::text from public.svc_services where id='ac965dff-727f-44ca-8c68-ad3ec6b51416') as v
union all
select 'svc_of_105', (select coalesce(jsonb_agg(jsonb_build_object('service',s.name_ar,'active',ps.is_active,'service_id',ps.service_id))::text,'[]')
   from public.svc_provider_services ps join public.svc_services s on s.id=ps.service_id
   join public.svc_providers p on p.id=ps.provider_id where p.phone='01100000105')
union all
select 'cands_arabdarwish', public.svc_candidate_providers('ac965dff-727f-44ca-8c68-ad3ec6b51416','c29cd298-3ef3-4bf7-9e5c-0a55be5685bf','a37280ec-4f92-48e5-a828-8de3f69822d7',5)::text
union all
select 'approved_with_service', (select count(*)::text from public.svc_provider_services ps join public.svc_providers p on p.id=ps.provider_id
   where ps.service_id='ac965dff-727f-44ca-8c68-ad3ec6b51416' and ps.is_active and p.verification_status='approved')
union all
select 'villages_total', (select count(*)::text from public.svc_villages where is_active)
union all
select 'villages_with_cand', (select count(*)::text from public.svc_villages v
   where coalesce(array_length(public.svc_candidate_providers('ac965dff-727f-44ca-8c68-ad3ec6b51416', v.id, v.area_id, 1),1),0)>0)
union all
select 'dead_orders_now', (select count(*)::text from public.svc_orders where status in ('sent','quoted') and area_id is null);
