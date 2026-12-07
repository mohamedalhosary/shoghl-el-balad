-- 159b — الحذف ممنوع على الجداول المالية (svc_fin_block_delete)، فالإرجاع بقيد عكسي زي ما النظام بيطلب
begin;
select set_config('request.jwt.claims',
  json_build_object('sub', (coalesce((select a.user_id from public.svc_admins a where a.level = 'super' order by a.user_id limit 1), (select ur.user_id from public.svc_user_roles ur join public.svc_role_permissions rp on rp.role_id = ur.role_id where rp.permission_code = 'finance.settlements' order by ur.user_id limit 1), (select p.user_id from public.svc_profiles p where p.role = 'admin' order by p.user_id limit 1)))::text, 'role', 'authenticated', 'aud', 'authenticated')::text, true);
select set_config('request.jwt.claim.sub', (coalesce((select a.user_id from public.svc_admins a where a.level = 'super' order by a.user_id limit 1), (select ur.user_id from public.svc_user_roles ur join public.svc_role_permissions rp on rp.role_id = ur.role_id where rp.permission_code = 'finance.settlements' order by ur.user_id limit 1), (select p.user_id from public.svc_profiles p where p.role = 'admin' order by p.user_id limit 1)))::text, true);
select 'reverse' as who, public.svc_admin_commission_settlement_reverse(s.id, 'اختبار سباق بالتابين — رجوع') as rev_result
  from public.svc_commission_settlements s
 where s.id in (select i.settlement_id from public.svc_commission_settlement_items i where i.commission_id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid);
commit;

select * from (
  select 'commission' as item, c.status as k,
         'settled_amount=' || c.settled_amount::text || ' amount=' || c.amount::text as v
    from public.svc_commissions c where c.id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid
  union all
  select 'settlement', s.settlement_no, 'status=' || s.status || ' amount=' || s.amount::text
    from public.svc_commission_settlements s
   where s.id in (select i.settlement_id from public.svc_commission_settlement_items i where i.commission_id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid)
  union all
  select 'counts', 'settlements=' || (select count(*)::text from public.svc_commission_settlements s
       where s.id in (select i.settlement_id from public.svc_commission_settlement_items i where i.commission_id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid)),
         'items=' || (select count(*)::text from public.svc_commission_settlement_items i where i.commission_id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid)
) t;
