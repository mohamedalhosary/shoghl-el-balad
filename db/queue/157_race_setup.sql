-- 157 — تجهيز صف عمولة اختبار للسباق (بيتنضف في 159)
insert into public.svc_commissions (job_id, order_id, provider_id, base_amount, rate, amount, status, collected_at)
select j.id, j.order_id, j.provider_id, 200.00, 0.10, 20.00, 'collected', now()
  from public.svc_jobs j
 where j.is_test
 order by j.created_at desc
 limit 1;

select 'setup' as item, left(c.id::text,8) as commission, left(c.provider_id::text,8) as provider,
       c.status, c.base_amount, c.amount, c.created_at
  from public.svc_commissions c
 where c.base_amount = 200.00 and c.rate = 0.10 and c.status = 'collected'
 order by c.created_at desc limit 1;
