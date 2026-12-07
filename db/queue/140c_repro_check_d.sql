-- 140c — إعادة إنتاج فحص (د) حتميًا (وبيرجع كل حاجة بـrollback)
-- الفحص بيكتب المحاولة على صف من غير order by، وبعدين يقرا attempts من صف بـ order by created_at
-- والطلب الواحد ليه صفين (إشعار لكل مزوّد) ⇒ ممكن يقرا الصف اللي محدش لمسه ⇒ 0 ⇒ FAIL
begin;

insert into public.svc_push_outbox (user_id, kind, title, is_test, data)
values (gen_random_uuid(), 'other', '140C-1', true, '{"order_id":"140c"}'::jsonb),
       (gen_random_uuid(), 'other', '140C-2', true, '{"order_id":"140c"}'::jsonb);

select '١) بعد الإدخال' as بند, id, attempts, status
  from public.svc_push_outbox where data->>'order_id' = '140c' order by created_at;

-- نفس اللي (د) بيعمله بالحرف: بيكتب الفشل على صف واحد بس
select public.svc_push_result(id, false, 'اختبار فشل 140c')
  from (select id from public.svc_push_outbox where data->>'order_id' = '140c' order by created_at desc limit 1) b;

select '٢) بعد svc_push_result' as بند, id, attempts, status, left(coalesce(last_error,''), 40) as last_error
  from public.svc_push_outbox where data->>'order_id' = '140c' order by created_at;

select '٣) اللي الفحص بيقراه (order by created_at limit 1)' as بند, id, attempts
  from public.svc_push_outbox where data->>'order_id' = '140c' order by created_at limit 1;

rollback;
