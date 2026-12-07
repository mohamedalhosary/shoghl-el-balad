-- 158 — الجلسة A: تفتح معاملة وتعمل التسوية وتستنى 25 ثانية وتـrollback
begin;
select set_config('request.jwt.claims',
  json_build_object('sub', (select user_id::text from public.svc_profiles where role = 'admin' limit 1))::text, true);
select public.svc_admin_commission_settle(c.provider_id, array[c.id]) as A_result
  from public.svc_commissions c
 where c.base_amount = 200.00 and c.rate = 0.10 and c.status = 'collected'
 order by c.created_at desc limit 1;
select pg_sleep(25);
rollback;
