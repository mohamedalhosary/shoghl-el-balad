-- 165 — جاهزية الإشعارات: شكل الـoutbox، مين بيحط فيه، والأجهزة المسجلة
select * from (
  select 'outbox_cols' as item,
         coalesce((select string_agg(column_name, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_push_outbox'), '-') as v
  union all
  select 'outbox_count', (select count(*)::text from public.svc_push_outbox)
  union all
  select 'push_tables', coalesce((select string_agg(table_name, ',')
                                    from information_schema.tables
                                   where table_schema='public' and table_name ~ '(push|device|token)'), '-')
  union all
  select 'enqueuers', coalesce((select string_agg(p.proname, ',')
                                   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                                  where n.nspname='public' and position('svc_push_outbox' in p.prosrc) > 0), '-')
  union all
  select 'test_profiles', coalesce((select string_agg(p.phone || '=' || left(p.user_id::text,8) || '/' || p.role, ',')
                                       from public.svc_profiles p
                                      where p.phone in ('01100000105','01100000106','01100000107','01000000003')), '-')
) t;
