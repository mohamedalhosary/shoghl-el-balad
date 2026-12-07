select 'jobs_test' as item, count(*) as n from public.svc_jobs where is_test;
select 'jobs_all' as item, count(*) as n from public.svc_jobs;
select 'job' as item, left(id::text,8) as id, left(order_id::text,8) as order_id, left(provider_id::text,8) as provider, status, is_test
  from public.svc_jobs order by created_at desc limit 3;
