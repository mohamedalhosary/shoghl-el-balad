select p.proname,
       p.prosecdef,
       p.proowner::regrole as owner,
       pg_get_function_identity_arguments(p.oid) as args,
       pg_get_function_result(p.oid) as returns
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public'
   and p.proname in ('svc_orders','svc_order_detail','svc_job_detail',
                     'svc_my_receipts','svc_my_payouts','svc_my_commissions',
                     'svc_open_dispute','svc_collection_submit',
                     'svc_me','svc_catalog','svc_places','svc_area_open_status')
 order by p.proname, args;
