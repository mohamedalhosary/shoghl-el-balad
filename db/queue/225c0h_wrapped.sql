with x as (
-- قراءة فقط — نتيجة واحدة
-- (أ) التلات أسماء المعروفة: موجودة ولا لأ، وبأي توقيع
-- (ب) **سطح RPC كامل**: كل دوال public اللي بترجّع jsonb — عشان اللوحة تطابق
--     قايمة RPCS كلها مرة واحدة بدل ما نلقط اسم اسم بالصدفة
-- (ج) أي دالة اسمها فيه open_status أو area
--
-- **ملاحظة مهمة:** خطأ PGRST202 بيطلع كمان لما **أسماء الباراميترز** مختلفة،
-- مش بس لما الدالة مش موجودة. عشان كده القسم (ب) بيطبع أسماء الباراميترز،
-- مش الأسماء بس.
with wanted(n) as (
  values ('svc_admin_orders'),          -- RPCS.orders — صفحة الطلبات
         ('svc_admin_area_open_status'),-- ٤٠٤ PGRST202 — فتح وقفل المناطق
         ('svc_area_open_status'),      -- الاقتراح اللي السيرفر رجّعه
         ('svc_retention_policy'),      -- مفتاح ميت في اللوحة
         ('svc_orders')                 -- اتفحص قبل كده، سايبها للمقارنة
), a as (
  select 'أ: المطلوب بالاسم' as section,
         w.n as item,
         coalesce((select string_agg(p.oid::regprocedure::text
                                     || ' · definer=' || p.prosecdef
                                     || ' · args=' || pg_get_function_arguments(p.oid), ' ⟂ ')
                     from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
                    where ns.nspname = 'public' and p.proname = w.n),
                  '❌ مش موجودة') as detail
    from wanted w
), b as (
  select 'ب: سطح RPC (يرجّع jsonb)',
         p.proname,
         p.oid::regprocedure::text
         || ' · definer=' || p.prosecdef
         || ' · args=' || pg_get_function_arguments(p.oid)
    from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
   where ns.nspname = 'public'
     and p.prorettype = 'jsonb'::regtype
     and p.prokind = 'f'
), c as (
  select 'ج: اسم فيه open_status/area',
         p.proname,
         p.oid::regprocedure::text || ' · definer=' || p.prosecdef
    from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
   where ns.nspname = 'public'
     and (p.proname ilike '%open_status%' or p.proname ilike '%area%')
)
select section, item, detail
  from (select * from a union all select * from b union all select * from c) x
 order by section, item
)
select section, count(*) as n, string_agg(item || ' :: ' || replace(detail, E'\n', ' '), E'\n' order by item) as all_items
from x group by section order by section;
