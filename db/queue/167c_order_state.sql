-- 167c — أعمدة الطلبات والأهداف + طلبات العميل التجريبي
select * from (
  select 'order_cols' as item,
         coalesce((select string_agg(column_name || case when is_nullable='NO' and column_default is null then '!' else '' end, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_orders'), '-') as v
  union all
  select 'target_cols',
         coalesce((select string_agg(column_name || case when is_nullable='NO' and column_default is null then '!' else '' end, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_order_targets'), '-')
  union all
  select 'client_orders',
         coalesce((select string_agg(x.s, ',') from (
                    select left(o.id::text,8) || '/' || o.status || '/t' ||
                           (select count(*)::text from public.svc_order_targets t where t.order_id = o.id) as s
                      from public.svc_orders o
                     where o.resident_id = (select user_id from public.svc_profiles where phone = '01100000106')
                     order by o.created_at desc limit 5) x), '-')
  union all
  select 'provider', (select left(user_id::text,8) || ' ' || full_name from public.svc_profiles where phone = '01100000105')
) t;
