create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;
insert into _r values (1,'svc_register_provider','بيحط role=provider؟',
  (select case when p.prosrc ~* 'provider' and p.prosrc ~* 'update .*svc_profiles' then 'بيحدّث svc_profiles'
               when p.prosrc ~* 'role' then 'فيه role بس مش واضح'
               else 'مفيش تحديث للدور' end
     from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='svc_register_provider' limit 1));
insert into _r values (2,'svc_register_provider','مقتطف',
  (select substring(p.prosrc from 1 for 700) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='svc_register_provider' limit 1));
select sec, item, detail from _r order by ord;
