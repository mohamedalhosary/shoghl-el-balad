with c as (
  select 'أ: أعمدة net._http_response'::text as section, column_name::text as item, data_type::text as detail, 1 as ord
    from information_schema.columns where table_schema='net' and table_name='_http_response'
), r as (
  select 'ب: صف'::text as section, id::text as item,
    'status=' || coalesce(status_code::text,'—')
    || ' · created=' || coalesce(created::text,'—')
    || ' · timed_out=' || coalesce(timed_out::text,'—')
    || ' · ctype=' || coalesce(content_type,'—')
    || ' · len_content=' || coalesce(length(content),0)::text
    || ' · len_headers=' || coalesce(length(headers::text),0)::text
    || ' · secretish_headers=' || (case when headers::text ~* '(authorization|apikey|api-key|x-push-secret|token|secret)' then 'YES' else 'no' end)
    || ' · err=' || coalesce(left(error_msg,140),'—') as detail, 2 as ord
  from net._http_response
), a as (
  select 'ج: execute على الدوال'::text as section, p.proname::text || '(' || pg_get_function_identity_arguments(p.oid) || ')' as item,
    coalesce(array_to_string(p.proacl,' | '),'(proacl NULL ⇒ default: EXECUTE to PUBLIC)') as detail, 3 as ord
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.proname in ('svc_push_due','svc_push_kick_http')
)
select section, item, detail from (select section,item,detail,ord from c union all select section,item,detail,ord from r union all select section,item,detail,ord from a) u order by ord, item;
