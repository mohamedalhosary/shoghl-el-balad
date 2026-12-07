create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;
insert into _r values (1,'before','الأكواد',
  (select coalesce(string_agg(code,' | ' order by code),'مفيش') from svc_orders where code like 'TEST-%' or code like '%test%'));
update svc_orders set code = 'SHB-' || upper(substr(replace(id::text,'-',''),1,5))
 where code in ('TEST-ORDER-062','TEST-ORDER-063');
insert into _r values (2,'after','الأكواد الجديدة',
  (select coalesce(string_agg(code,' | ' order by code),'مفيش') from svc_orders where code like 'SHB-%' and code not like 'TST-%' and created_at > now() - interval '1 day'));
insert into _r values (3,'check','أكواد فيها test',
  (select coalesce(string_agg(code,' | '),'PASS — مفيش') from svc_orders where code ~* 'test'));
select sec, item, detail from _r order by ord;
