-- =====================================================================
-- 209a_conversations_columns.sql   (قراءة فقط)
--   أعمدة svc_conversations و svc_message_reads — عشان أضيف فحص الطرفين
--   في svc_conversation_read من غير تخمين.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

insert into _r (ord, sec, item, detail)
select 10, '(أ) svc_conversations', column_name || ' · ' || data_type || ' · ' || is_nullable,
       coalesce('default ' || column_default,'')
  from information_schema.columns
 where table_schema='public' and table_name='svc_conversations'
 order by ordinal_position;

insert into _r (ord, sec, item, detail)
select 11, '(أ) svc_conversations', 'عدد الصفوف', count(*)::text from public.svc_conversations;

insert into _r (ord, sec, item, detail)
select 12, '(أ) svc_conversations', 'صف كامل كمثال', left(to_jsonb(t)::text, 1200)
  from (select * from public.svc_conversations order by 1 limit 1) t;

insert into _r (ord, sec, item, detail)
select 13, '(أ) svc_conversations', 'المفاتيح الأجنبية',
       coalesce(string_agg(conname || ': ' || pg_get_constraintdef(oid), ' · '), 'مفيش')
  from pg_constraint
 where conrelid='public.svc_conversations'::regclass and contype='f';

insert into _r (ord, sec, item, detail)
select 20, '(ب) svc_message_reads', column_name || ' · ' || data_type || ' · ' || is_nullable,
       coalesce('default ' || column_default,'')
  from information_schema.columns
 where table_schema='public' and table_name='svc_message_reads'
 order by ordinal_position;

insert into _r (ord, sec, item, detail)
select 21, '(ب) svc_message_reads', 'عدد الصفوف', count(*)::text from public.svc_message_reads;

insert into _r (ord, sec, item, detail)
select 30, '(ج) سياسات', c.relname || ' · rls=' || c.relrowsecurity::text,
       coalesce((select string_agg(p.polname || ' [' || p.polcmd::text || '] ' ||
                    coalesce(pg_get_expr(p.polqual,p.polrelid),'—'), ' · ')
                 from pg_policy p where p.polrelid=c.oid), 'مفيش')
  from pg_class c join pg_namespace n on n.oid=c.relnamespace
 where n.nspname='public' and c.relname in ('svc_conversations','svc_message_reads');

select sec, item, detail from _r order by ord, item;
