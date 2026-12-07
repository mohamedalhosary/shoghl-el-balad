-- 195_push_token_rls_probe.sql — ليه التوكن مايتسجلش؟ فحص RLS والصلاحيات على svc_device_tokens.
-- التطبيق بيكتب مباشرة على الجدول (upsert) من غير RPC، فأي منع في RLS بيخلي التسجيل يفشل بصمت.
select c.relrowsecurity as rls_on
from pg_class c where c.oid = 'public.svc_device_tokens'::regclass;

select pol.polname,
       case pol.polcmd when 'r' then 'select' when 'a' then 'insert' when 'w' then 'update' when 'd' then 'delete' else 'all' end as cmd,
       coalesce(pg_get_expr(pol.polqual, pol.polrelid), '-') as using_expr,
       coalesce(pg_get_expr(pol.polwithcheck, pol.polrelid), '-') as check_expr
from pg_policy pol
where pol.polrelid = 'public.svc_device_tokens'::regclass
order by 2;

select grantee, privilege_type
from information_schema.role_table_grants
where table_schema = 'public' and table_name = 'svc_device_tokens'
  and grantee in ('authenticated', 'anon', 'service_role')
order by 1, 2;
