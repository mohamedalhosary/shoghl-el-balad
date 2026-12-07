-- 195c: read-only proof that the guards are inside the live function bodies.
select p.proname,
       case when p.prosrc ~* 'cancelled' then 'PASS' else 'FAIL' end as cancelled_guard,
       case when p.prosrc ilike '%village_ids%' and p.prosrc ilike '%is_primary%' then 'PASS' else 'FAIL' end as village_keys,
       pg_get_function_identity_arguments(p.oid) as sig
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in ('svc_job_settle','svc_wallet_charge_commission','svc_provider_detail')
order by 1;
