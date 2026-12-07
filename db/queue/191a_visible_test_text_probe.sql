-- 191_visible_test_text_probe.sql — فين لسه كلمة «تجربة/اختبار/بروب» في نص ظاهر للمستخدم؟
select table_name, column_name, data_type
from information_schema.columns
where table_schema = 'public'
  and table_name in ('svc_profiles', 'svc_orders', 'svc_jobs', 'svc_local_posts', 'svc_reviews')
  and data_type in ('text', 'character varying')
order by table_name, column_name;
