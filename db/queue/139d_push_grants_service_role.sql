-- 139d — منح تنفيذ دوال الإشعارات لدور service_role
-- الدالة push-send (Edge Function) بتنادي svc_push_due / svc_push_result / svc_push_skip
-- بمفتاح الخدمة. الـrevoke اللي في 137 شال EXECUTE الافتراضي (PUBLIC)،
-- فالمفتاح بقى ياخد: 403 permission denied for function svc_push_due
-- الحل: منح صريح لدور service_role وبس (anon و authenticated لسه ممنوعين).

grant execute on function public.svc_push_due(integer) to service_role;
grant execute on function public.svc_push_result(uuid, boolean, text) to service_role;
grant execute on function public.svc_push_skip(uuid) to service_role;
grant execute on function public.svc_push_enqueue(uuid, text, text, text, jsonb, text, boolean) to service_role;

select p.proname as الدالة,
       r.rolname as الدور,
       has_function_privilege(r.rolname, p.oid, 'EXECUTE') as بيقدر_ينفذ
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
 cross join (values ('service_role'::name), ('anon'::name), ('authenticated'::name)) as r(rolname)
 where n.nspname = 'public'
   and p.proname in ('svc_push_due','svc_push_result','svc_push_skip','svc_push_enqueue')
 order by p.proname, r.rolname;
