-- 058_seed_feature_flags.sql
-- نتيجة إعادة البناء من الصفر (6 ديسمبر 2026): 5 سويتشات موجودة على الـlive بس **مش في أي migration**
-- (اتعملت يدوي أول التأسيس): marketplace, marketplace_payments, push_notifications, community_events, sms.
-- من غير الملف ده أي بناء من الصفر بيطلع سويتش واحد بس (retention_enabled من 050).
-- idempotent: على الـlive مش بيغيّر أي قيمة موجودة.
begin;

insert into public.svc_feature_flags(key, is_enabled, description_ar) values
  ('marketplace',          false, 'السوق (Part 11) — مقفول لحد قرار الإطلاق'),
  ('marketplace_payments', false, 'الدفع داخل السوق — سياسة مالية منفصلة'),
  ('push_notifications',   false, 'إرسال Push — محتاج Edge Function ومفاتيح'),
  ('community_events',     true,  'الفعاليات المجتمعية'),
  ('sms',                  false, 'SMS — مش مفعّل بدون موافقة')
on conflict (key) do nothing;

commit;
