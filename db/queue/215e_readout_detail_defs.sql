-- =====================================================================
-- 215e_readout_detail_defs.sql   (قراءة فقط — مفيش أي تعديل)
-- =====================================================================
-- محتاج تعريفين حيّين بالكامل عشان أعدّل عليهم بتعريف كامل (مش بقطعة):
--   • svc_my_orders
--   • svc_order_detail
-- + كل دالة تانية جسمها بيلمس address_text (عشان منسيبش باب مفتوح)
-- + الأعمدة اللي بيرجّعوها كـjsonb (بتظهر من الجسم نفسه)
-- =====================================================================

select ord, sec, item, detail
from (
  select 10 as ord, '(١) تعريفات' as sec, 'svc_my_orders — كل النسخ (تعريف كامل)' as item,
         coalesce((select string_agg(pg_get_functiondef(p.oid), E'\n\n--- --- ---\n\n')
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.proname='svc_my_orders'), 'مش موجودة') as detail

  union all
  select 11, '(١) تعريفات', 'svc_order_detail — كل النسخ (تعريف كامل)',
         coalesce((select string_agg(pg_get_functiondef(p.oid), E'\n\n--- --- ---\n\n')
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.proname='svc_order_detail'), 'مش موجودة')

  union all
  select 12, '(١) تعريفات', 'توقيعاتهم وأدوار التنفيذ',
         coalesce((select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ') → '
                                     || pg_get_function_result(p.oid)
                                     || ' · definer=' || p.prosecdef::text
                                     || ' · acl=' || coalesce(p.proacl::text,'default'), E'\n')
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.proname in ('svc_my_orders','svc_order_detail')), 'مفيش')

  union all
  select 20, '(٢) كل اللي بيلمس العنوان', 'دوال SECURITY DEFINER جسمها فيه address_text',
         coalesce((select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')'
                                     || ' · بيقرا الهوية=' || (p.prosrc ilike '%auth.uid()%')::text
                                     || ' · طول الجسم=' || length(p.prosrc)::text, E'\n' order by p.proname)
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.prosecdef and p.prosrc ilike '%address_text%'), 'مفيش')

  union all
  select 21, '(٢) كل اللي بيلمس العنوان', 'دوال SECURITY DEFINER جسمها فيه lat أو lng',
         coalesce((select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', E'\n' order by p.proname)
                     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and p.prosecdef
                      and (p.prosrc ilike '%o.lat%' or p.prosrc ilike '%o.lng%'
                           or p.prosrc ilike '%.lat,%' or p.prosrc ilike '%.lng%')), 'مفيش')

  union all
  select 30, '(٣) الواجهة', 'أعمدة svc_orders اللي بتتقرا في svc_my_orders/svc_order_detail (من الجسم)',
         'دي بتظهر من التعريفات فوق — بند ١٠ و١١ كافيين'
) v
order by ord;
