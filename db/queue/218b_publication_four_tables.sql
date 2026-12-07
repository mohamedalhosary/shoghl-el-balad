-- 218b — قراءة فقط. مفيش أي كتابة أو تعديل.
-- الشريك وسّع سؤال الـpublication لأربع جداول. الملف ده بيجاوب بشكل قاطع
-- (وجود الجدول أو غيابه) عشان مفيش لبس بين "مش موجود" و"الاستعلام مغطّاش".

-- 1) كل الجداول اللي فعلاً في supabase_realtime. لو الجدول مش في القايمة دي يبقى مش منشور.
select '1) ALL tables in supabase_realtime' as section,
       schemaname, tablename
  from pg_publication_tables
 where pubname = 'supabase_realtime'
 order by schemaname, tablename;

-- 2) إجابة قاطعة لكل جدول من الأربعة
select '2) per-table verdict' as section,
       t.tbl,
       exists (
         select 1 from pg_publication_tables pt
          where pt.pubname = 'supabase_realtime'
            and pt.schemaname = 'public'
            and pt.tablename = t.tbl
       ) as in_realtime,
       coalesce((
         select c.relreplident::text from pg_class c
          join pg_namespace n on n.oid = c.relnamespace
          where n.nspname = 'public' and c.relname = t.tbl
       ), '(table missing)') as replica_identity
  from (values ('svc_orders'),
               ('svc_quote_events'),
               ('svc_order_snapshots'),
               ('svc_order_location')) as t(tbl);

-- 3) أي publications تانية غير supabase_realtime (لو فيه واحدة منشورة، نفس الخطر)
select '3) all publications' as section,
       pubname, puballtables, pubinsert, pubupdate, pubdelete, pubtruncate
  from pg_publication
 order by pubname;

-- 4) triggers على التلات جداول التانية (مش svc_orders بس)
select '4) triggers on the other three tables' as section,
       c.relname as tbl,
       t.tgname,
       case when t.tgtype & 2 = 2 then 'BEFORE' when t.tgtype & 64 = 64 then 'INSTEAD' else 'AFTER' end as timing,
       case when t.tgtype & 4 = 4 then 'INSERT ' else '' end ||
       case when t.tgtype & 16 = 16 then 'UPDATE ' else '' end ||
       case when t.tgtype & 8 = 8 then 'DELETE ' else '' end as events,
       p.proname as fn
  from pg_trigger t
  join pg_class c on c.oid = t.tgrelid
  join pg_proc p on p.oid = t.tgfoid
 where c.relname in ('svc_quote_events','svc_order_snapshots','svc_order_location')
   and not t.tgisinternal
 order by c.relname, t.tgname;
