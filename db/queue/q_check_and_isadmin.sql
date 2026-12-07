select 'أ: CHECK' as section, conrelid::regclass::text || ' · ' || conname as item, pg_get_constraintdef(oid) as detail
  from pg_constraint
 where contype='c' and connamespace='public'::regnamespace
   and conrelid::regclass::text in ('svc_orders','svc_quotes','svc_jobs','svc_messages','svc_provider_docs','svc_wallet_txns','svc_collections')
union all
select 'ب: svc_is_admin', pg_get_function_identity_arguments(p.oid), pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.proname='svc_is_admin'
order by section, item;
