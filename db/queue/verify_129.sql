select 'setting_auto_target' as k, (select auto_target_area_orders::text from public.svc_settings where id=1) as v
union all
select 'coverage_rows', (select count(*)::text from public.svc_provider_coverage)
union all
select 'coverage_active', (select count(*)::text from public.svc_provider_coverage where status='active')
union all
select 'approved_providers', (select count(*)::text from public.svc_providers where verification_status='approved')
union all
select 'dead_orders_left', (select count(*)::text from public.svc_orders o
   where o.status in ('sent','quoted') and o.provider_id is null
     and not exists (select 1 from public.svc_order_targets t where t.order_id=o.id))
union all
select 'targets_total', (select count(*)::text from public.svc_order_targets)
union all
select 'orders_area_null_open', (select count(*)::text from public.svc_orders where status in ('sent','quoted') and area_id is null)
union all
select 'audit_129', (select coalesce(jsonb_object_agg(action, n)::text,'{}') from (
     select action, count(*) n from public.svc_audit
      where created_at > now() - interval '20 minutes'
        and action in ('order_place_backfill','order_place_missing','order_no_candidates')
      group by action) z)
union all
select 'open_orders_now', (select coalesce(jsonb_agg(jsonb_build_object('code',o.code,'status',o.status,'area',o.area_id,'village',o.village_id,'targets',(select count(*) from public.svc_order_targets t where t.order_id=o.id)) order by o.created_at)::text,'[]')
   from public.svc_orders o where o.status in ('sent','quoted'));
