-- 157d — تحديد صف العمولة التجريبي بالكامل
select * from (
  select c.id::text as id, c.base_amount::text as base, c.rate::text as rate, c.amount::text as amount,
         c.status, to_char(c.created_at,'MM-DD HH24:MI:SS') as created, left(j.id::text,8) as job, j.status as job_status
    from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
   where j.is_test
   order by c.created_at desc limit 5
) t;
