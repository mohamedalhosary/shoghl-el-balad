-- =====================================================================
-- 218a_phone_guard_readout.sql   (قراءة فقط — مفيش أي تعديل)
-- =====================================================================
-- محتاج أعرف مكانين بالظبط عشان حارس رقم الموبايل:
--   (أ) دالة إنشاء الطلب — svc_create_order (تعريف حيّ كامل)
--   (ب) كل دالة بتدخل رسالة في svc_messages وهو لسه غير معيّن
--       (اسمها وتوقيعها وتعريفها الكامل — مش هخمّن اسم دالة الشات)
-- + تعريف svc_notify (عشان أعرف شكل الإشعار الداخلي لو احتجناه)
-- =====================================================================

select ord, sec, item, detail
from (
  select 10 as ord, '(أ) إنشاء الطلب' as sec, 'svc_create_order — التعريف الحيّ الكامل' as item,
         coalesce((select string_agg(pg_get_functiondef(p.oid), E'\n\n--- --- ---\n\n')
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.proname='svc_create_order'), 'مش موجودة') as detail

  union all
  select 11, '(أ) إنشاء الطلب', 'svc_create_order — التوقيع + هل فيه حارس direct (199)؟',
         coalesce((select p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ') → ' || pg_get_function_result(p.oid)
                          || ' · فيه حارس direct=' || (p.prosrc ilike '%verification_status%')::text
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.proname='svc_create_order'), 'مش موجودة')

  union all
  select 12, '(أ) إنشاء الطلب', 'دوال تانية بتعمل insert في svc_orders (لو الإنشاء مش من مكان واحد)',
         coalesce((select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', E'\n' order by p.proname)
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public'
                      and (p.prosrc ilike '%insert into public.svc_orders%' or p.prosrc ilike '%insert into svc_orders%')), 'مفيش')

  union all
  select 20, '(ب) الرسائل', 'كل دالة بتعمل insert في svc_messages — الاسم والتوقيع',
         coalesce((select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')'
                                     || ' · بتبعت كعميل=' || (p.prosrc ilike '%''resident''%')::text, E'\n' order by p.proname)
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public'
                      and (p.prosrc ilike '%insert into public.svc_messages%' or p.prosrc ilike '%insert into svc_messages%')), 'مفيش')

  union all
  select 21, '(ب) الرسائل', 'التعريف الكامل للدوال اللي بتبعت كعميل (resident)',
         coalesce((select string_agg(pg_get_functiondef(p.oid), E'\n\n--- --- ---\n\n')
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public'
                      and (p.prosrc ilike '%insert into public.svc_messages%' or p.prosrc ilike '%insert into svc_messages%')
                      and p.prosrc ilike '%''resident''%'), 'مفيش')

  union all
  select 22, '(ب) الرسائل', 'أعمدة svc_messages',
         coalesce((select string_agg(column_name || ' · ' || data_type
                            || case when is_nullable='NO' then ' · NOT NULL' else '' end
                            || coalesce(' · default ' || column_default,''), E'\n' order by ordinal_position)
                     from information_schema.columns
                    where table_schema='public' and table_name='svc_messages'), 'مش موجود')

  union all
  select 30, '(ج) مساعدات', 'svc_notify — التعريف (لو محتاج إشعار داخلي عند الرفض)',
         coalesce((select pg_get_functiondef(p.oid)
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.proname='svc_notify'), 'مش موجودة')

  union all
  select 31, '(ج) مساعدات', 'هل فيه دالة تطبيع نص موجودة أصلًا؟ (منع التكرار)',
         coalesce((select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', E'\n' order by p.proname)
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public'
                      and (p.proname ilike '%norm%' or p.proname ilike '%phone%' or p.proname ilike '%sanitize%')
                      and p.prosrc ilike '%regexp_replace%'), 'مفيش')
) v
order by ord;
