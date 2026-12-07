-- =====================================================================
-- 225c0_jobs_schema_readout.sql — قراءة فقط. مفيش أي كتابة.
-- =====================================================================
-- محتاجها عشان أحوّل السبعة `to_jsonb` في `svc_job_detail` لكائنات صريحة
-- (225c2). مش هخمّن أسماء أعمدة.
-- =====================================================================
with r as (
  select 1 as ord, 'cols:' || c.table_name as item,
         string_agg(c.column_name || ' ' || c.data_type, ' | ' order by c.ordinal_position) as payload
    from information_schema.columns c
   where c.table_schema = 'public'
     and c.table_name in ('svc_jobs','svc_job_agreements','svc_job_events',
                          'svc_commissions','svc_collections','svc_reviews')
   group by c.table_name

  union all
  select 2, 'status:svc_jobs',
         coalesce(string_agg(coalesce(status,'(NULL)') || '=' || n::text, ' · ' order by n desc), '(فاضي)')
    from (select status, count(*) n from public.svc_jobs group by 1) x

  union all
  select 3, 'check:svc_jobs_status',
         coalesce(string_agg(pg_get_constraintdef(c.oid), ' ;; '), '(مفيش قيد)')
    from pg_constraint c
   where c.conrelid = 'public.svc_jobs'::regclass and c.contype = 'c'
     and pg_get_constraintdef(c.oid) ilike '%status%'

  union all
  select 4, 'policy:svc_jobs',
         coalesce(string_agg(p.policyname || ' · ' || coalesce(p.cmd,'') ||
                             ' · roles=' || array_to_string(p.roles,',') ||
                             ' · using=' || coalesce(p.qual,'(none)'), ' ;; '), '(مفيش)')
    from pg_policies p
   where p.schemaname = 'public' and p.tablename = 'svc_jobs'
)
select item, payload from r order by ord, item;
