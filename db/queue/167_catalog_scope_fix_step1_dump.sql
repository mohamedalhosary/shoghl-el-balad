-- =====================================================================
-- 167 — الخطوة الأولى (قراءة فقط): تجميع كل اللي محتاجه عشان أكتب التعريف
-- الكامل للدوال، زي ما طلبت: مفيش تعديل نصي، التعريف الكامل من
-- pg_get_functiondef.
--
-- السبب إن الخطوة دي موجودة: عشان أعدّل دالة لازم أكتب تعريفها **كامل**.
-- ومش عندي وصول للقاعدة، فمش شايف جسم الدالة الحالي. لو كتبت التعريف من
-- غير ما أشوفه، ده بالظبط اللي كسر دالة في 162.
--
-- صفر كتابة. صفر DDL. التقرير آخر جملة.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (١) التعريف الكامل للدوال الخمسة — انسخ العمود detail كله
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 10, '(١) التعريف الكامل', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public'
   and p.proname in ('svc_catalog_full','svc_catalog_summary','svc_popular_categories',
                     'svc_scope_area','svc_service_stats')
 order by p.proname;

-- ---------------------------------------------------------------------
-- (٢) شكل جدولي القرية والمنطقة — عشان أعرف عمود الربط
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 20, '(٢) أعمدة', c.table_name || '.' || c.column_name,
       format('%s%s%s', c.data_type,
              case when c.is_nullable='NO' then ' NOT NULL' else '' end,
              coalesce(' default ' || left(c.column_default,30), ''))
  from information_schema.columns c
 where c.table_schema='public' and c.table_name in ('svc_villages','svc_areas')
 order by c.table_name, c.ordinal_position;

insert into _r (ord, sec, item, detail)
select 21, '(٢) أعمدة', 'FK على ' || con.conrelid::regclass::text,
       con.conname || ' · ' || pg_get_constraintdef(con.oid)
  from pg_constraint con
  join pg_class rel on rel.oid = con.conrelid
  join pg_namespace n on n.oid = rel.relnamespace
 where n.nspname='public' and rel.relname in ('svc_villages','svc_areas') and con.contype='f';

-- ---------------------------------------------------------------------
-- (٣) معرّفات فاقوس (قرية ومنطقة) عشان اختبار قبل/بعد
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 30, '(٣) فاقوس — قرية', coalesce(v.name,'(مفيش)'), v.id::text
  from public.svc_villages v where v.name ilike '%فاقوس%' limit 3;

insert into _r (ord, sec, item, detail)
select 31, '(٣) فاقوس — منطقة', coalesce(a.name,'(مفيش)'), a.id::text
  from public.svc_areas a where a.name ilike '%فاقوس%' limit 3;

-- ---------------------------------------------------------------------
-- (٤) السلوك الحالي — خط الأساس
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 40, '(٤) خط الأساس', 'svc_scope_area(null)',
       coalesce(public.svc_scope_area(null)::text, 'NULL');

insert into _r (ord, sec, item, detail)
select 41, '(٤) خط الأساس', 'svc_catalog_summary(null)',
       left(public.svc_catalog_summary(null::uuid)::text, 400);

insert into _r (ord, sec, item, detail)
select 42, '(٤) خط الأساس', 'svc_catalog_summary(قرية فاقوس)',
       left(public.svc_catalog_summary(v.id)::text, 400)
  from public.svc_villages v where v.name ilike '%فاقوس%' limit 1;

insert into _r (ord, sec, item, detail)
select 43, '(٤) خط الأساس', 'svc_catalog_summary(منطقة فاقوس)',
       left(public.svc_catalog_summary(a.id)::text, 400)
  from public.svc_areas a where a.name ilike '%فاقوس%' limit 1;

insert into _r (ord, sec, item, detail)
select 44, '(٤) خط الأساس', 'svc_catalog_full(قرية فاقوس)',
       left(public.svc_catalog_full(v.id)::text, 400)
  from public.svc_villages v where v.name ilike '%فاقوس%' limit 1;

insert into _r (ord, sec, item, detail)
select 45, '(٤) خط الأساس', 'svc_popular_categories(قرية فاقوس, 6)',
       left(public.svc_popular_categories(v.id, 6)::text, 400)
  from public.svc_villages v where v.name ilike '%فاقوس%' limit 1;

-- =====================================================================
select sec, item, detail from _r order by ord, item;
