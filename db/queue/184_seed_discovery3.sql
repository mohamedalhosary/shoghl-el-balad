select 'providers_notnull' as k, string_agg(column_name||':'||data_type, ', ' order by ordinal_position) as v
  from information_schema.columns
 where table_schema='public' and table_name='svc_providers' and is_nullable='NO'
union all
select 'local_posts_cols', string_agg(column_name||':'||data_type||case when is_nullable='NO' then '!' else '' end, ', ' order by ordinal_position)
  from information_schema.columns where table_schema='public' and table_name='svc_local_posts'
union all
select 'local_kinds', coalesce((select string_agg(distinct kind, ', ') from public.svc_local_posts),'(none)')
union all
select 'local_kind_check', coalesce((select pg_get_constraintdef(oid) from pg_constraint where conrelid='public.svc_local_posts'::regclass and contype='c' and pg_get_constraintdef(oid) ilike '%kind%'),'(none)')
union all
select 'reviews_notnull', string_agg(column_name, ', ' order by ordinal_position)
  from information_schema.columns where table_schema='public' and table_name='svc_reviews' and is_nullable='NO'
union all
select 'provsvc_cols', string_agg(column_name||case when is_nullable='NO' then '!' else '' end, ', ' order by ordinal_position)
  from information_schema.columns where table_schema='public' and table_name='svc_provider_services'
union all
select 'jobs_notnull', string_agg(column_name, ', ' order by ordinal_position)
  from information_schema.columns where table_schema='public' and table_name='svc_job_listings' and is_nullable='NO'
union all
select 'sample_provider', (select row_to_json(x)::text from (select id, user_id, display_name, category_id, area_id, village_id, verification_status, is_test, rating_avg, rating_count, phone from public.svc_providers limit 1) x);
