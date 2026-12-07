-- 157g — تعريف svc_has_permission + مين فعلاً عنده finance.settlements
select * from (
  select 'fn' as item, 'svc_has_permission' as k, pg_get_functiondef(p.oid) as v
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'svc_has_permission'
  union all
  select 'holders', rp.role_id::text, string_agg(rp.permission_code, ',')
    from public.svc_role_permissions rp
   where rp.permission_code = 'finance.settlements' group by rp.role_id
  union all
  select 'profile_cols', 'svc_profiles', string_agg(column_name, ',')
    from information_schema.columns where table_schema='public' and table_name='svc_profiles'
) t;
