-- =====================================================================
-- 225c0_live_readout.sql  (v2)
-- شغل البلد — **قراءة فقط**. مفيش create ولا alter ولا grant.
-- =====================================================================
-- بترجّع كل اللي الإصدار واقف عليه في **نتيجة واحدة** (محرر Supabase
-- بيعرض آخر جملة بس، فكله union في استعلام واحد).
--
-- الأقسام: جسم svc_job_visible · جسم svc_create_order · تريجرات svc_orders ·
-- أجسام دوال المحفظة التلاتة · أعمدة svc_offers · أسماء svc_areas/svc_villages ·
-- أعمدة جداول الشغلانة الستة · قيم svc_jobs.status · قيود الحالات.
-- =====================================================================

with fn as (
  select proname, string_agg(pg_get_functiondef(oid), E'\n-- =====\n' order by oid) as def
    from pg_proc
   where proname in ('svc_job_visible','svc_create_order','svc_wallet_apply',
                     'svc_wallet_request_deposit','svc_wallet_request_withdrawal',
                     'svc_contact_revealed','svc_order_visible',
                     'svc_admin_user_set','svc_provider_docs',
                     'svc_admin_dashboard','svc_admin_reports','svc_admin_analytics')
   group by proname
)
select * from (
  select 1 as ord, 'svc_job_visible — الجسم' as section,
         coalesce((select def from fn where proname='svc_job_visible'), '(مش موجودة)') as payload
  union all
  select 2, 'svc_create_order — الجسم',
         coalesce((select def from fn where proname='svc_create_order'), '(مش موجودة)')
  union all
  select 3, 'svc_orders — التريجرات',
         coalesce((select string_agg(tgname || ' :: ' || pg_get_triggerdef(t.oid), E'\n' order by tgname)
                     from pg_trigger t
                    where t.tgrelid = 'public.svc_orders'::regclass and not t.tgisinternal),
                  '(مفيش تريجرات)')
  union all
  select 4, 'المحفظة — svc_wallet_apply',
         coalesce((select def from fn where proname='svc_wallet_apply'), '(مش موجودة)')
  union all
  select 5, 'المحفظة — svc_wallet_request_deposit',
         coalesce((select def from fn where proname='svc_wallet_request_deposit'), '(مش موجودة)')
  union all
  select 6, 'المحفظة — svc_wallet_request_withdrawal',
         coalesce((select def from fn where proname='svc_wallet_request_withdrawal'), '(مش موجودة)')
  union all
  select 7, 'svc_offers — الأعمدة',
         coalesce((select string_agg(column_name || ' ' || data_type, ', ' order by ordinal_position)
                     from information_schema.columns
                    where table_schema='public' and table_name='svc_offers'), '(الجدول مش موجود)')
  union all
  select 8, 'svc_areas — الأسماء',
         coalesce((select string_agg(name_ar, ' · ' order by name_ar) from public.svc_areas), '(فاضي)')
  union all
  select 9, 'svc_villages — الأسماء',
         coalesce((select string_agg(name_ar, ' · ' order by name_ar) from public.svc_villages), '(فاضي)')
  union all
  select 10, 'جداول الشغلانة — الأعمدة',
         coalesce((select string_agg(tbl || ': ' || cols, E'\n' order by tbl)
                     from (select c.table_name as tbl,
                                  string_agg(c.column_name || ' ' || c.data_type, ', ' order by c.ordinal_position) as cols
                             from information_schema.columns c
                            where c.table_schema='public'
                              and c.table_name in ('svc_jobs','svc_job_agreements','svc_job_events',
                                                   'svc_commissions','svc_collections','svc_reviews')
                            group by c.table_name) x), '(مفيش)')
  union all
  select 11, 'svc_jobs.status — القيم',
         coalesce((select string_agg(coalesce(status,'(NULL)') || ' = ' || n::text, ' · ' order by n desc)
                     from (select status, count(*) n from public.svc_jobs group by 1) y), '(الجدول فاضي)')
  union all
  select 12, 'svc_jobs.status — القيد',
         coalesce((select string_agg(pg_get_constraintdef(c.oid), ' ;; ')
                     from pg_constraint c
                    where c.conrelid = 'public.svc_jobs'::regclass and c.contype='c'
                      and pg_get_constraintdef(c.oid) ilike '%status%'), '(مفيش قيد)')
  union all
  select 13, 'svc_orders.status — القيد',
         coalesce((select string_agg(pg_get_constraintdef(c.oid), ' ;; ')
                     from pg_constraint c
                    where c.conrelid = 'public.svc_orders'::regclass and c.contype='c'
                      and pg_get_constraintdef(c.oid) ilike '%status%'), '(مفيش قيد)')
  union all
  select 14, 'svc_quotes.status — القيد',
         coalesce((select string_agg(pg_get_constraintdef(c.oid), ' ;; ')
                     from pg_constraint c
                    where c.conrelid = 'public.svc_quotes'::regclass and c.contype='c'
                      and pg_get_constraintdef(c.oid) ilike '%status%'), '(مفيش قيد)')
  union all
  select 15, 'svc_admin_user_set — الجسم (بتقول ok على مستخدم مش موجود؟)',
         coalesce((select def from fn where proname='svc_admin_user_set'), '(مش موجودة)')
  union all
  select 16, 'svc_provider_docs — الجسم (بترجع [] بصمت؟)',
         coalesce((select def from fn where proname='svc_provider_docs'), '(مش موجودة)')
  union all
  select 17, 'svc_admin_* — الصلاحية المطلوبة لكل دالة',
         coalesce((select string_agg(proname || ' → ' ||
                                     coalesce((select m[1] from regexp_matches(prosrc, 'svc_require_permission\(\s*''([^'']+)''', 'g') as m limit 1),
                                              '(مفيش svc_require_permission)'), E'\n' order by proname)
                     from pg_proc pr join pg_namespace n on n.oid = pr.pronamespace
                    where n.nspname='public' and pr.prokind='f' and pr.proname like 'svc\_admin\_%'),
                  '(مفيش)')
  union all
  select 18, 'svc_admin_dashboard / reports / analytics — الأجسام (بيفحصوا finance.read؟)',
         coalesce((select string_agg(proname || ' :: ' || def, E'\n\n-- =====\n' order by proname)
                     from fn where proname in ('svc_admin_dashboard','svc_admin_reports','svc_admin_analytics')),
                  '(مفيش)')
  union all
  select 19, 'svc_admin_* — مين بيفحص finance.read ومين بيرجّع مبلغ',
         coalesce((select string_agg(
                            pr.proname
                            || ' · finance.read=' || case when position('finance.read' in pr.prosrc) > 0 then '✓' else '✗' end
                            || ' · فيه مبلغ=' || case when pr.prosrc ~* '(amount|total|sum\(|revenue|commission|price|collected|paid)' then '✓' else '✗' end,
                            E'\n' order by pr.proname)
                     from pg_proc pr join pg_namespace n on n.oid = pr.pronamespace
                    where n.nspname='public' and pr.prokind='f' and pr.proname like 'svc\_admin\_%'),
                  '(مفيش)')
  union all
  select 20, 'svc_jobs — السياسات',
         coalesce((select string_agg(policyname || ' · roles=' || array_to_string(roles,',') ||
                                     ' · using=' || coalesce(qual,'(none)'), E'\n' order by policyname)
                     from pg_policies where schemaname='public' and tablename='svc_jobs'), '(مفيش)')
) t
order by ord;
