-- 159 — تنضيف: مسح التسويات والعمولة التجريبية والتأكد إن العدد رجع
delete from public.svc_commission_settlements s
 where s.commission_id in (select id from public.svc_commissions where base_amount = 200.00 and rate = 0.10 and amount = 20.00);
delete from public.svc_commissions where base_amount = 200.00 and rate = 0.10 and amount = 20.00;
select 'after_cleanup' as item,
       (select count(*) from public.svc_commissions) as commissions,
       (select count(*) from public.svc_commission_settlements) as settlements;
