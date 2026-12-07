-- 205: read-only proof that 204 landed (table, RLS, policy, function).
select 'table' as item,
       case when exists (select 1 from information_schema.tables
                          where table_schema='public' and table_name='svc_payments')
            then 'PASS' else 'FAIL' end as result,
       (select count(*)::text from information_schema.columns
         where table_schema='public' and table_name='svc_payments') as detail
union all
select 'rls',
       case when (select relrowsecurity from pg_class where oid='public.svc_payments'::regclass) then 'PASS' else 'FAIL' end,
       'relrowsecurity'
union all
select 'policy',
       case when exists (select 1 from pg_policies where schemaname='public' and tablename='svc_payments' and policyname='svc_payments_select')
            then 'PASS' else 'FAIL' end,
       'svc_payments_select'
union all
select 'function',
       case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                          where n.nspname='public' and p.proname='svc_payment_paid')
            then 'PASS' else 'FAIL' end,
       'svc_payment_paid'
union all
select 'rows', 'INFO', (select count(*)::text from public.svc_payments);
