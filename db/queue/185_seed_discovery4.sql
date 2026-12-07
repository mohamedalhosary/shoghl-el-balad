select 'audience_check' as k, coalesce((select pg_get_constraintdef(oid) from pg_constraint where conrelid='public.svc_local_posts'::regclass and contype='c' and pg_get_constraintdef(oid) ilike '%audience%'),'(none)') as v
union all
select 'sample_post', coalesce((select row_to_json(x)::text from (select kind,title,audience_scope,status,is_test,is_pinned,comments_enabled,media,area_id from public.svc_local_posts limit 1) x),'(none)')
union all
select 'services_active', (select count(*)::text from public.svc_services where is_active) || ' active · ' ||
       (select count(*)::text from public.svc_services s where s.is_active and not exists (select 1 from public.svc_provider_services ps join public.svc_providers p on p.id=ps.provider_id and p.verification_status='approved' where ps.service_id=s.id and ps.is_active)) || ' without approved provider'
union all
select 'order_triggers', coalesce((select string_agg(tgname, ', ') from pg_trigger where tgrelid='public.svc_orders'::regclass and not tgisinternal),'(none)')
union all
select 'commission_triggers', coalesce((select string_agg(tgname||'@'||tgrelid::regclass::text, ', ') from pg_trigger where not tgisinternal and tgrelid::regclass::text in ('svc_jobs','svc_orders','svc_commissions')),'(none)')
union all
select 'existing_provider_names', (select string_agg(display_name, ' · ') from public.svc_providers where is_test limit 6);
