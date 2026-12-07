-- =====================================================================
-- 229_external_calls_in_order_triggers.sql  (النسخة ٢)
-- هل أي تريجر على `svc_orders` ممكن يوصل لنداء خارجي (webhook)؟
-- =====================================================================
-- **النسخة ١ (`816591db`) ملغية.** فيها ٥ ثقوب، كلهم بيخلوا نتيجة
-- «مفيش نداء» غير موثوقة:
--   ١) كانت بتدور في جسم دالة التريجر بس — دالة بتنادي دالة تانية
--      ودي اللي بتنادي `net.http_post` كانت بتفوت.
--   ٢) القسم (ب) كان مثبّت على ٣ أسماء تريجر — أي تريجر رابع بيعمل
--      UPDATE مكانش بيظهر.
--   ٣) الـregex كان بيفوّت `http_put` · `http_patch` · `http_head` ·
--      `net.http_put`.
--   ٤) الـjoin على `proname` بس من غير تقييد بالـschema.
--   ٥) مكنتش بتفرّق بين «مفيش حاجة بتستدعيها» و«الامتداد مش مركّب».
--
-- **الأداة دي مش بتقول «لأ» غير لما تدّي المسار كامل أو تنصّ على الحد.**
--
-- ---------------------------------------------------------------------
-- الحدود — مقروءة قبل النتيجة، مش بعدها
-- ---------------------------------------------------------------------
--   ⛔ (أ) **SQL ديناميكي:** أي دالة بتبني النداء في نص
--        (`execute format('select net.http_post(...)')`) **مش هتتلقى** —
--        الجسم مش فيه اسم الامتداد، فيه `format` و`execute`.
--        لو فيه أي `execute` في مسار، النتيجة بتحتاج مراجعة يدوية.
--   ⛔ (ب) الدوال المكتوبة بـC أو بلغة تانية جسمها مش نص.
--   ⛔ (ج) العمق محدود بـ٨ خطوات. أطول من كده مش متغطي.
--   ⛔ (د) أسماء بتتطابق بالكلمة الكاملة. اسم دالة/جدول متبني من
--        concatenation مش هيتطابق.
--
-- **النمط اللي بيتدوّر عليه — في مكان واحد، فوق:**
--   `(^|[^a-z0-9_])(net\.|pg_net|dblink|supabase_functions|http_(get|post|put|patch|delete|head|send))`
--   ده بيدوّر على **اسم الامتداد** مش على اسم الدالة بس — لأن الامتداد
--   المركّب مش بيتسمى زي الدالة اللي بتنادي عليه.
--
-- الملف كله قراءة. مفيش كتابة على أي جدول.
-- =====================================================================

-- ---------------------------------------------------------------------
-- (٠) الامتدادات — قبل أي حكم
-- ---------------------------------------------------------------------
select e.name as extension,
       case when x.extname is null then 'مش مركّب' else 'مركّب (v' || x.extversion || ')' end as status,
       case when x.extname is null
            then 'لو ده مش مركّب، أي «مفيش نداء» تحت معناها «مفيش امتداد» — مش «مفيش مسار».'
            else 'الامتداد موجود — المسار ممكن.' end as note
  from (values ('pg_net'), ('http'), ('dblink'), ('supabase_functions')) e(name)
  left join pg_extension x on x.extname = e.name
 order by e.name;

-- ---------------------------------------------------------------------
-- (١) كل دوال `public` اللي جسمها فيه نمط نداء خارجي
--     مقصورة على `public` — مش على `proname` لوحده
-- ---------------------------------------------------------------------
select p.proname,
       pg_get_function_identity_arguments(p.oid) as args,
       p.prosecdef as security_definer,
       p.proacl is null as acl_default,
       left(regexp_replace(p.prosrc, '\s+', ' ', 'g'), 120) as body_head
  from pg_proc p
 where p.pronamespace = 'public'::regnamespace
   and regexp_replace(p.prosrc, '--[^\n]*', '', 'g')
       ~* '(^|[^a-z0-9_])(net\.|pg_net|dblink|supabase_functions|http_(get|post|put|patch|delete|head|send))'
 order by p.proname;

-- ---------------------------------------------------------------------
-- (٢) تريجرات `svc_orders` اللي بتفجّر على UPDATE
--     بالشرط، مش بقايمة أسماء: كل تريجر `pg_get_triggerdef` بتاعه فيه UPDATE
--     + الأعمدة اللي بيفجّر عليها (فاضي = كل الأعمدة)
-- ---------------------------------------------------------------------
select t.tgname,
       case when (t.tgtype & 16) <> 0 then 'نعم' else 'لأ' end as fires_on_update,
       case when (t.tgtype & 2)  <> 0 then 'نعم' else 'لأ' end as fires_on_before,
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
-- (٣) الحكم — المسار الكامل من `svc_orders` لأي دالة نداء خارجي
--     الجراف: جدول → دوال تريجراته · دالة → دوال بتناديها · دالة → جداول بتكتبها
--     وبعدين سلسلة من `tbl:svc_orders` لحد ٨ خطوات
-- ---------------------------------------------------------------------
with recursive
pat as (
  select '(^|[^a-z0-9_])(net\.|pg_net|dblink|supabase_functions|http_(get|post|put|patch|delete|head|send))'::text as p
),
fn as (
  select p.oid, p.proname,
         regexp_replace(p.prosrc, '--[^\n]*', '', 'g') as body
    from pg_proc p
   where p.pronamespace = 'public'::regnamespace
),
http_fn as (
  select f.proname from fn f, pat where f.body ~* pat.p
),
edges as (
  -- جدول ← دالة تريجر
  select 'tbl:' || c.relname as src, 'fn:' || pr.proname as dst,
         'تريجر ' || t.tgname as via
    from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_proc pr on pr.oid = t.tgfoid
   where c.relnamespace = 'public'::regnamespace
     and not t.tgisinternal
  union
  -- دالة ← دالة بتناديها
  select 'fn:' || f1.proname, 'fn:' || f2.proname, 'نداء ' || f2.proname
    from fn f1
    join fn f2 on f1.oid <> f2.oid
   where f1.body ~ ('\m' || f2.proname || '\M')
  union
  -- دالة ← جدول بتكتب فيه
  select 'fn:' || f.proname, 'tbl:' || c.relname, 'كتابة على ' || c.relname
    from fn f
    join pg_class c on c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
   where f.body ~* ('\m(insert\s+into|update|delete\s+from|truncate)\s+(public\.)?' || c.relname || '\M')
),
reach as (
  select 'tbl:svc_orders'::text as node, 0 as depth,
         array['tbl:svc_orders']::text[] as path, ''::text as via
  union all
  select e.dst, r.depth + 1, r.path || e.dst, e.via
    from reach r
    join edges e on e.src = r.node
   where r.depth < 8
     and not (e.dst = any(r.path))
),
dyn as (
  -- دوال فيها SQL ديناميكي وواصلة من الجذر — الحد (أ)
  select distinct r.node
    from reach r
    join fn f on ('fn:' || f.proname) = r.node
   where f.body ~* '\mexecute\M'
)
select ord, item, detail
  from (
    select 0 as ord,
           'الحكم' as item,
           case
             when not exists (select 1 from pg_extension where extname in ('pg_net','http','dblink'))
               then 'مفيش امتداد نداء خارجي مركّب — السؤال نفسه مش قابل للإجابة على القاعدة دي. راجع القسم (٠).'
             when exists (select 1 from reach r where r.node in (select 'fn:' || proname from http_fn))
               then 'فيه مسار — شوف الصفوف اللي بعد كده'
             when exists (select 1 from dyn)
               then 'مفيش مسار ثابت، **بس** فيه SQL ديناميكي على الطريق — الحد (أ). النتيجة دي مش «لأ».'
             else 'مفيش مسار من `svc_orders` لأي نداء خارجي، في حدود المذكورة فوق'
           end as detail
    union all
    select 1,
           'مسار → ' || h.proname,
           (select string_agg(p, ' → ' order by o) from unnest(r.path) with ordinality as u(p, o))
      from reach r
      join http_fn h on ('fn:' || h.proname) = r.node
    union all
    select 2,
           'SQL ديناميكي على الطريق: ' || f.proname,
           'جسمها فيه `execute` — الحد (أ). راجعها بإيدك.'
      from dyn d
      join fn f on ('fn:' || f.proname) = d.node
    union all
    select 3,
           'دوال نداء خارجي في public (مش بالضرورة واصلة)',
           string_agg(proname, ', ' order by proname)
      from http_fn
  ) x
 order by ord, item;
