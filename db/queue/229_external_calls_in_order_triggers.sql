-- =====================================================================
-- 229_external_calls_in_order_triggers.sql  (النسخة ٣)
-- هل أي تريجر على `svc_orders` — أو على جدول بيوصله — ممكن يوصل لنداء خارجي؟
-- =====================================================================
-- **النسخ القديمة ملغية:** `816591db` (v1) · `9dd59d90` (v2 — رمى `42P21`).
--
-- اللي اتصلح في v2:
--   ١) السلسلة: جراف كامل (جدول→تريجر · دالة→دالة · دالة→جدول) بدل جسم واحد.
--   ٢) تريجرات UPDATE بالشرط `tgtype & 16`، مش بقايمة أسماء.
--   ٣) النمط بيدوّر على **اسم الامتداد** مش اسم الدالة.
--   ٤) `pronamespace` على كل join.
--   ٥) «الامتداد مش مركّب» ≠ «مفيش نداء».
--
-- اللي اتصلح في v3:
--   ٦) **النطاق كان `public` بس — وده كان بيخلي الحكم غلط.** Supabase webhook
--      بينادي `supabase_functions.http_request` — schema تانية. تريجر على
--      `svc_orders` بيشاور على دالة بره `public` كان بيطلع «مفيش مسار»
--      والمسار موجود. القسم (٣) بقى بيسرد **كل** تريجر على `svc_orders`
--      بأي schema، **وكل** تريجر في `public` بيشاور على دالة بره `public`.
--   ٧) `42P21`: `WITH RECURSIVE` بيرفض لما الطرف غير المتكرر والطرف المتكرر
--      يختلفوا في الـcollation. `pg_class.relname` و`pg_proc.proname` نوعهم
--      `name` وcollation بتاعهم `"C"`، والنص الحرفي `"default"`.
--      **`collate "C"` اتحط على الطرفين، وعلى كل مصدر اسم.**
--   ٨) SQL ديناميكي = **فجوة مفتوحة**، مش `pass`.
--
-- ---------------------------------------------------------------------
-- الحدود — مقروءة قبل النتيجة
-- ---------------------------------------------------------------------
--   ⛔ (أ) SQL ديناميكي (`execute format(...)`) — الجسم مش فيه اسم الامتداد.
--        بيتسجل **فجوة**، والحكم بيقول «مش قادر أحدد».
--   ⛔ (ب) دوال مكتوبة بلغة مش SQL/plpgsql — جسمها مش نص. القسم (٣)
--        بيسرد كل تريجر بيشاور على دالة بره `public`، وده اللي بيغطيها.
--   ⛔ (ج) العمق محدود بـ٨.
--   ⛔ (د) الأسماء بتتطابق بالكلمة الكاملة.
--
-- الملف كله قراءة. مفيش كتابة على أي جدول.
-- =====================================================================

-- ---------------------------------------------------------------------
-- (٠) الامتدادات — قبل أي حكم
-- ---------------------------------------------------------------------
select e.name as extension,
       case when x.extname is null then 'مش مركّب' else 'مركّب (v' || x.extversion || ')' end as status
  from (values ('pg_net'), ('http'), ('dblink'), ('supabase_functions')) e(name)
  left join pg_extension x on x.extname = e.name
 order by e.name;

-- ---------------------------------------------------------------------
-- (١) دوال `public` اللي جسمها فيه نمط نداء خارجي
-- ---------------------------------------------------------------------
select p.proname,
       pg_get_function_identity_arguments(p.oid) as args,
       p.prosecdef as security_definer,
       left(regexp_replace(p.prosrc, '\s+', ' ', 'g'), 120) as body_head
  from pg_proc p
 where p.pronamespace = 'public'::regnamespace
   and regexp_replace(p.prosrc, '--[^\n]*', '', 'g')
       ~* '(^|[^a-z0-9_])(net\.|pg_net|dblink|supabase_functions|http_(get|post|put|patch|delete|head|send))'
 order by p.proname;

-- ---------------------------------------------------------------------
-- (٢) تريجرات `svc_orders` اللي بتفجّر على UPDATE + الأعمدة
-- ---------------------------------------------------------------------
select t.tgname,
       case when (t.tgtype & 16) <> 0 then 'نعم' else 'لأ' end as fires_on_update,
       coalesce(
         (select string_agg(a.attname, ', ' order by u.ord)
            from unnest(t.tgattr) with ordinality as u(attnum, ord)
            join pg_attribute a on a.attrelid = t.tgrelid and a.attnum = u.attnum),
         'كل الأعمدة') as update_of_columns,
       t.tgfoid::regprocedure as trigger_function,
       pg_get_triggerdef(t.oid) as triggerdef
  from pg_trigger t
  join pg_class c on c.oid = t.tgrelid
 where c.relname = 'svc_orders'
   and c.relnamespace = 'public'::regnamespace
   and not t.tgisinternal
 order by t.tgname;

-- ---------------------------------------------------------------------
-- (٣) **نطاق البحث المفتوح** — اللي v2 كان أعمى عنه
--     كل تريجر على `svc_orders` بأي schema · وكل تريجر في `public`
--     بيشاور على دالة بره `public`. الصفوف دي هي «مسار محتمل».
-- ---------------------------------------------------------------------
select c.relname as tbl,
       t.tgname,
       t.tgfoid::regprocedure as trigger_fn,
       pn.nspname as fn_schema,
       (pg_get_triggerdef(t.oid) ~* 'supabase_functions|http_request') as def_says_http,
       case
         when pg_get_triggerdef(t.oid) ~* 'supabase_functions|http_request' then '⛔ مسار خارجي مؤكد (التعريف نفسه)'
         when pn.nspname <> 'public' then '⛔ دالة بره public — مسار محتمل، راجعه بالاسم'
         when c.relname = 'svc_orders' then 'تريجر على svc_orders — دالته في public'
         else 'تريجر في public — دالته في public'
       end as flag,
       pg_get_triggerdef(t.oid) as triggerdef
  from pg_trigger t
  join pg_class c on c.oid = t.tgrelid
  join pg_proc p on p.oid = t.tgfoid
  join pg_namespace pn on pn.oid = p.pronamespace
 where not t.tgisinternal
   and c.relnamespace = 'public'::regnamespace
   and (c.relname = 'svc_orders' or pn.nspname <> 'public')
 order by 1, 2;

-- ---------------------------------------------------------------------
-- (٤) الحكم — آخر جملة، عشان محرر Supabase
-- ---------------------------------------------------------------------
with recursive
pat as (
  select '(^|[^a-z0-9_])(net\.|pg_net|dblink|supabase_functions|http_(get|post|put|patch|delete|head|send))'::text as p
),
fn as (
  select p.oid,
         (p.proname::text collate "C") as proname,
         regexp_replace(p.prosrc, '--[^\n]*', '', 'g') as body
    from pg_proc p
   where p.pronamespace = 'public'::regnamespace
),
http_fn as (
  select f.proname from fn f, pat where f.body ~* pat.p
),
edges as (
  select (('tbl:' || c.relname)::text collate "C") as src,
         (('fn:'  || pr.proname)::text collate "C") as dst,
         (('تريجر ' || t.tgname)::text collate "C") as via
    from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_proc pr on pr.oid = t.tgfoid
   where c.relnamespace = 'public'::regnamespace
     and not t.tgisinternal
  union
  select (('fn:' || f1.proname)::text collate "C"),
         (('fn:' || f2.proname)::text collate "C"),
         (('نداء ' || f2.proname)::text collate "C")
    from fn f1
    join fn f2 on f1.oid <> f2.oid
   where f1.body ~ (('\m' || f2.proname || '\M')::text collate "C")
  union
  select (('fn:' || f.proname)::text collate "C"),
         (('tbl:' || c.relname)::text collate "C"),
         (('كتابة على ' || c.relname)::text collate "C")
    from fn f
    join pg_class c on c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
   where f.body ~* (('\m(insert\s+into|update|delete\s+from|truncate)\s+(public\.)?' || c.relname || '\M')::text collate "C")
),
reach as (
  select 'tbl:svc_orders'::text collate "C" as node,
         0 as depth,
         array['tbl:svc_orders']::text[] collate "C" as path,
         ''::text collate "C" as via
  union all
  select e.dst collate "C",
         r.depth + 1,
         (r.path || e.dst) collate "C",
         e.via collate "C"
    from reach r
    join edges e on e.src = r.node
   where r.depth < 8
     and not (e.dst = any(r.path))
),
dyn as (
  select distinct r.node
    from reach r
    join fn f on ('fn:' || f.proname)::text collate "C" = r.node
   where f.body ~* '\mexecute\M'
),
scope as (
  select
    (select count(*) from pg_extension
      where extname in ('pg_net','http','dblink','supabase_functions'))            as ext_n,
    (select count(*) from pg_trigger t join pg_class c on c.oid = t.tgrelid
       join pg_proc p on p.oid = t.tgfoid join pg_namespace pn on pn.oid = p.pronamespace
      where not t.tgisinternal and c.relname = 'svc_orders'
        and c.relnamespace = 'public'::regnamespace
        and pg_get_triggerdef(t.oid) ~* 'supabase_functions|http_request')          as confirmed_n,
    (select count(*) from pg_trigger t join pg_class c on c.oid = t.tgrelid
       join pg_proc p on p.oid = t.tgfoid join pg_namespace pn on pn.oid = p.pronamespace
      where not t.tgisinternal and c.relname = 'svc_orders'
        and c.relnamespace = 'public'::regnamespace and pn.nspname <> 'public')     as nonpub_orders_n,
    (select count(*) from pg_trigger t join pg_class c on c.oid = t.tgrelid
       join pg_proc p on p.oid = t.tgfoid join pg_namespace pn on pn.oid = p.pronamespace
      where not t.tgisinternal and c.relnamespace = 'public'::regnamespace
        and pn.nspname <> 'public')                                                 as nonpub_all_n,
    (select count(*) from reach r
      where r.node in (select ('fn:' || proname)::text collate "C" from http_fn))    as reach_http_n,
    (select count(*) from dyn)                                                       as dyn_n
)
select ord, item, detail
  from (
    select 0 as ord, 'الحكم' as item,
           case
             when s.ext_n = 0
               then 'مفيش امتداد نداء خارجي مركّب — السؤال مش قابل للإجابة على القاعدة دي. شوف القسم (٠).'
             when s.confirmed_n > 0
               then 'مسار خارجي مؤكد — تريجر على svc_orders تعريفه فيه supabase_functions/http_request. شوف القسم (٣).'
             when s.nonpub_orders_n > 0
               then 'مش قادر أحدد — فيه تريجر على svc_orders بينادي دالة بره public (' || s.nonpub_orders_n || '). جسمها مش في نطاق البحث. راجعها بالاسم في القسم (٣).'
             when s.reach_http_n > 0
               then 'فيه مسار — شوف صفوف المسارات اللي بعد كده'
             when s.dyn_n > 0
               then 'مش قادر أحدد — فيه SQL ديناميكي على الطريق (' || s.dyn_n || ' دالة). الحد (أ). ده مش «لأ».'
             when s.nonpub_all_n > 0
               then 'مش قادر أحدد — ' || s.nonpub_all_n || ' تريجر في public بينادي دالة بره public. مش قادر أثبت إن مفيش مسار. القسم (٣).'
             else 'مفيش مسار من svc_orders لنداء خارجي، في حدود المذكورة فوق'
           end as detail
      from scope s
    union all
    select 1, 'مسار → ' || h.proname,
           (select string_agg(p, ' → ' order by o) from unnest(r.path) with ordinality as u(p, o))
      from reach r
      join http_fn h on ('fn:' || h.proname)::text collate "C" = r.node
    union all
    select 2, 'SQL ديناميكي على الطريق: ' || f.proname,
           'جسمها فيه execute — الحد (أ). راجعها بإيدك.'
      from dyn d
      join fn f on ('fn:' || f.proname)::text collate "C" = d.node
    union all
    select 3, 'تريجر خارج نطاق public',
           s.nonpub_all_n || ' تريجر في public دالته بره public — القسم (٣)'
      from scope s where s.nonpub_all_n > 0
  ) x
 order by ord, item;
