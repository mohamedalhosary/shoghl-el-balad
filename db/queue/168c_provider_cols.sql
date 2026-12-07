-- 168c — أعمدة svc_providers + هل فيه صف للرقم التجريبي
select * from (
  select 'cols' as item,
         coalesce((select string_agg(column_name || ':' || data_type || case when is_nullable='NO' and column_default is null then '!' else '' end, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_providers'), '-') as v
  union all
  select 'row_105',
         coalesce((select p.id::text || ' user=' || coalesce(p.user_id::text,'-')
                     from public.svc_providers p
                    where p.user_id = (select user_id from public.svc_profiles where phone='01100000105')), 'مفيش صف مزوّد')
  union all
  select 'count', (select count(*)::text from public.svc_providers)
) t;
