-- 166 — توصيل الإشعارات: مين بينادي svc_push_enqueue، والترايجارات، والأجهزة
select * from (
  select 'device_tokens' as item,
         (select count(*)::text from public.svc_device_tokens) || ' صف · أعمدة: ' ||
         coalesce((select string_agg(column_name, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_device_tokens'), '-') as v
  union all
  select 'tokens_test_users',
         coalesce((select string_agg(p.phone || '=' || t.c::text, ',')
                     from public.svc_profiles p
                     left join lateral (select count(*) c from public.svc_device_tokens d where d.user_id = p.user_id) t on true
                    where p.phone in ('01100000105','01100000106')), '-')
  union all
  select 'calls_enqueue',
         coalesce((select string_agg(p.proname, ',') from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                    where n.nspname='public' and position('svc_push_enqueue' in p.prosrc) > 0), '-')
  union all
  select 'push_triggers',
         coalesce((select string_agg(c.relname || '.' || tg.tgname || '→' || p.proname, ' | ')
                     from pg_trigger tg join pg_class c on c.oid = tg.tgrelid
                     join pg_proc p on p.oid = tg.tgfoid
                    where not tg.tgisinternal and p.proname ~ 'push'), '-')
) t;
