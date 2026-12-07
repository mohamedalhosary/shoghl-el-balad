-- اختبار مسار الإشعارات: صف واحد على حساب المشروع (6ea891b3)، is_test=true.
insert into public.svc_push_outbox (user_id, kind, title, body, data, is_test)
values ('6ea891b3-9f02-4266-bbc3-0c09caa6ef24'::uuid,
        'test',
        'اختبار الإشعارات',
        'لو وصلتك الرسالة دي، مسار الإشعارات شغال من أوله لآخره.',
        '{"probe":"outbox-1"}'::jsonb,
        true)
returning id::text as id, status, attempts, sent_at::text as sent_at, last_error, created_at::text as created_at;
