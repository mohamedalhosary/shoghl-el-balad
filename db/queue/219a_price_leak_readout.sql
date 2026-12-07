-- =====================================================================
-- 219a_price_leak_readout.sql   (قراءة فقط — مفيش أي تعديل)
-- =====================================================================
-- السؤال: مين بيقدر يقرا فلوس الطلب؟
--   • أعمدة الفلوس على svc_orders متاحة دلوقتي بجرانت الجدول لأي مزوّد
--     مستهدف — محتاجين نشوف الصلاحية الحالية بعينها.
--   • وأي دالة SECURITY DEFINER بترجّع فلوس للعميل — RLS مش بتحميها،
--     فمحتاجين نعرف كل واحدة وبتفحص الهوية ولا لأ.
--
-- بيورجّع:
--   ١) svc_order_detail و svc_my_orders — تعريف كامل (مصدر الحقيقة للرد)
--   ٢) كل دالة definer بتلمس أعمدة الفلوس + هل بتفحص الهوية
--   ٣) صلاحيات الأعمدة الحالية لـauthenticated / anon على أعمدة الفلوس
--   ٤) أعمدة svc_orders اللي اسمها فيه فلوس
--   ٥) نموذج من svc_order_snapshots.answers (هل فيه مفاتيح فلوس؟)
-- =====================================================================

select ord, sec, item, detail
from (
  select 10 as ord, '(١) تعريفات' as sec, 'svc_order_detail' as item,
         coalesce((select string_agg(pg_get_functiondef(p.oid), E'\n\n--- --- ---\n\n')
                     from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                    where n.nspname='public' and p.proname='svc_order_detail'), 'مش موجودة') as detail

  union all
  select 11, '(١) تعريفات', 'svc_my_orders',
         coalesce((select string_agg(pg_get_functiondef(p.oid), E'\n\n--- --- ---\n\n')
                     from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                    where n.nspname='public' and p.proname='svc_my_orders'), 'مش موجودة')

  union all
  select 20, '(٢) دوال الفلوس', 'دوال definer بتلمس agreed_price / final_price / estimate_max / collected_amount',
         coalesce((select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')'
                                     || ' · بيقرا الهوية=' || (p.prosrc ilike '%auth.uid()%')::text
                                     || ' · بيلمس svc_order_targets=' || (p.prosrc ilike '%svc_order_targets%')::text,
                                     E'\n' order by p.proname)
                     from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                    where n.nspname='public' and p.prosecdef
                      and (p.prosrc ilike '%agreed_price%' or p.prosrc ilike '%final_price%'
                           or p.prosrc ilike '%estimate_max%' or p.prosrc ilike '%collected_amount%'
                           or p.prosrc ilike '%increase_requested%')), 'مفيش')

  union all
  select 30, '(٣) الصلاحيات الحالية', 'أعمدة الفلوس: مين قادر يقراها دلوقتي',
         coalesce((select string_agg(c || ': auth=' || has_column_privilege('authenticated','public.svc_orders',c,'SELECT')::text
                                        || ' · anon=' || has_column_privilege('anon','public.svc_orders',c,'SELECT')::text,
                                     E'\n' order by c)
                     from unnest(array['estimate_max','agreed_price','final_price','increase_requested',
                                       'collected_amount','answers','address_text','lat','lng',
                                       'id','code','status','description','resident_id','provider_id']) c), 'مفيش')

  union all
  select 31, '(٣) الصلاحيات الحالية', 'صلاحيات الجدول نفسها (table-level)',
         coalesce((select string_agg(grantee || ': ' || privs, E'\n')
                     from (select grantee,
                                  string_agg(privilege_type, ', ' order by privilege_type) as privs
                             from information_schema.role_table_grants
                            where table_schema='public' and table_name='svc_orders'
                            group by grantee) g), 'مفيش')

  union all
  select 40, '(٤) أعمدة', 'كل أعمدة svc_orders اللي اسمها فيه سعر/فلوس/مبلغ',
         coalesce((select string_agg(column_name || ' · ' || data_type, ', ' order by ordinal_position)
                     from information_schema.columns
                    where table_schema='public' and table_name='svc_orders'
                      and (column_name ilike '%price%' or column_name ilike '%amount%'
                           or column_name ilike '%estimate%' or column_name ilike '%cost%'
                           or column_name ilike '%commission%' or column_name ilike '%increase%'
                           or column_name ilike '%collected%' or column_name ilike '%money%')), 'مفيش')

  union all
  select 50, '(٥) اللقطات', 'نموذج من answers (هل فيه مفاتيح فلوس أو عنوان؟)',
         coalesce((select string_agg(left(answers::text, 400), E'\n---\n')
                     from (select answers from public.svc_order_snapshots
                            where answers is not null limit 3) t), 'مفيش صفوف أو answers فاضي')
) v
order by ord;
