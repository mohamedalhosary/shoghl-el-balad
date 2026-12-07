-- 158 — السباق، الجلسة A: تسوية حقيقية على عمولة اختبار، الـlock محتفظ بيه 15 ثانية، وبعدها commit
begin;
select set_config('request.jwt.claims',
  json_build_object('sub', (coalesce((select a.user_id from public.svc_admins a where a.level = 'super' order by a.user_id limit 1), (select ur.user_id from public.svc_user_roles ur join public.svc_role_permissions rp on rp.role_id = ur.role_id where rp.permission_code = 'finance.settlements' order by ur.user_id limit 1), (select p.user_id from public.svc_profiles p where p.role = 'admin' order by p.user_id limit 1)))::text, 'role', 'authenticated', 'aud', 'authenticated')::text, true);
select set_config('request.jwt.claim.sub', (coalesce((select a.user_id from public.svc_admins a where a.level = 'super' order by a.user_id limit 1), (select ur.user_id from public.svc_user_roles ur join public.svc_role_permissions rp on rp.role_id = ur.role_id where rp.permission_code = 'finance.settlements' order by ur.user_id limit 1), (select p.user_id from public.svc_profiles p where p.role = 'admin' order by p.user_id limit 1)))::text, true);
select 'A' as who, public.svc_admin_commission_settle(
         c.provider_id, array[c.id], 'manual', 'RACE-A', 'اختبار سباق بالتابين', 'اختبار') as a_result
  from public.svc_commissions c where c.id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid;
select pg_sleep(15);
commit;
