-- 175 — أعمدة جداول السوق والبوستات والفعاليات قبل الزرع
select * from (
  select 'svc_mkt_listings' as item,
         coalesce((select string_agg(column_name || case when is_nullable='NO' and column_default is null then '!' else '' end, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_mkt_listings'), '-') as v
  union all
  select 'svc_mkt_categories',
         coalesce((select string_agg(column_name || case when is_nullable='NO' and column_default is null then '!' else '' end, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_mkt_categories'), '-')
  union all
  select 'svc_mkt_sellers',
         coalesce((select string_agg(column_name || case when is_nullable='NO' and column_default is null then '!' else '' end, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_mkt_sellers'), '-')
  union all
  select 'svc_local_posts',
         coalesce((select string_agg(column_name || case when is_nullable='NO' and column_default is null then '!' else '' end, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_local_posts'), '-')
  union all
  select 'svc_community_events',
         coalesce((select string_agg(column_name || case when is_nullable='NO' and column_default is null then '!' else '' end, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_community_events'), '-')
  union all
  select 'counts',
         (select count(*)::text from public.svc_mkt_listings) || ' listings / ' ||
         (select count(*)::text from public.svc_mkt_categories) || ' mktcat / ' ||
         (select count(*)::text from public.svc_mkt_sellers) || ' sellers / ' ||
         (select count(*)::text from public.svc_local_posts) || ' posts / ' ||
         (select count(*)::text from public.svc_community_events) || ' events'
) t;
