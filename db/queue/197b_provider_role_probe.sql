create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;
insert into _r values (1,'auth','أرقام الاختبار',
  (select coalesce(string_agg(u.phone || ' → ' || u.id::text, ' | ' order by u.phone),'مفيش')
     from auth.users u where u.phone like '%00000105' or u.phone like '%00000106' or u.phone like '%00000107'));
insert into _r values (2,'profile','الدور',
  (select coalesce(string_agg(coalesce(p.role,'NULL') || ' ← ' || u.phone, ' | '),'مفيش')
     from svc_profiles p join auth.users u on u.id=p.user_id
    where u.phone like '%00000105' or u.phone like '%00000106' or u.phone like '%00000107'));
insert into _r values (3,'providers','صفوف المزود',
  (select coalesce(string_agg(pr.display_name || ' · ' || coalesce(pr.verification_status::text,'?') || ' ← ' || u.phone, ' | '),'مفيش')
     from svc_providers pr join auth.users u on u.id=pr.user_id
    where u.phone like '%00000105' or u.phone like '%00000106' or u.phone like '%00000107'));
insert into _r values (4,'providers','إجمالي المزودين', (select count(*)::text from svc_providers));
insert into _r values (5,'profile','توزيع الأدوار',
  (select string_agg(coalesce(role,'NULL') || '=' || n::text, ' · ') from (select role, count(*) n from svc_profiles group by role) t));
select sec, item, detail from _r order by ord;
