-- 200: read-only probe — does svc_create_order actually persist p_targets / p_mode?
-- Why: the app already sends p_mode='direct' and p_targets=[provider_id] when the
-- order is started from a provider page (app/lib/screens/providers.dart:319-326,
-- app/lib/data/api.dart:1184-1198). Defect "direct order must carry the provider"
-- therefore lives server-side if it is real. This statement prints the live body.
select p.oid::regprocedure as fn, pg_get_functiondef(p.oid) as src
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.proname = 'svc_create_order';
