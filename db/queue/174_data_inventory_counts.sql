-- 174 — عدد التوكنات + أعداد الجداول الأساسية + الحالات الموجودة
select * from (
  select 'tokens' as item, (select count(*)::text from public.svc_device_tokens) as v
  union all
  select 'services', (select count(*)::text from public.svc_services)
  union all
  select 'providers', (select count(*)::text from public.svc_providers)
  union all
  select 'providers_test', (select count(*)::text from public.svc_providers where is_test)
  union all
  select 'orders', (select count(*)::text from public.svc_orders)
  union all
  select 'jobs', (select count(*)::text from public.svc_jobs)
  union all
  select 'jobs_by_status', coalesce((select string_agg(s || '=' || n::text, ', ') from (select status s, count(*) n from public.svc_jobs group by 1) x), '-')
  union all
  select 'orders_by_status', coalesce((select string_agg(s || '=' || n::text, ', ') from (select status s, count(*) n from public.svc_orders group by 1) x), '-')
  union all
  select 'market_tables', coalesce((select string_agg(table_name, ',') from information_schema.tables where table_schema='public' and table_name ~ '^svc_(mkt|local_posts|community|sports)'), '-')
  union all
  select 'villages_areas', (select count(*)::text from public.svc_villages) || ' village / ' || (select count(*)::text from public.svc_areas) || ' area'
) t;
