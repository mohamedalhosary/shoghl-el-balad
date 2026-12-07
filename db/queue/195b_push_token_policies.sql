-- 195b_push_token_policies.sql — سياسات RLS لوحدها (الاستعلام اللي قبلها بيرجّع آخر نتيجة بس).
select (select c.relrowsecurity from pg_class c where c.oid = 'public.svc_device_tokens'::regclass) as rls_on,
       coalesce(string_agg(
         pol.polname || ' [' ||
         case pol.polcmd when 'r' then 'select' when 'a' then 'insert' when 'w' then 'update' when 'd' then 'delete' else 'all' end ||
         '] using=' || coalesce(pg_get_expr(pol.polqual, pol.polrelid), '-') ||
         ' check=' || coalesce(pg_get_expr(pol.polwithcheck, pol.polrelid), '-'),
         E'\n'), 'NO_POLICIES') as policies
from pg_policy pol
where pol.polrelid = 'public.svc_device_tokens'::regclass;
