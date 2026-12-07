-- =====================================================================
-- 216a_push_catalog_readout.sql   (قراءة فقط — مفيش أي تعديل)
-- =====================================================================
-- ليه الملف ده:
--   كتالوج الـ١٨ حدث كلهم لازم يمروا من svc_push_enqueue الموجودة.
--   وأنا مش هخمّن توقيعها ولا أسماء أعمدة الجداول اللي هعلق عليها
--   triggers (create or replace function مش بيتحقق من أسماء الأعمدة وقت
--   الإنشاء — الخطأ بيظهر وقت التشغيل، وده أسوأ من إن الملف يرفض).
--
--   الاستعلام بيرجّع كل اللي محتاجه في شاشة واحدة:
--     (١) تعريف svc_push_enqueue / svc_push_due / svc_push_result الحيّة
--     (٢) أعمدة جداول الإشعارات
--     (٣) أعمدة جداول الطلب/العرض/الشغل
--     (٤) أعمدة جداول المزوّد والمحتوى
--     (٥) أعمدة svc_profiles / svc_settings / svc_service_areas / svc_services
--     (٦) قيم status الموجودة فعلًا + check constraints عليها
--     (٧) الـtriggers الموجودة على الجداول اللي هعلق عليها (منع التكرار)
--     (٨) هل pg_cron متاحة؟
--     (٩) دوال الإغلاق/التحرير التلقائي (أسماء بس)
--     (١٠) عدد الصفوف في الجداول الكبيرة (لحساب حجم أي fan-out)
-- =====================================================================

select ord, sec, item, detail
from (
  select 10 as ord, '(١) دوال الإشعارات' as sec, 'svc_push_enqueue · svc_push_due · svc_push_result' as item,
         (select string_agg(pg_get_functiondef(p.oid), E'\n\n--- --- ---\n\n')
            from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public'
             and p.proname in ('svc_push_enqueue','svc_push_due','svc_push_result')) as detail

  union all
  select 11, '(١) دوال الإشعارات', 'svc_push_enqueue: التوقيع والأرجومنتات',
         (select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ') → ' || pg_get_function_result(p.oid), E'\n')
            from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname='public' and p.proname like 'svc_push%')

  union all
  select 20, '(٢) جداول الإشعارات', 'svc_push_outbox · svc_notification_prefs · svc_notifications · svc_device_tokens',
         (select string_agg(table_name || '.' || column_name || ' · ' || data_type
                            || case when is_nullable='NO' then ' · NOT NULL' else '' end
                            || coalesce(' · default ' || column_default, ''), E'\n' order by table_name, ordinal_position)
            from information_schema.columns
           where table_schema='public'
             and table_name in ('svc_push_outbox','svc_notification_prefs','svc_notifications','svc_device_tokens'))

  union all
  select 21, '(٢) جداول الإشعارات', 'صفوف نموذجية (svc_push_outbox · svc_notification_prefs)',
         coalesce((select left(to_jsonb(t)::text, 900) from (select * from public.svc_push_outbox order by 1 desc limit 1) t), 'الجدول فاضي')
         || E'\n---\n' ||
         coalesce((select string_agg(left(to_jsonb(t2)::text, 400), E'\n') from (select * from public.svc_notification_prefs limit 5) t2), 'مفيش صفوف')

  union all
  select 30, '(٣) الطلب/العرض/الشغل', 'svc_orders · svc_order_targets · svc_quotes · svc_order_events',
         (select string_agg(table_name || '.' || column_name || ' · ' || data_type
                            || case when is_nullable='NO' then ' · NOT NULL' else '' end
                            || coalesce(' · default ' || column_default, ''), E'\n' order by table_name, ordinal_position)
            from information_schema.columns
           where table_schema='public'
             and table_name in ('svc_orders','svc_order_targets','svc_quotes','svc_order_events'))

  union all
  select 31, '(٣) الطلب/العرض/الشغل', 'svc_jobs · svc_job_events · svc_job_agreements',
         (select string_agg(table_name || '.' || column_name || ' · ' || data_type
                            || case when is_nullable='NO' then ' · NOT NULL' else '' end
                            || coalesce(' · default ' || column_default, ''), E'\n' order by table_name, ordinal_position)
            from information_schema.columns
           where table_schema='public'
             and table_name in ('svc_jobs','svc_job_events','svc_job_agreements'))

  union all
  select 40, '(٤) المزوّد/المحتوى', 'svc_providers · svc_provider_docs · svc_reviews · svc_discipline_events',
         (select string_agg(table_name || '.' || column_name || ' · ' || data_type
                            || case when is_nullable='NO' then ' · NOT NULL' else '' end
                            || coalesce(' · default ' || column_default, ''), E'\n' order by table_name, ordinal_position)
            from information_schema.columns
           where table_schema='public'
             and table_name in ('svc_providers','svc_provider_docs','svc_reviews','svc_discipline_events'))

  union all
  select 41, '(٤) المزوّد/المحتوى', 'svc_local_posts · svc_services · svc_service_areas',
         (select string_agg(table_name || '.' || column_name || ' · ' || data_type
                            || case when is_nullable='NO' then ' · NOT NULL' else '' end
                            || coalesce(' · default ' || column_default, ''), E'\n' order by table_name, ordinal_position)
            from information_schema.columns
           where table_schema='public'
             and table_name in ('svc_local_posts','svc_services','svc_service_areas'))

  union all
  select 50, '(٥) الملف والإعدادات', 'svc_profiles · svc_settings',
         (select string_agg(table_name || '.' || column_name || ' · ' || data_type
                            || case when is_nullable='NO' then ' · NOT NULL' else '' end
                            || coalesce(' · default ' || column_default, ''), E'\n' order by table_name, ordinal_position)
            from information_schema.columns
           where table_schema='public' and table_name in ('svc_profiles','svc_settings'))

  union all
  select 51, '(٥) الملف والإعدادات', 'عناوين/مناطق المستخدم (لو موجودة)',
         coalesce((select string_agg(table_name || '.' || column_name, ', ')
                     from information_schema.columns
                    where table_schema='public'
                      and column_name in ('area_id','village_id','address_area_id','governorate_id','city_id')
                      and table_name like 'svc_%'), 'مفيش')

  union all
  select 60, '(٦) قيم الحالة', 'svc_orders.status · svc_quotes.status · svc_order_targets.status · svc_jobs.status',
         'orders: ' || coalesce((select string_agg(distinct status::text, ', ') from public.svc_orders), '—')
         || E'\n' || 'quotes: ' || coalesce((select string_agg(distinct status::text, ', ') from public.svc_quotes), '—')
         || E'\n' || 'targets: ' || coalesce((select string_agg(distinct status::text, ', ') from public.svc_order_targets), '—')
         || E'\n' || 'jobs: ' || coalesce((select string_agg(distinct status::text, ', ') from public.svc_jobs), '—')

  union all
  select 61, '(٦) قيم الحالة', 'svc_providers.verification_status · svc_provider_docs.status · svc_local_posts',
         'providers.verification_status: ' || coalesce((select string_agg(distinct verification_status::text, ', ') from public.svc_providers), '—')
         || E'\n' || 'docs.status: ' || coalesce((select string_agg(distinct status::text, ', ') from public.svc_provider_docs), '—')

  union all
  select 62, '(٦) قيم الحالة', 'check constraints على أعمدة الحالة',
         coalesce((select string_agg(conrelid::regclass::text || ' · ' || conname || ': ' || pg_get_constraintdef(oid), E'\n')
                     from pg_constraint
                    where contype='c'
                      and conrelid::regclass::text in ('svc_orders','svc_quotes','svc_order_targets','svc_jobs','svc_providers','svc_provider_docs','svc_local_posts','svc_discipline_events')), 'مفيش')

  union all
  select 70, '(٧) triggers قائمة', 'على الجداول اللي هعلق عليها',
         coalesce((select string_agg(tgrelid::regclass::text || ' → ' || tgname, E'\n')
                     from pg_trigger
                    where not tgisinternal
                      and tgrelid::regclass::text in ('svc_orders','svc_quotes','svc_order_targets','svc_jobs','svc_providers','svc_provider_docs','svc_reviews','svc_discipline_events','svc_local_posts','svc_services')), 'مفيش')

  union all
  select 80, '(٨) pg_cron', 'متاحة؟',
         case when exists (select 1 from pg_extension where extname='pg_cron')
              then 'متاحة (الامتداد مفعّل)'
              else 'غير مفعّلة' end

  union all
  select 81, '(٨) pg_cron', 'قدرة إنشاء امتداد (لو مش مفعّلة)',
         coalesce((select default_version from pg_available_extensions where name='pg_cron'), 'الامتداد مش متاح أصلًا على السيرفر')

  union all
  select 90, '(٩) دوال الإغلاق', 'أسماء دوال فيها auto/close/release/expire/done',
         coalesce((select string_agg(p.proname, ', ' order by p.proname)
                     from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                    where n.nspname='public'
                      and (p.proname ilike '%auto%' or p.proname ilike '%close%'
                           or p.proname ilike '%release%' or p.proname ilike '%expire%'
                           or p.proname ilike '%done%' or p.proname ilike '%sweep%')), 'مفيش')

  union all
  select 91, '(٩) دوال الإغلاق', 'أسماء دوال بتغيّر svc_orders.status أو svc_jobs.status',
         coalesce((select string_agg(p.proname, ', ' order by p.proname)
                     from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                    where n.nspname='public'
                      and (p.prosrc ilike '%update public.svc_orders%set%status%'
                        or p.prosrc ilike '%update svc_orders%set%status%'
                        or p.prosrc ilike '%set status = ''completed''%'
                        or p.prosrc ilike '%set status = ''provider_done''%')), 'مفيش')

  union all
  select 100, '(١٠) حجم البيانات', 'عدّادات',
         'profiles: ' || (select count(*)::text from public.svc_profiles)
         || ' · providers: ' || (select count(*)::text from public.svc_providers)
         || ' · orders: ' || (select count(*)::text from public.svc_orders)
         || ' · targets: ' || (select count(*)::text from public.svc_order_targets)
         || ' · quotes: ' || (select count(*)::text from public.svc_quotes)
         || ' · push_outbox: ' || (select count(*)::text from public.svc_push_outbox)
) v
order by ord;
