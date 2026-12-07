select t.tgname, p.proname, pg_get_triggerdef(t.oid) as trigger_def,
       length(pg_get_functiondef(p.oid)) as body_len
from pg_trigger t
join pg_class c on c.oid=t.tgrelid
join pg_proc p on p.oid=t.tgfoid
where c.relname='svc_orders' and not t.tgisinternal
order by 1;
