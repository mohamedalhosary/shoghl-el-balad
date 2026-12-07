create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;
insert into _r values (1,'register','التحديث على svc_profiles',
  (select substring(p.prosrc from greatest(1, position('update public.svc_profiles' in p.prosrc)) for 220)
     from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='svc_register_provider' limit 1));
insert into _r values (2,'profiles','آخر ٨ حسابات',
  (select string_agg(coalesce(p.phone,'-') || ' · ' || coalesce(p.full_name,'-') || ' · ' || coalesce(p.role,'-') || ' · ' || to_char(p.created_at,'MM-DD HH24:MI'), ' || ' order by p.created_at desc)
     from (select * from svc_profiles order by created_at desc limit 8) p));
insert into _r values (3,'orders','الطلب TST-8E3CA8',
  (select 'status=' || coalesce(o.status::text,'-') || ' · service_id=' || coalesce(o.service_id::text,'-') || ' · desc=' || left(coalesce(o.description,'-'),70) from svc_orders o where o.code='TST-8E3CA8' limit 1));
insert into _r values (4,'orders','خدمة الطلب',
  (select coalesce(s.name,'-') || ' / قسم: ' || coalesce(c.name,'-') from svc_orders o left join svc_services s on s.id=o.service_id left join svc_categories c on c.id=s.category_id where o.code='TST-8E3CA8' limit 1));
select sec, item, detail from _r order by ord;
