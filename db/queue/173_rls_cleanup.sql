-- 173 — تنضيف صف الاختبار
delete from public.svc_device_tokens where token = 'TEST-TOKEN-RLS-172';
select 'after_cleanup' as step, (select count(*)::text from public.svc_device_tokens) as total;
