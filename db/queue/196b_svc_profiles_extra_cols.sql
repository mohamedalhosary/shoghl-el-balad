-- 196b — الأعمدة اللي ما ظهرتش في 196 + هل deleted_at موجود؟
select string_agg(column_name, ', ' order by ordinal_position) as all_columns,
       count(*) as n_cols,
       bool_or(column_name = 'deleted_at') as has_deleted_at,
       bool_or(column_name = 'id') as has_id
from information_schema.columns
where table_schema = 'public' and table_name = 'svc_profiles';
