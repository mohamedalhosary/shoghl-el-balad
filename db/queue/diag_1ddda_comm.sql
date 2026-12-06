select 'provider_completed_before' as k,
       (select count(*)::text from public.svc_orders o
         where o.id <> '881d74b8-eb43-4646-aba6-0fb15374f901'
           and o.status='completed'
           and exists (select 1 from public.svc_order_targets t where t.order_id=o.id and t.provider_id='fe8a008c-121c-4759-bc37-0ec689384ad1')) as v
union all
select 'provider_commissions', (select coalesce(jsonb_agg(jsonb_build_object('order',c.order_id,'status',c.status,'amount',c.amount,'rate',c.rate))::text,'[]')
   from public.svc_commissions c where c.provider_id='fe8a008c-121c-4759-bc37-0ec689384ad1')
union all
select 'settings', (select jsonb_build_object('chat_unlock_enabled',chat_unlock_enabled,'contact_reveal_at',contact_reveal_at,'commission_rate',commission_rate)::text from public.svc_settings where id=1)
union all
select 'money_rows_all', (select coalesce(jsonb_agg(jsonb_build_object('state',m.money_state,'method',m.method))::text,'[]') from public.svc_order_money m where m.order_id='881d74b8-eb43-4646-aba6-0fb15374f901')
union all
select 'order_fields', (select jsonb_build_object('money_state',o.money_state,'payment_status',o.payment_status)::text from public.svc_orders o where o.id='881d74b8-eb43-4646-aba6-0fb15374f901');
