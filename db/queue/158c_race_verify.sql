-- 158c — إثبات: كام تسوية وكام بند اتكونوا للعمولة دي
select * from (
  select 'commission' as item, c.status as k,
         'settled_amount=' || c.settled_amount::text || ' amount=' || c.amount::text || ' base=' || c.base_amount::text as v
    from public.svc_commissions c where c.id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid
  union all
  select 'settlement', s.settlement_no,
         'status=' || s.status || ' amount=' || s.amount::text || ' ref=' || coalesce(s.reference,'-') || ' note=' || coalesce(s.note,'-')
    from public.svc_commission_settlements s
   where s.id in (select i.settlement_id from public.svc_commission_settlement_items i where i.commission_id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid)
  union all
  select 'counts', 'settlements=' || (select count(*)::text from public.svc_commission_settlements s
                                        where s.id in (select i.settlement_id from public.svc_commission_settlement_items i
                                                        where i.commission_id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid)),
         'items=' || (select count(*)::text from public.svc_commission_settlement_items i where i.commission_id = 'aaaaaaaa-0000-4000-8000-000000000001'::uuid)
) t;
