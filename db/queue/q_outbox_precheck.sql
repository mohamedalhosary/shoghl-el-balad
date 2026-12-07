-- قراءة بس: أعمدة صندوق الإرسال + توزيع توكنز الأجهزة + عدد الصفوف.
select 'أ: أعمدة svc_push_outbox'::text as section, column_name::text as item, data_type::text as detail
  from information_schema.columns where table_schema='public' and table_name='svc_push_outbox'
union all
select 'ب: توكنز/مستخدم', coalesce(user_id::text,'—'), count(*)::text from public.svc_device_tokens group by user_id
union all
select 'ج: صفوف outbox', 'total', count(*)::text from public.svc_push_outbox;
