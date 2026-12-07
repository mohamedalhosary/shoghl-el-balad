-- 181 — نفس مطلوب 167_step1 لكن بأسماء أعمدة صحيحة (قراءة فقط)
with fns as (
  select 'fn' as kind, p.proname as k, pg_get_function_identity_arguments(p.oid) as sig, pg_get_functiondef(p.oid) as v
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public'
     and p.proname in ('svc_catalog_summary','svc_popular_categories','svc_catalog_full','svc_service_stats','svc_scope_area')
), cols as (
  select 'col' as kind, t.table_name || '.' || c.column_name as k, c.data_type as sig,
         case when c.is_nullable = 'NO' then 'NOT NULL' else '' end as v
    from information_schema.columns c
    join (values ('svc_villages'),('svc_areas')) t(table_name) on t.table_name = c.table_name
   where c.table_schema = 'public'
), fks as (
  select 'fk' as kind, con.conname as k, con.conrelid::regclass::text as sig,
         con.confrelid::regclass::text || '.' || (select attname from pg_attribute where attrelid = con.confrelid and attnum = con.confkey[1]) as v
    from pg_constraint con
   where con.contype = 'f' and (con.conrelid::regclass::text in ('svc_villages','svc_areas') or con.confrelid::regclass::text in ('svc_villages','svc_areas'))
), ids as (
  select 'id' as kind, 'area:فاقوس' as k, a.id::text as sig, a.name_ar as v from public.svc_areas a where a.name_ar like '%فاقوس%'
  union all
  select 'id', 'village:فاقوس', v.id::text, v.name_ar from public.svc_villages v where v.name_ar like '%فاقوس%' limit 3
), base as (
  select 'call' as kind, 'summary(NULL)' as k, '' as sig,
         left(to_jsonb(public.svc_catalog_summary(null))::text, 200) as v
  union all select 'call','summary(area فاقوس)','', left(to_jsonb(public.svc_catalog_summary((select id from public.svc_areas where name_ar like '%فاقوس%' limit 1)))::text, 200)
  union all select 'call','summary(village فاقوس)','', left(to_jsonb(public.svc_catalog_summary((select id from public.svc_villages where name_ar like '%فاقوس%' limit 1)))::text, 200)
  union all select 'call','popular(NULL)', '', left(to_jsonb(public.svc_popular_categories(null, 3))::text, 200)
  union all select 'call','scope_area(NULL)', '', coalesce(public.svc_scope_area(null)::text,'NULL')
  union all select 'call','catalog_full(NULL) cats', '', (select count(*)::text from jsonb_array_elements(to_jsonb(public.svc_catalog_full(null))->'categories'))
)
select kind, k, sig, v from fns
union all select kind, k, sig, v from cols
union all select kind, k, sig, v from fks
union all select kind, k, sig, v from ids
union all select kind, k, sig, v from base;
