-- 190c_push_counts.sql — أرقام سلسلة الإشعارات لوحدها (الاستعلام اللي قبله بيرجّع آخر نتيجة بس).
select 'device_tokens' as item, count(*)::text as value from public.svc_device_tokens
union all select 'outbox_total', count(*)::text from public.svc_push_outbox
union all select 'outbox_pending', count(*)::text from public.svc_push_outbox where status = 'pending'
union all select 'outbox_sent', count(*)::text from public.svc_push_outbox where status = 'sent'
union all select 'outbox_skipped', count(*)::text from public.svc_push_outbox where status = 'skipped'
union all select 'outbox_failed', count(*)::text from public.svc_push_outbox where status = 'failed'
union all select 'outbox_test_rows', count(*)::text from public.svc_push_outbox where is_test
order by 1;
