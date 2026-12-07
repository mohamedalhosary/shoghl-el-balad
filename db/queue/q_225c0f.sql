select table_name, ordinal_position as pos, column_name, data_type,
       case when is_nullable='NO' then 'NOT NULL' else '' end as nullability,
       coalesce(column_default,'') as dflt
from information_schema.columns
where table_schema='public' and table_name like 'svc_job%'
order by table_name, ordinal_position;
