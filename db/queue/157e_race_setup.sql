-- 157e — تجهيز صف عمولة اختبار بـid ثابت على job is_test (بيتنضف في 159)
insert into public.svc_commissions (id, job_id, order_id, provider_id, base_amount, rate, amount, status, collected_at)
select 'aaaaaaaa-0000-4000-8000-000000000001'::uuid, j.id, j.order_id, j.provider_id, 200.00, 0.10, 20.00, 'collected', now()
  from public.svc_jobs j
 where j.is_test
   and not exists (select 1 from public.svc_commissions c where c.job_id = j.id)
 order by j.created_at desc
 limit 1;

select c.id::text as id, left(c.job_id::text,8) as job, c.base_amount::text as base, c.rate::text as rate,
       c.amount::text as amount, c.status, left(c.provider_id::text,8) as provider
  from public.svc_commissions c where c.id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid;
