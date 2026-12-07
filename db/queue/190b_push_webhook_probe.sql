-- 190b_push_webhook_probe.sql
-- هل في Database Webhook مربوط على svc_push_outbox بينادي دالة push-send؟
-- (لو الجدول مش موجود في النسخة دي، الاستعلام بيرجع صفر صفوف مش خطأ.)
select h.id, h.hook_table_id, h.hook_name, h.created_at
from supabase_functions.hooks h
order by h.created_at desc;
