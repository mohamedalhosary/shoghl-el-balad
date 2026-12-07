select table_name,
       count(*) as n_cols,
       string_agg(column_name || ' ' || data_type ||
                  case when is_nullable='NO' then ' NN' else '' end ||
                  coalesce(' DEF ' || column_default, ''), ' | ' order by ordinal_position) as cols
from information_schema.columns
where table_schema='public' and table_name like 'svc_job%'
group by 1 order by 1;
