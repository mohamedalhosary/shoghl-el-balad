-- 157f — هل فيه دالة بتجمّع حالات العمولات بـNOT IN أو <> (يعني 'void' هيتسرّب للإيراد)؟
select * from (
  select p.proname as fn,
         (position('not in' in lower(pg_get_functiondef(p.oid))) > 0)::text as has_not_in,
         (position('<>' in pg_get_functiondef(p.oid)) > 0)::text as has_neq,
         (position('void' in lower(pg_get_functiondef(p.oid))) > 0)::text as mentions_void
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public'
     and p.proname in ('svc_admin_finance_dashboard','svc_admin_finance_summary','svc_admin_dashboard',
                       'svc_admin_analytics','svc_admin_export_commissions','svc_admin_export',
                       'svc_my_commissions','svc_provider_debt','svc_job_settle','svc_wallet_charge_commission',
                       'svc_commission_rate_for','svc_admin_commission_status','svc_admin_commission_due',
                       'svc_admin_commissions','svc_commission_adjust')
) t order by 1;
