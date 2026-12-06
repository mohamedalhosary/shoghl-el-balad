select coalesce(jsonb_agg(to_jsonb(x))::text,'[]') as rows from (
  select o.code, o.status,
         (select row_to_json(f) from public.svc_order_financials f where f.order_id=o.id order by f.version desc limit 1) as fin,
         (select row_to_json(c) from public.svc_commissions c where c.order_id=o.id order by c.created_at desc limit 1) as commission,
         (select row_to_json(m) from public.svc_order_money m where m.order_id=o.id limit 1) as money,
         o.collected_amount, o.collection_method, o.final_price, o.agreed_price,
         (select count(*) from public.svc_messages msg where msg.order_id=o.id) as messages,
         o.collected_at, o.delivered_at
    from public.svc_orders o where o.code='SHB-1DDDA') x;
