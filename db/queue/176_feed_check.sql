-- 176 — هل الشاشات العامة بترجع داتا فعلاً
select * from (
  select 'local_feed' as item,
         coalesce((select jsonb_array_length(to_jsonb(public.svc_local_feed(20)))::text), 'n/a') as v
  union all
  select 'catalog_len',
         coalesce((select jsonb_array_length(to_jsonb(public.svc_catalog()))::text), 'n/a')
  union all
  select 'public_jobs',
         (select count(*)::text from public.svc_public_jobs)
  union all
  select 'job_listings_published',
         (select count(*)::text from public.svc_job_listings where status = 'published')
) t;
