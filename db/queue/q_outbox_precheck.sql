-- قراءة بس، صف واحد لكل قسم (عشان الشاشة بتقطع الجداول الطويلة).
select 'أ: أعمدة outbox'::text as s,
  (select string_agg(column_name, ', ' order by ordinal_position)
     from information_schema.columns where table_schema='public' and table_name='svc_push_outbox') as d
union all
select 'ب: توكنز/مستخدم',
  (select coalesce(string_agg(user_id::text || '=' || c, ' | '), 'مفيش ولا توكن')
     from (select user_id, count(*) as c from public.svc_device_tokens group by 1) t)
union all
select 'ج: حالات outbox',
  (select coalesce(string_agg(status || '=' || c, ' | '), 'مفيش صفوف')
     from (select status, count(*) as c from public.svc_push_outbox group by 1) t)
union all
select 'د: إجمالي outbox', (select count(*)::text from public.svc_push_outbox);
