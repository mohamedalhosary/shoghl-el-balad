select 'prov_cols' as k, string_agg(column_name, ',' order by ordinal_position) as v
  from information_schema.columns where table_schema='public' and table_name='svc_providers'
union all
select 'stats_def', left(pg_get_functiondef('public.svc_service_stats(uuid)'::regprocedure), 2200);
