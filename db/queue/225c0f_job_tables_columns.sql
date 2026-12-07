-- قراءة فقط — أعمدة جداول الشغلانة الستة، صف لكل جدول.
-- محتاجة لـ225c2 (السبعة to_jsonb → كائنات صريحة).
select c.table_name as section,
       string_agg(c.column_name || ' ' || c.data_type, ', ' order by c.ordinal_position) as payload
  from information_schema.columns c
 where c.table_schema = 'public'
   and c.table_name in ('svc_jobs','svc_job_agreements','svc_job_events',
                        'svc_commissions','svc_collections','svc_reviews')
 group by c.table_name
 order by c.table_name;
