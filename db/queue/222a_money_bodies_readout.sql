-- =====================================================================
-- 222a_money_bodies_readout.sql
-- شغل البلد — قراءة فقط. **مفيش أي كتابة.** بياخد ثانية.
-- =====================================================================
-- مسار الفلوس: محتاج الأجسام الحيّة الحرفية لـ:
--   svc_accept_quote · svc_provider_status · svc_agree
-- + قيد الحالات الحقيقي من القاعدة (مش من الذاكرة)
-- + أعمدة الجداول اللي بيتعاملوا معاها
--
-- الطريقة: شغّل الملف كله. النتيجة جدول واحد بعمودين (item, payload) —
-- انسخه والصقه في الرسالة.
-- =====================================================================

with r as (
  select 'def:svc_accept_quote'::text as item, 1 as ord,
         coalesce((select pg_get_functiondef(pr.oid)
                     from pg_proc pr join pg_namespace n on n.oid = pr.pronamespace
                    where n.nspname = 'public' and pr.proname = 'svc_accept_quote'
                    order by pr.oid limit 1), '(not found)') as payload

  union all
  select 'def:svc_provider_status', 2,
         coalesce((select pg_get_functiondef(pr.oid)
                     from pg_proc pr join pg_namespace n on n.oid = pr.pronamespace
                    where n.nspname = 'public' and pr.proname = 'svc_provider_status'
                    order by pr.oid limit 1), '(not found)')

  union all
  select 'def:svc_agree', 3,
         coalesce((select pg_get_functiondef(pr.oid)
                     from pg_proc pr join pg_namespace n on n.oid = pr.pronamespace
                    where n.nspname = 'public' and pr.proname = 'svc_agree'
                    order by pr.oid limit 1), '(not found)')

  -- قيد الحالات الحقيقي — القيم المسموحة بالحرف
  union all
  select 'check:svc_orders_status', 4,
         coalesce((select pg_get_constraintdef(c.oid)
                     from pg_constraint c
                     join pg_class t on t.oid = c.conrelid
                     join pg_namespace n on n.oid = t.relnamespace
                    where n.nspname = 'public' and t.relname = 'svc_orders'
                      and c.contype = 'c'
                      and pg_get_constraintdef(c.oid) ilike '%status%'
                    order by c.conname limit 1), '(not found)')

  -- التوقيعات + الصلاحيات
  union all
  select 'sig_acl', 5,
         coalesce(string_agg(
                    pr.oid::regprocedure::text
                    || ' returns ' || pg_get_function_result(pr.oid)
                    || ' · definer=' || pr.prosecdef::text
                    || ' · acl=' || coalesce(pr.proacl::text, '(default)'),
                    ' ;; ' order by pr.oid::regprocedure::text), '(none)')
    from pg_proc pr join pg_namespace n on n.oid = pr.pronamespace
   where n.nspname = 'public'
     and pr.proname in ('svc_accept_quote','svc_provider_status','svc_agree')

  union all
  select 'cols:svc_quotes', 6,
         coalesce(string_agg(c.column_name || ' ' || c.data_type, ' | '
                             order by c.ordinal_position), '(table not found)')
    from information_schema.columns c
   where c.table_schema = 'public' and c.table_name = 'svc_quotes'

  union all
  select 'cols:svc_orders_money', 7,
         coalesce(string_agg(c.column_name || ' ' || c.data_type, ' | '
                             order by c.ordinal_position), '(table not found)')
    from information_schema.columns c
   where c.table_schema = 'public' and c.table_name = 'svc_orders'
     and c.column_name in ('id','provider_id','resident_id','status',
                           'estimate_max','agreed_price','final_price',
                           'increase_requested','increase_approved',
                           'collected_amount','collected_by','collected_at',
                           'collection_method','provider_confirmed_at',
                           'resident_confirmed_at','updated_at')

  union all
  select 'cols:svc_quote_events', 8,
         coalesce(string_agg(c.column_name || ' ' || c.data_type, ' | '
                             order by c.ordinal_position), '(table not found)')
    from information_schema.columns c
   where c.table_schema = 'public' and c.table_name = 'svc_quote_events'
)
select item, payload
  from r
 order by ord, item;
