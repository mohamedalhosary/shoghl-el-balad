-- 190_push_chain_probe.sql
-- فحص سلسلة الإشعارات من غير أي كتابة: توكنات الجهاز + حالة صندوق الصادر.
-- المرجع: db/queue/137_push_notifications.sql (الجدول) + supabase/functions/push-send (المرسل).

select 'device_tokens' as item, count(*)::text as value from public.svc_device_tokens
union all select 'outbox_total', count(*)::text from public.svc_push_outbox
union all select 'outbox_pending', count(*)::text from public.svc_push_outbox where status = 'pending'
union all select 'outbox_sending', count(*)::text from public.svc_push_outbox where status = 'sending'
union all select 'outbox_sent', count(*)::text from public.svc_push_outbox where status = 'sent'
union all select 'outbox_skipped', count(*)::text from public.svc_push_outbox where status = 'skipped'
union all select 'outbox_failed', count(*)::text from public.svc_push_outbox where status = 'failed'
order by 1;

select id, kind, status, attempts, is_test, left(coalesce(last_error, ''), 120) as last_error, created_at
from public.svc_push_outbox
order by created_at desc
limit 8;
