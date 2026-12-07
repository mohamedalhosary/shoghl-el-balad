-- 170 — أول توكن جهاز يظهر
select * from (
  select 'tokens' as item,
         (select count(*)::text from public.svc_device_tokens) || ' صف' as v
  union all
  select 'latest',
         coalesce((select string_agg(x.s, ' | ') from (
                    select left(d.user_id::text,8) || '/' || d.platform || '/' || coalesce(d.app_version,'-') || '/' || left(d.token,10) || '…/' || d.is_active::text as s
                      from public.svc_device_tokens d order by d.created_at desc limit 3) x), '(فاضي)')
) t;
