-- 140b — إثبات إن فحص (د) في 140 فحص غلط: بيكتب المحاولة على صف ويقراها من صف تاني
-- المتوقع: صف واحد attempts = 1 (اللي svc_push_result مسّه)، والتاني 0 (اللي الفحص قراه).

select b.created_at,
       b.id,
       b.kind,
       b.status,
       b.attempts,
       left(coalesce(b.last_error, ''), 60) as last_error
  from public.svc_push_outbox b
 where b.data->>'order_id' in (select id::text from public.svc_orders where code like 'V140%')
 order by b.created_at, b.kind;

-- الصف اللي الفحص بياخده فعليًا (بدون order by) والصف اللي بيقرا منه (بـ order by created_at)
select 'الصف اللي الفحص بيقرا منه' as بند, id, attempts
  from public.svc_push_outbox
 where data->>'order_id' in (select id::text from public.svc_orders where code like 'V140%')
 order by created_at limit 1;

select 'أقصى attempts على نفس الطلب' as بند, max(attempts) as أقصى_محاولات, count(*) as عدد_الصفوف
  from public.svc_push_outbox
 where data->>'order_id' in (select id::text from public.svc_orders where code like 'V140%');
