-- 163b — توقيع svc_admin_commission_status ونداء صحيح ليه
select * from (
  select 'sig' as item,
         string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', ' | ') as v
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'svc_admin_commission_status'
  union all
  select 'call', left(public.svc_admin_commission_status('waived'::text, 5)::text, 300)
) t;
