-- 158b — السباق، الجلسة B: نفس النداء على نفس الصف في نفس اللحظة
begin;
select set_config('request.jwt.claims',
  json_build_object('sub', (select ur.user_id::text from public.svc_user_roles ur join public.svc_role_permissions rp on rp.role_id = ur.role_id where rp.permission_code = 'finance.settlements' order by ur.user_id limit 1), 'role', 'authenticated', 'aud', 'authenticated')::text, true);
select set_config('request.jwt.claim.sub', (select ur.user_id::text from public.svc_user_roles ur join public.svc_role_permissions rp on rp.role_id = ur.role_id where rp.permission_code = 'finance.settlements' order by ur.user_id limit 1), true);
select 'B' as who, public.svc_admin_commission_settle(
         c.provider_id, array[c.id], 'cash', 'RACE-B', 'اختبار سباق بالتابين', 'اختبار') as b_result
  from public.svc_commissions c where c.id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid;
commit;
