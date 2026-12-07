-- 155 — نفس فحص pii_scan بتاع 148 (قراءة فقط): كل جدول مقروء لـanon وفيه عمود بيانات شخصية
select 'pii_scan' as item, c.relname as k,
       string_agg(a.attname, ', ' order by a.attnum) as v
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  join pg_attribute a on a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped
 where n.nspname = 'public' and c.relkind = 'r'
   and has_table_privilege('anon', c.oid, 'SELECT')
   and a.attname ~* '(phone|mobile|whatsapp|contact|email|national_id)'
 group by c.relname
 order by c.relname;
