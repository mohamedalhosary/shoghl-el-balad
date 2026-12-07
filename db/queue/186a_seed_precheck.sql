select 'job_checks' as k, coalesce((select string_agg(pg_get_constraintdef(oid), ' || ') from pg_constraint where conrelid='public.svc_job_listings'::regclass and contype='c'),'(none)') as v
union all
select 'prov_checks', coalesce((select string_agg(conname||':'||pg_get_constraintdef(oid), ' || ') from pg_constraint where conrelid='public.svc_providers'::regclass and contype in ('c','u')),'(none)')
union all
select 'prov_indexes', coalesce((select string_agg(indexdef, ' || ') from pg_indexes where tablename='svc_providers'),'(none)')
union all
select 'svc_cols', (select string_agg(column_name, ',' order by ordinal_position) from information_schema.columns where table_schema='public' and table_name='svc_services');
