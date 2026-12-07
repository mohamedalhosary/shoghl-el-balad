select 'أ: صفوف net._http_response'::text as section,
  (select string_agg('id=' || id || ' · status=' || coalesce(status_code::text,'—')
      || ' · created=' || created::text || ' · timed_out=' || timed_out::text
      || ' · ctype=' || coalesce(content_type,'—')
      || ' · len_content=' || coalesce(length(content),0)
      || ' · len_headers=' || coalesce(length(headers::text),0)
      || ' · secretish_headers=' || (case when headers::text ~* '(authorization|apikey|api-key|token|secret|x-push)' then 'YES' else 'no' end)
      || ' · err=' || coalesce(left(error_msg,160),'—'), ' ⟂ ' order by id)
   from net._http_response) as detail
union all
select 'ب: execute على الدوال'::text,
  (select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ') acl=' || coalesce(array_to_string(p.proacl,' | '),'NULL ⇒ EXECUTE to PUBLIC'), ' ⟂ ')
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname='public' and p.proname in ('svc_push_due','svc_push_kick_http'))
union all
select 'ج: عدد الصفوف'::text, (select count(*)::text from net._http_response);
