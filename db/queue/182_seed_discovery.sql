select 'fn_popular' as k, left(pg_get_functiondef(p.oid), 1400) as v
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.proname='svc_popular_categories'
union all
select 'fn_search', left(pg_get_functiondef(p.oid), 1800)
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.proname='svc_search_providers'
union all
select 'cols', string_agg(table_name||'.'||column_name, ' ' order by table_name, ordinal_position)
  from information_schema.columns
 where table_schema='public' and table_name in ('svc_provider_services','svc_reviews','svc_job_listings','svc_events','svc_posts','svc_market_items');
