create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;
insert into _r values (1,'profiles','أرقام الاختبار',
  (select coalesce(string_agg(coalesce(p.phone,'-') || ' · ' || coalesce(p.role,'-') || ' · ' || p.user_id::text, ' | ' order by p.phone),'مفيش')
     from svc_profiles p where p.phone like '%0000105' or p.phone like '%0000106' or p.phone like '%0000107'));
insert into _r values (2,'profiles','كل المزودين (role=provider)',
  (select coalesce(string_agg(coalesce(p.phone,'-') || ' · ' || coalesce(p.full_name,'-') || ' · ' || p.user_id::text, ' | ' order by p.created_at),'مفيش')
     from svc_profiles p where p.role='provider'));
insert into _r values (3,'auth','عدد الحسابات', (select count(*)::text from auth.users));
insert into _r values (4,'auth','شكل الأرقام',
  (select string_agg(distinct coalesce(phone,'NULL'), ' | ') from auth.users where phone is not null limit 1));
insert into _r values (5,'auth','عينات',
  (select coalesce(string_agg(phone, ' | '),'مفيش') from (select phone from auth.users where phone is not null order by created_at desc limit 8) t));
select sec, item, detail from _r order by ord;
