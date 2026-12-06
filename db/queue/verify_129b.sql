select 'svc_profile_place_exists' as k, (select count(*)::text from pg_proc where proname='svc_profile_place') as v
union all
select 'create_order_is_new', (select (prosrc like '%auto_target_area_orders%')::text from pg_proc where proname='svc_create_order' limit 1)
union all
select 'candidate_fn', (select count(*)::text from pg_proc where proname='svc_candidate_providers')
union all
select 'trig_coverage_seed', (select count(*)::text from pg_trigger where tgname='svc_provider_coverage_seed_trg')
union all
select 'trig_area_seed', (select count(*)::text from pg_trigger where tgname='svc_provider_area_coverage_seed_trg')
union all
select 'open_orders_targets', (select coalesce(jsonb_agg(jsonb_build_object('code',o.code,'area',o.area_id,'village',o.village_id,
      'tgt',(select jsonb_agg(jsonb_build_object('name',p.display_name,'phone',p.phone,'ver',p.verification_status)) from public.svc_order_targets t join public.svc_providers p on p.id=t.provider_id where t.order_id=o.id)) order by o.created_at)::text,'[]')
   from public.svc_orders o where o.status in ('sent','quoted'))
union all
select 'provider_105', (select coalesce(jsonb_agg(jsonb_build_object('name',p.display_name,'phone',p.phone,'ver',p.verification_status,'area',p.area_id,'village',p.village_id,'cat',p.category_id,'cov',(select count(*) from public.svc_provider_coverage c where c.provider_id=p.id)))::text,'[]')
   from public.svc_providers p where p.phone like '%01100000105%')
union all
select 'client_106_profile', (select coalesce(jsonb_agg(to_jsonb(x))::text,'[]') from (select pr.user_id, pr.village_id, pr.area_id, pr.full_name, pr.phone from public.svc_profiles pr where pr.phone like '%01100000106%') x)
union all
select 'audit_recent', (select coalesce(jsonb_object_agg(action,n)::text,'{}') from (select action, count(*) n from public.svc_audit where created_at > now() - interval '30 minutes' group by action) z);
