create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;
insert into _r values (1,'rpc','دوال فيها provider',
  (select coalesce(string_agg(p.proname || '(' || coalesce(pg_get_function_identity_arguments(p.oid),'') || ')', ' | ' order by p.proname),'مفيش')
     from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname ilike '%provider%'));
insert into _r values (2,'rpc','svc_ensure_profile',
  (select coalesce(string_agg(p.proname || '(' || coalesce(pg_get_function_identity_arguments(p.oid),'') || ')', ' | '),'مفيش')
     from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.proname in ('svc_ensure_profile','svc_set_role','svc_role_set','svc_provider_register','svc_provider_apply')));
insert into _r values (3,'rpc','svc_ensure_profile بياخد role؟',
  (select case when p.prosrc ~* 'role' then 'أيوه — ' || substring(p.prosrc from position('role' in p.prosrc)-80 for 160) else 'لأ' end
     from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='svc_ensure_profile' limit 1));
insert into _r values (4,'profiles','default الدور',
  (select coalesce(column_default,'مفيش') from information_schema.columns where table_schema='public' and table_name='svc_profiles' and column_name='role'));
select sec, item, detail from _r order by ord;
