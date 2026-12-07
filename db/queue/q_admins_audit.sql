select 'أ: صفوف svc_admins' as section, level as item, count(*)::text as detail
  from public.svc_admins group by level
union all
select 'ب: سياسة RLS', policyname, cmd || ' · ' || coalesce(qual, '—') || ' · check=' || coalesce(with_check, '—')
  from pg_policies where schemaname='public' and tablename='svc_admins'
union all
select 'ج: CHECK على level', conname, pg_get_constraintdef(oid)
  from pg_constraint where conrelid='public.svc_admins'::regclass and contype='c'
union all
select 'د: صلاحيات الجدول', grantee, string_agg(privilege_type, ', ' order by privilege_type)
  from information_schema.role_table_grants
 where table_schema='public' and table_name='svc_admins' group by grantee
union all
select 'هـ: RLS مفعّل؟', relname, 'rls=' || relrowsecurity || ' force=' || relforcerowsecurity
  from pg_class where oid='public.svc_admins'::regclass
order by section, item;
