-- 196_svc_profiles_columns.sql — دليل على سبب FAIL في 190 و191:
-- «42703 · column p.id does not exist» جوه بلوك الاختبار.
select column_name, data_type, is_nullable
from information_schema.columns
where table_schema = 'public' and table_name = 'svc_profiles'
order by ordinal_position;
