begin;
select set_config('request.jwt.claims',
  (select json_build_object('sub',a.user_id::text,'role','authenticated')::text
     from public.svc_admins a where a.level='super' limit 1), true);

with comp as (
  select o.code,
         (select count(*) from public.svc_order_financials f where f.order_id=o.id) as fin_rows,
         (select f.version||' rate='||f.commission_rate||' comm='||f.commission_amount||' net='||f.provider_net
            from public.svc_order_financials f where f.order_id=o.id order by f.version limit 1) as fin_detail,
         (select m.money_state from public.svc_order_money m where m.order_id=o.id limit 1) as money_state,
         o.is_test
    from public.svc_orders o
   where o.status='completed'
)
select 'reconcile' as k, public.svc_admin_reconcile()::text as v
union all
select 'completed_orders', coalesce(jsonb_agg(to_jsonb(comp))::text,'[]') from comp
union all
select 'refunds_over_paid', count(*)::text from public.svc_refunds x
 where x.amount > (select coalesce(sum(p.amount),0) from public.svc_payment_transactions p
                    where p.order_id=x.order_id and p.purpose='service' and p.status='succeeded' and not p.is_simulated)
union all
select 'refund_70551573', count(*)::text from public.svc_refunds where id::text like '70551573%';
commit;
