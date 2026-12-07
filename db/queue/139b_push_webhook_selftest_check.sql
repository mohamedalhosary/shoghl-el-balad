-- 139b — نتيجة اختبار الـwebhook + تنضيف الصف التجريبي

select '١) حالة الصف التجريبي' as بند, id, status, attempts, left(coalesce(last_error, ''), 120) as last_error, created_at
  from public.svc_push_outbox
 where is_test
 order by created_at desc
 limit 3;

select '٢) رد الـwebhook' as بند, status_code, left(content, 300) as content, created_at
  from net._http_response
 order by created_at desc
 limit 3;

delete from public.svc_push_outbox where is_test;
select '٣) تنضيف' as بند, count(*) as صفوف_تجريبية_باقية from public.svc_push_outbox where is_test;
