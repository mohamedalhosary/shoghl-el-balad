-- 157d — صفوف I6 اللي فشلت: كل عمولة ونسبتها مقابل القاعدة السارية وقت إنشائها
select * from (
  select c.id::text as id, left(c.job_id::text,8) as job, j.is_test, c.status,
         c.base_amount::text as base, c.rate::text as rate, c.amount::text as amount,
         to_char(c.created_at,'YYYY-MM-DD HH24:MI') as created,
         coalesce(r.rate::text,'(مفيش قاعدة)') as rule_rate,
         case when r.rate is null then 'no_rule'
              when c.rate = r.rate then 'ok' else 'MISMATCH' end as verdict
    from public.svc_commissions c
    join public.svc_jobs j on j.id = c.job_id
    left join lateral (
      select rr.rate, rr.name from public.svc_commission_rules rr
       where rr.effective_from <= c.created_at
         and (rr.effective_to is null or rr.effective_to > c.created_at)
       order by rr.effective_from desc limit 1) r on true
   where c.status not in ('waived','refunded')
   order by c.created_at desc
) t;
