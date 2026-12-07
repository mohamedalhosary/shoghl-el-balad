select 'hide_test' as k, coalesce((select hide_test_data::text from public.svc_settings where id=1),'(none)') as v
union all
select 'prov_user_nullable', coalesce((select is_nullable from information_schema.columns where table_schema='public' and table_name='svc_providers' and column_name='user_id'),'?')
union all
select 'cats', (select count(*)::text from public.svc_categories where is_active) || ' active · ' ||
               (select count(*)::text from public.svc_categories where is_active and parent_id is null) || ' main'
union all
select 'providers', (select count(*)::text from public.svc_providers) || ' total · ' ||
               (select count(*)::text from public.svc_providers where is_test) || ' test · ' ||
               (select count(*)::text from public.svc_providers where verification_status='approved') || ' approved'
union all
select 'view_public_providers', left(pg_get_viewdef('public.svc_public_providers'::regclass), 1200)
union all
select 'fn_local_feed', left(pg_get_functiondef(p.oid), 1200)
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.proname='svc_local_feed'
union all
select 'job_status_check', coalesce((select pg_get_constraintdef(oid) from pg_constraint where conname like '%job_listings%status%'),'(none)')
union all
select 'review_cons', string_agg(conname||':'||pg_get_constraintdef(oid), ' || ')
  from pg_constraint where conrelid='public.svc_reviews'::regclass and contype='c';
