-- 167 — حالة طلبات العميل التجريبي وأهدافها + الأعمدة الإلزامية
select * from (
  select 'orders' as item,
         coalesce((select string_agg(o.id::text || ' st=' || o.status || ' targets=' ||
                    (select count(*)::text from public.svc_order_targets t where t.order_id = o.id) ||
                    ' prov=' || coalesce((select string_agg(left(t2.provider_id::text,8), ',') from public.svc_order_targets t2 where t2.order_id = o.id), '-'), ' | ')
                     from public.svc_orders o
                    where o.client_id = 'a72278ba-0000-0000-0000-000000000000'::uuid), '-') as v
  union all
  select 'required_cols',
         coalesce((select string_agg(column_name, ',' order by ordinal_position)
                     from information_schema.columns
                    where table_schema='public' and table_name='svc_orders' and is_nullable='NO'
                      and column_default is null), '-')
  union all
  select 'client_orders',
         coalesce((select string_agg(left(o.id::text,8) || '/' || o.status || '/t' ||
                    (select count(*)::text from public.svc_order_targets t where t.order_id = o.id), ',')
                     from public.svc_orders o
                    where o.client_id = (select user_id from public.svc_profiles where phone = '01100000106')
                    order by o.created_at desc limit 5), '-')
  union all
  select 'provider_id', (select left(user_id::text,8) from public.svc_profiles where phone = '01100000105')
) t;
