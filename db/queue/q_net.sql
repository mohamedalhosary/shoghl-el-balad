select 'أ: net._http_response' as section, id::text as item,
       coalesce(status_code::text,'—') || ' · ' || coalesce(created::text,'—') || ' · ' || coalesce(error_msg,'—') as detail
  from net._http_response order by created
union all
select 'ب: عدّاد الطابور', 'net.http_request_queue', count(*)::text from net.http_request_queue
union all
select 'ج: دوال بتكلم net.http', p.oid::regprocedure::text, 'definer=' || p.prosecdef
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and (p.prosrc ilike '%net.http%' or p.prosrc ilike '%http_post%' or p.prosrc ilike '%http_get%')
order by section, item;
