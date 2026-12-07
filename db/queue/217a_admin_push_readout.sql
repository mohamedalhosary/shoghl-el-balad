-- =====================================================================
-- 217a_admin_push_readout.sql   (قراءة فقط — مفيش أي تعديل)
-- =====================================================================
-- ليه الملف ده:
--   (١) svc_admin_send_push بترجّع 404 من الـRPC. الـ404 من PostgREST
--       معناها إن الاسم مش في كاش الـschema — بس نفس الـ404 بتطلع كمان لو
--       أسماء الباراميترات غلط. القراءة دي بتحسم: موجودة ولا لأ، وبأي توقيع.
--   (٢) svc_admin_push_list موجودة وشغالة، وعايز أضيف لها sent_by و audience
--       و target_count. محتاج جسمها الحيّ + أعمدة الجدول اللي بتقرا منه،
--       عشان التعديل يبقى على تعريف كامل مش على نص.
--   (٣) محتاج كود الصلاحية الحقيقي للإرسال من svc_role_permissions
--       (مش هخمّن 'push.send').
--   (٤) محتاج أعمدة svc_push_outbox و svc_notification_prefs الحيّة، وأعمدة
--       الجمهور (الدور والمنطقة) عشان فلترة الجمهور.
-- =====================================================================

select ord, sec, item, detail
from (
  -- (١) الدوال
  select 10 as ord, '(١) الدوال' as sec, 'svc_admin_push_list — التعريف الكامل' as item,
         coalesce((select pg_get_functiondef(p.oid)
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.proname='svc_admin_push_list'), 'مش موجودة') as detail

  union all
  select 11, '(١) الدوال', 'كل الدوال اللي اسمها فيه push — بالتوقيع',
         coalesce((select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ') → ' || pg_get_function_result(p.oid), E'\n' order by p.proname)
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.proname ilike '%push%'), 'مفيش')

  union all
  select 12, '(١) الدوال', 'svc_admin_send_push موجودة؟ (فحص مباشر)',
         coalesce((select 'موجودة · ' || pg_get_function_identity_arguments(p.oid) || ' → ' || pg_get_function_result(p.oid)
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.proname in ('svc_admin_send_push','svc_admin_push_send','svc_push_send_admin')), 'مش موجودة بأي اسم من التلاتة')

  union all
  select 13, '(١) الدوال', 'svc_has_permission · svc_require_permission — التعريف',
         coalesce((select string_agg(pg_get_functiondef(p.oid), E'\n\n--- --- ---\n\n')
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.proname in ('svc_has_permission','svc_require_permission')), 'مش موجودة')

  -- (٢) جداول الإرسال
  union all
  select 20, '(٢) جداول', 'كل الجداول اللي اسمها فيه admin_push أو push — بالأعمدة',
         coalesce((select string_agg(c.table_name || '.' || c.column_name || ' · ' || c.data_type
                            || case when c.is_nullable='NO' then ' · NOT NULL' else '' end
                            || coalesce(' · default ' || c.column_default, ''), E'\n' order by c.table_name, c.ordinal_position)
                     from information_schema.columns c
                    where c.table_schema='public'
                      and (c.table_name ilike '%admin_push%' or c.table_name ilike '%push%')), 'مفيش')

  union all
  select 21, '(٢) جداول', 'svc_push_outbox — عدد الصفوف + آخر ٣ صفوف',
         'count: ' || (select count(*)::text from public.svc_push_outbox) || E'\n' ||
         coalesce((select string_agg(left(to_jsonb(t)::text, 700), E'\n---\n')
                     from (select * from public.svc_push_outbox order by created_at desc limit 3) t), 'فاضي')

  union all
  select 22, '(٢) جداول', 'svc_push_outbox — status/kind الموجودة فعلًا',
         'status: ' || coalesce((select string_agg(distinct status::text, ', ') from public.svc_push_outbox), '—')
         || E'\n' || 'kind: ' || coalesce((select string_agg(distinct kind::text, ', ') from public.svc_push_outbox), '—')

  union all
  select 23, '(٢) جداول', 'check constraints على svc_push_outbox',
         coalesce((select string_agg(conname || ': ' || pg_get_constraintdef(oid), E'\n')
                     from pg_constraint where conrelid='public.svc_push_outbox'::regclass), 'مفيش')

  -- (٣) التفضيلات
  union all
  select 30, '(٣) التفضيلات', 'svc_notification_prefs — الأعمدة + صفوف نموذجية',
         coalesce((select string_agg(column_name || ' · ' || data_type, E'\n' order by ordinal_position)
                     from information_schema.columns
                    where table_schema='public' and table_name='svc_notification_prefs'), 'الجدول مش موجود')
         || E'\n---\n' ||
         coalesce((select string_agg(left(to_jsonb(t)::text, 400), E'\n')
                     from (select * from public.svc_notification_prefs limit 4) t), 'مفيش صفوف')

  union all
  select 31, '(٣) التفضيلات', 'svc_notification_templates — الأعمدة + عدد الصفوف',
         coalesce((select string_agg(column_name || ' · ' || data_type, E'\n' order by ordinal_position)
                     from information_schema.columns
                    where table_schema='public' and table_name='svc_notification_templates'), 'الجدول مش موجود')
         || E'\n---\n' ||
         coalesce((select 'count: ' || count(*)::text from public.svc_notification_templates), '')

  -- (٤) الصلاحيات والجمهور
  union all
  select 40, '(٤) الصلاحيات', 'أكواد الصلاحيات الموجودة في svc_role_permissions',
         coalesce((select string_agg(permission_code, ', ' order by permission_code)
                     from (select distinct permission_code from public.svc_role_permissions) x), 'مفيش')

  union all
  select 41, '(٤) الصلاحيات', 'svc_admins — الأدوار والدرجات',
         coalesce((select string_agg(left(to_jsonb(t)::text, 300), E'\n')
                     from (select * from public.svc_admins limit 10) t), 'مفيش')

  union all
  select 42, '(٤) الصلاحيات', 'svc_roles — الأكواد',
         coalesce((select string_agg(left(to_jsonb(t)::text, 200), E'\n')
                     from (select * from public.svc_roles limit 20) t), 'مفيش')

  union all
  select 50, '(٥) الجمهور', 'svc_profiles — الأعمدة',
         coalesce((select string_agg(column_name || ' · ' || data_type
                            || case when is_nullable='NO' then ' · NOT NULL' else '' end, E'\n' order by ordinal_position)
                     from information_schema.columns
                    where table_schema='public' and table_name='svc_profiles'), 'مش موجود')

  union all
  select 51, '(٥) الجمهور', 'svc_user_roles — الأعمدة + الأدوار الموجودة',
         coalesce((select string_agg(column_name || ' · ' || data_type, E'\n' order by ordinal_position)
                     from information_schema.columns
                    where table_schema='public' and table_name='svc_user_roles'), 'الجدول مش موجود')
         || E'\n---\n' ||
         coalesce((select 'count: ' || count(*)::text from public.svc_user_roles), '')

  union all
  select 52, '(٥) الجمهور', 'أعمدة area_id / village_id / role على جداول svc_',
         coalesce((select string_agg(table_name || '.' || column_name || ' · ' || data_type, E'\n' order by table_name)
                     from information_schema.columns
                    where table_schema='public'
                      and column_name in ('area_id','village_id','role','status','is_active','active')
                      and table_name in ('svc_profiles','svc_user_roles','svc_providers','svc_addresses','svc_user_areas')), 'مفيش')

  union all
  select 53, '(٥) الجمهور', 'عدّادات الجمهور',
         'profiles: ' || (select count(*)::text from public.svc_profiles)
         || ' · user_roles: ' || coalesce((select count(*)::text from public.svc_user_roles), '—')
         || ' · providers: ' || (select count(*)::text from public.svc_providers)

  -- (٦) محتاجينه لكتالوج الـ١٨ حدث كمان
  union all
  select 60, '(٦) للكتالوج', 'svc_receipts — الأعمدة (لحظة استحقاق العمولة)',
         coalesce((select string_agg(column_name || ' · ' || data_type, E'\n' order by ordinal_position)
                     from information_schema.columns
                    where table_schema='public' and table_name='svc_receipts'), 'الجدول مش موجود')

  union all
  select 61, '(٦) للكتالوج', 'svc_settings — القيم الحيّة',
         coalesce((select left(to_jsonb(t)::text, 1500) from (select * from public.svc_settings limit 1) t), 'مفيش')

  union all
  select 62, '(٦) للكتالوج', 'svc_order_targets — الأعمدة (موعد الرد؟)',
         coalesce((select string_agg(column_name || ' · ' || data_type, E'\n' order by ordinal_position)
                     from information_schema.columns
                    where table_schema='public' and table_name='svc_order_targets'), 'مش موجود')

  union all
  select 63, '(٦) للكتالوج', 'svc_discipline_events · svc_reviews · svc_local_posts · svc_provider_docs — الأعمدة',
         coalesce((select string_agg(table_name || '.' || column_name || ' · ' || data_type, E'\n' order by table_name, ordinal_position)
                     from information_schema.columns
                    where table_schema='public'
                      and table_name in ('svc_discipline_events','svc_reviews','svc_local_posts','svc_provider_docs')), 'مفيش')

  -- (٧) pg_cron
  union all
  select 70, '(٧) pg_cron', 'مثبّتة؟ متاحة للتثبيت؟',
         'installed: ' || (select count(*)::text from pg_extension where extname='pg_cron')
         || ' · available: ' || coalesce((select default_version from pg_available_extensions where name='pg_cron'), 'مش متاح')
) v
order by ord;
