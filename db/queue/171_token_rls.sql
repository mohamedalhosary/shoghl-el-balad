-- 171 — سياسات svc_device_tokens + حالة صف الـoutbox
select * from (
  select 'policy' as item,
         coalesce((select string_agg(p.polname || '[' || p.polcmd::text || '] ' || coalesce(pg_get_expr(p.polqual, p.polrelid),'-') || ' / with check: ' || coalesce(pg_get_expr(p.polwithcheck, p.polrelid),'-'), ' | ')
                     from pg_policy p where p.polrelid = 'public.svc_device_tokens'::regclass), 'مفيش سياسات') as v
  union all
  select 'rls', (select relrowsecurity::text from pg_class where oid = 'public.svc_device_tokens'::regclass)
  union all
  select 'grants',
         coalesce((select string_agg(g.grantee || ':' || g.privilege_type, ',')
                     from information_schema.role_table_grants g
                    where g.table_schema='public' and g.table_name='svc_device_tokens'), '-')
  union all
  select 'outbox',
         coalesce((select string_agg(b.id::text || ' st=' || b.status || ' kind=' || b.kind || ' err=' || coalesce(b.last_error,'-') || ' attempts=' || b.attempts::text, ' | ')
                     from public.svc_push_outbox b), '(فاضي)')
) t;
