-- 150 — توليد DDL كامل للـviews العامة من الحالة الحقيقية على الحي (سكيما بس، مفيش داتا)
select 'ddl' as item, c.relname as k,
       format('CREATE OR REPLACE VIEW public.%I WITH (security_barrier = true) AS %s;', c.relname, pg_get_viewdef(c.oid, true)) as v
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relname in ('svc_public_providers','svc_public_reviews','svc_public_settings','svc_public_jobs') and c.relkind = 'v'
union all
select 'owner', c.relname, format('ALTER VIEW public.%I OWNER TO %I;', c.relname, pg_get_userbyid(c.relowner))
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relname in ('svc_public_providers','svc_public_reviews','svc_public_settings','svc_public_jobs') and c.relkind = 'v'
union all
select 'grant', c.relname, format('GRANT SELECT ON public.%I TO %I;', c.relname, a.grantee::regrole::text)
  from pg_class c join pg_namespace n on n.oid = c.relnamespace, aclexplode(c.relacl) a
 where n.nspname = 'public' and c.relname in ('svc_public_providers','svc_public_reviews','svc_public_settings','svc_public_jobs')
   and c.relkind = 'v' and a.privilege_type = 'SELECT' and a.grantee::regrole::text in ('anon','authenticated')
order by 1 desc, 2;
