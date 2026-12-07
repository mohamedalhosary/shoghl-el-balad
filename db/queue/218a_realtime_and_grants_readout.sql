-- 218a — قراءة فقط. مفيش أي كتابة أو تعديل.
-- الغرض: الإجابة على أسئلة الشريك: هل svc_orders في supabase_realtime؟
-- وهل جرانتس anon على الدوال صريحة (مش من PUBLIC)؟
select '1) realtime publication' as section, * from (
  select schemaname, tablename
    from pg_publication_tables
   where pubname = 'supabase_realtime'
) x;

select '2) realtime publications list' as section, pubname, puballtables, pubinsert, pubupdate, pubdelete
  from pg_publication;

select '3) triggers on svc_orders' as section,
       t.tgname,
       case when t.tgtype & 2 = 2 then 'BEFORE' when t.tgtype & 64 = 64 then 'INSTEAD' else 'AFTER' end as timing,
       case when t.tgtype & 4 = 4 then 'INSERT ' else '' end ||
       case when t.tgtype & 16 = 16 then 'UPDATE ' else '' end ||
       case when t.tgtype & 8 = 8 then 'DELETE ' else '' end as events,
       p.proname as fn
  from pg_trigger t
  join pg_class c on c.oid = t.tgrelid
  join pg_proc p on p.oid = t.tgfoid
 where c.relname = 'svc_orders' and not t.tgisinternal
 order by 1;

select '4) anon EXECUTE on push-related functions (explicit vs via PUBLIC)' as section,
       p.proname,
       has_function_privilege('anon', p.oid, 'EXECUTE')          as anon_exec,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as auth_exec,
       coalesce(array_to_string(p.proacl::text[], ' | '), '(default: PUBLIC)') as acl
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public'
   and (p.proname like 'svc_order_%' or p.proname like 'svc_push_%' or p.proname like 'svc_conversation%')
 order by p.proname;

select '5) default privileges for functions in public' as section,
       pg_get_userbyid(d.defaclrole) as grantor,
       d.defaclobjtype,
       d.defaclacl::text
  from pg_default_acl d
 where d.defaclobjtype = 'f';

select '6) svc_order_snapshots policy + columns' as section,
       pol.polname, pg_get_expr(pol.polqual, pol.polrelid) as using_expr
  from pg_policy pol join pg_class c on c.oid = pol.polrelid
 where c.relname in ('svc_order_snapshots','svc_quote_events','svc_orders','svc_quotes','svc_messages');
