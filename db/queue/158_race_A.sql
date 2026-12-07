-- 158 — السباق، الجلسة A: تسوية حقيقية لعمولة اختبار (job is_test)، lock محتفظ بيه 15 ثانية، وبعدها commit
begin;
select set_config('request.jwt.claims',
  json_build_object('sub', (select user_id::text from public.svc_profiles where role = 'admin' order by user_id limit 1),
                    'role', 'authenticated')::text, true);
select 'A' as who, public.svc_admin_commission_settle(
         t.provider_id, array[t.id], 'cash', 'RACE-A', 'اختبار سباق بالتابين', 'اختبار') as a_result
  from (select c.id, c.provider_id
          from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
         where j.is_test and c.status = 'collected' and c.base_amount = 200.00
         order by c.created_at desc limit 1) t;
select pg_sleep(15);
commit;
