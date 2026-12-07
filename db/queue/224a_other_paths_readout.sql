-- =====================================================================
-- 224a_other_paths_readout.sql
-- شغل البلد — قراءة فقط. **مفيش أي كتابة.** بياخد ثانية.
-- =====================================================================
-- البنود (هـ) و(و) من مراجعة الشريك:
--   (هـ) دوال تانية فيها address_text: svc_job_detail · svc_my_jobs ·
--        svc_admin_jobs · svc_order_snapshot_capture
--   (و) svc_offers مفتوح لـanon · svc_quotes/svc_messages على svc_order_visible
--   + svc_contact_revealed (بوابة فتح الاتصال)
--
-- النتيجة جدول واحد (item, payload) — انسخه والصقه.
-- =====================================================================

with r as (
  -- تعريفات الدوال
  select 'def:' || pr.proname as item,
         (case pr.proname
            when 'svc_job_detail' then 1 when 'svc_my_jobs' then 2
            when 'svc_admin_jobs' then 3 when 'svc_order_snapshot_capture' then 4
            when 'svc_contact_revealed' then 5 when 'svc_order_visible' then 6
            else 9 end) as ord,
         pg_get_functiondef(pr.oid) as payload
    from pg_proc pr join pg_namespace n on n.oid = pr.pronamespace
   where n.nspname = 'public'
     and pr.proname in ('svc_job_detail','svc_my_jobs','svc_admin_jobs',
                        'svc_order_snapshot_capture','svc_contact_revealed','svc_order_visible')

  -- السياسات على الجداول الحسّاسة
  union all
  select 'policy:' || p.tablename || ':' || p.policyname, 20,
         coalesce(p.cmd, '') || ' · roles=' || coalesce(array_to_string(p.roles, ','), '') ||
         ' · using=' || coalesce(p.qual, '(none)') ||
         ' · check=' || coalesce(p.with_check, '(none)')
    from pg_policies p
   where p.schemaname = 'public'
     and p.tablename in ('svc_orders','svc_quotes','svc_messages','svc_offers',
                         'svc_order_targets','svc_order_location')

  -- صلاحيات الجداول (svc_offers لـanon بالأخص)
  union all
  select 'grant:' || c.relname, 40,
         coalesce(array_to_string(c.relacl::text[], ' | '), '(default)')
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public'
     and c.relname in ('svc_offers','svc_orders','svc_quotes','svc_messages')

  -- أعمدة svc_offers (عشان نعرف فيه إيه أصلًا)
  union all
  select 'cols:svc_offers', 50,
         coalesce(string_agg(column_name || ' ' || data_type, ' | ' order by ordinal_position),
                  '(table not found)')
    from information_schema.columns
   where table_schema = 'public' and table_name = 'svc_offers'
)
select item, payload
  from r
 order by ord, item;
