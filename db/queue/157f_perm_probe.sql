-- 157f — مين عنده صلاحية finance.settlements وإزاي بتتحسب
select * from (
  select 'fn' as item, p.proname as k, pg_get_functiondef(p.oid) as v
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'svc_require_permission'
  union all
  select 'tbl', c.relname, coalesce((select string_agg(column_name, ',') from information_schema.columns
                                      where table_schema='public' and table_name=c.relname), '')
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r' and c.relname ~ 'permission'
) t;
