create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;
insert into _r values (1,'svc_register_provider','سطر التحديث',
  (select substring(p.prosrc from greatest(1, position('update public.svc_profiles' in p.prosrc)) for 200)
     from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='svc_register_provider' limit 1));
insert into _r values (2,'profiles','آخر ١٠ حسابات',
  (select string_agg(coalesce(p.phone,'-') || ' · ' || coalesce(p.full_name,'-') || ' · ' || coalesce(p.role,'-') || ' · ' || to_char(p.created_at,'MM-DD HH24:MI'), ' || ' order by p.created_at desc)
     from (select * from svc_profiles order by created_at desc limit 10) p));
insert into _r values (3,'providers','حالات التوثيق',
  (select string_agg(coalesce(verification_status::text,'NULL') || '=' || n::text, ' · ') from (select verification_status, count(*) n from svc_providers group by verification_status) t));
insert into _r values (4,'orders','آخر ٣ طلبات',
  (select string_agg(o.code || ' · ' || coalesce(o.title,'-') || ' · ' || coalesce(o.status::text,'-'), ' || ' order by o.created_at desc)
     from (select * from svc_orders order by created_at desc limit 3) o));
select sec, item, detail from _r order by ord;
