-- 159 — تنضيف أثر السباق: البنود، ثم التسويات اللي ملهاش بنود تانية، ثم العمولة التجريبية
with tgt as (
  select c.id as cid
    from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
   where j.is_test and c.base_amount = 200.00
), mine as (
  select i.id, i.settlement_id
    from public.svc_commission_settlement_items i join tgt on i.commission_id = tgt.cid
), only_mine as (
  select m.settlement_id
    from mine m
   group by 1
  having (select count(*) from public.svc_commission_settlement_items x where x.settlement_id = m.settlement_id)
       = (select count(*) from mine y where y.settlement_id = m.settlement_id)
), del_items as (
  delete from public.svc_commission_settlement_items i using tgt
   where i.commission_id = tgt.cid returning i.id
), del_sett as (
  delete from public.svc_commission_settlements s
   where s.id in (select settlement_id from only_mine) returning s.id
), del_comm as (
  delete from public.svc_commissions c where c.id in (select cid from tgt) returning c.id
)
select (select count(*) from del_items) as items_deleted,
       (select count(*) from del_sett) as settlements_deleted,
       (select count(*) from del_comm) as commissions_deleted,
       (select count(*) from public.svc_commissions) as commissions_left,
       (select count(*) from public.svc_commission_settlements) as settlements_left,
       (select count(*) from public.svc_commission_settlement_items) as items_left;
