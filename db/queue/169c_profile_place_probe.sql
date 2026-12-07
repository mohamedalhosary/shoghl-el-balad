select 'cols' as k, string_agg(column_name, ',' order by column_name) as v
  from information_schema.columns
 where table_schema='public' and table_name='svc_profiles'
   and column_name in ('area_id','village_id','governorate_id')
union all
select 'prof_' || coalesce(phone,'?'), concat_ws(' | ', id::text, coalesce(area_id::text,'-'), coalesce(village_id::text,'-'), coalesce(governorate_id::text,'-'))
  from public.svc_profiles
 where phone like '%1100000106%' or phone like '%1100000105%';