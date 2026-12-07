-- 158 — السباق، الجلسة A: تسوية حقيقية على عمولة اختبار، الـlock محتفظ بيه 15 ثانية، وبعدها commit
begin;
select set_config('request.jwt.claims',
  json_build_object('sub', (select user_id::text from public.svc_profiles where role = 'admin' order by user_id limit 1),
                    'role', 'authenticated')::text, true);
select 'A' as who, public.svc_admin_commission_settle(
         c.provider_id, array[c.id], 'cash', 'RACE-A', 'اختبار سباق بالتابين', 'اختبار') as a_result
  from public.svc_commissions c where c.id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid;
select pg_sleep(15);
commit;
