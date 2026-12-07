-- 140c — إعادة إنتاج فحص (د) حتميًا (وبيرجع كل حاجة بـrollback)
-- الفحص بيكتب المحاولة على صف من غير order by، وبعدين يقرا attempts من صف بـ order by created_at
-- والطلب الواحد ليه صفين (إشعار لكل مزوّد) ⇒ ممكن يقرا الصف اللي محدش لمسه ⇒ 0 ⇒ FAIL
begin;

insert into public.svc_push_outbox (user_id, kind, title, is_test, data)
values (gen_random_uuid(), 'other', '140C-1', true, '{"order_id":"140c"}'::jsonb),
       (gen_random_uuid(), 'other', '140C-2', true, '{"order_id":"140c"}'::jsonb);

-- نفس اللي (د) بيعمله بالحرف: بيكتب الفشل على صف واحد بس (بدون order by)
select public.svc_push_result(id, false, 'اختبار فشل 140c')
  from (select id from public.svc_push_outbox where data->>'order_id' = '140c' order by created_at desc limit 1) b;

-- النتيجة: صف attempts = 1 (اتكتب عليه) وصف attempts = 0 (اللي الفحص بيقراه) ⇒ FAIL
select b.id,
       b.attempts,
       b.status,
       left(coalesce(b.last_error, ''), 40) as last_error,
       case when b.id = (select id from public.svc_push_outbox where data->>'order_id' = '140c' order by created_at limit 1)
            then 'الصف اللي الفحص بيقراه' else 'الصف اللي svc_push_result كتب عليه' end as الدور
  from public.svc_push_outbox b
 where b.data->>'order_id' = '140c'
 order by b.created_at;

rollback;
