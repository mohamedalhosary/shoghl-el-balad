create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;
insert into _r values (1,'auth','أرقام الاختبار',
  (select string_agg(u.phone || ' → ' || u.id::text, ' | ' order by u.phone) from auth.users u where u.phone like '%100000105' or u.phone like '%100000107' or u.phone like '%100000106'));
insert into _r values (2,'profile','الدور',
  (select string_agg(coalesce(p.role,'NULL') || ' ← ' || u.phone, ' | ')
     from svc_profiles p join auth.users u on u.id=p.user_id
    where u.phone like '%100000105' or u.phone like '%100000107' or u.phone like '%100000106'));
insert into _r values (3,'providers','عدد صفوف svc_providers',
  (select count(*)::text from svc_providers pr join auth.users u on u.id=pr.user_id
    where u.phone like '%100000105' or u.phone like '%100000107'));
insert into _r values (4,'providers','أعمدة svc_providers',
  (select string_agg(column_name, ', ' order by ordinal_position) from information_schema.columns
    where table_schema='public' and table_name='svc_providers'));
insert into _r values (5,'providers','كل الصفوف',
  (select coalesce(string_agg(pr.id::text, ' | '),'مفيش') from svc_providers pr));
select sec, item, detail from _r order by ord;
