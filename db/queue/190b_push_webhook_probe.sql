-- 190b_push_webhook_probe.sql
-- هل في Database Webhook مربوط بينادي دالة push-send؟
-- to_jsonb عشان ما نعتمدش على أسماء أعمدة داخلية ممكن تتغير.
select to_jsonb(h) as hook
from supabase_functions.hooks h;
