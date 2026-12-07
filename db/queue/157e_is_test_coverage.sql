-- 157e — هل الفلوس بتستثني is_test؟ (العمولة نفسها مفيهاش عمود is_test)
select * from (
  select 'fn' as kind, p.proname as name,
         (position('is_test' in pg_get_functiondef(p.oid)) > 0)::text as filters_is_test
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public'
     and p.proname ~ '(commission|collection|finance|dashboard|report|settlement|revenue|earning)'
  union all
  select 'view', c.relname, (position('is_test' in pg_get_viewdef(c.oid)) > 0)::text
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'v'
     and c.relname ~ '(commission|collection|finance|dashboard|report|settlement|revenue|earning)'
) t order by 1, 2;
