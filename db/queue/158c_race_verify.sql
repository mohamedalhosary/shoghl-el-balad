-- 158c — إثبات النتيجة: كام تسوية اتكونت للعمولة دي وكام بند
select * from (
  select 'commission' as item, c.id::text as k,
         'status=' || c.status || ' settled_amount=' || c.settled_amount::text || ' amount=' || c.amount::text as v
    from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
   where j.is_test and c.base_amount = 200.00
  union all
  select 'settlement', s.id::text,
         'no=' || s.settlement_no || ' status=' || s.status || ' amount=' || s.amount::text || ' ref=' || coalesce(s.reference,'-') || ' note=' || coalesce(s.note,'-')
    from public.svc_commission_settlements s
   where s.id in (select i.settlement_id from public.svc_commission_settlement_items i
                    join public.svc_commissions c on c.id = i.commission_id
                    join public.svc_jobs j on j.id = c.job_id
                   where j.is_test and c.base_amount = 200.00)
  union all
  select 'item_count', 'settlements=' || (select count(*)::text from public.svc_commission_settlements s
                    where s.id in (select i.settlement_id from public.svc_commission_settlement_items i
                                     join public.svc_commissions c on c.id = i.commission_id
                                     join public.svc_jobs j on j.id = c.job_id
                                    where j.is_test and c.base_amount = 200.00)),
         'items=' || (select count(*)::text from public.svc_commission_settlement_items i
                        join public.svc_commissions c on c.id = i.commission_id
                        join public.svc_jobs j on j.id = c.job_id
                       where j.is_test and c.base_amount = 200.00)
) t;
