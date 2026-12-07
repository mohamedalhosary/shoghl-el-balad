-- 168b — شكل svc_providers وربطه بالبروفايل
select * from (
  select 'provider_cols' as item,
         coalesce((select string_agg(column_name || case when is_nullable='NO' and column_default is null then '!' else '' end, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_providers'), '-') as v
  union all
  select 'row_105',
         coalesce((select p.id::text || ' user=' || coalesce(p.user_id::text,'-') || ' name=' || coalesce(p.display_name,'-')
                     from public.svc_providers p
                    where p.user_id = (select user_id from public.svc_profiles where phone='01100000105')), 'مفيش صف مزوّد للرقم ده')
  union all
  select 'providers_sample',
         coalesce((select string_agg(x.s, ' | ') from (
                    select left(p.id::text,8) || '/' || coalesce(left(p.user_id::text,8),'-') || '/' || coalesce(p.status,'-') as s
                      from public.svc_providers p order by p.id limit 4) x), '-')
) t;
