-- 139 — اختبار الـDatabase Webhook على svc_push_outbox
-- صف تجريبي واحد (is_test = true) ← الدالة بتعلّمه skipped من غير ما تبعت FCM.
-- المطلوب: الدالة ترد 200 (مش 401) والصف حالته تبقى skipped.

insert into public.svc_push_outbox (user_id, kind, title, body, is_test, dedupe_key)
values (gen_random_uuid(), 'other', 'اختبار webhook', 'صف تجريبي — المفروض يتعلّم skipped',
        true, 'selftest:' || to_char(now(), 'YYYYMMDDHH24MISS'))
on conflict (dedupe_key) do nothing;

select '١) الصف التجريبي' as بند,
       id, status, attempts, created_at
  from public.svc_push_outbox
 where is_test
 order by created_at desc
 limit 1;

select '٢) رد الـwebhook (net._http_response)' as بند,
       status_code, left(content, 200) as content, created_at
  from net._http_response
 order by created_at desc
 limit 3;
