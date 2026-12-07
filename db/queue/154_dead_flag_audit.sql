-- =====================================================================
-- 154_dead_flag_audit.sql
-- فحص الفلاج الميت — قراءة فقط، مفيش أي تعديل.
--
-- السؤال: كل عمود boolean في public — مين بيقراه فعلًا من جوه القاعدة؟
--   • سياسة RLS (شرط القراءة أو الشرط)
--   • view
--   • دالة أو trigger (نص الدالة)
--   • index جزئي (شرط الـindex)
-- اللي ملقاش أي قارئ = «مالوش قارئ في القاعدة».
--
-- ⚠ ده مش معناه إن العمود ميت فعلًا: التطبيق ممكن يقراه من الـAPI مباشرة
--   من غير أي كائن في القاعدة. الفحص بيقول «مفيش قارئ في القاعدة»،
--   وساعتها السؤال لمحمد/التطبيق: هل حد بيستخدمه؟
--
-- ومع كل عمود: عدد الصفوف اللي عليه true و false — عشان نعرف الفلاج
-- اللي متسجل على صفوف فعلًا مايتشالش بالغلط.
-- =====================================================================

create temp table if not exists _flags (
  tbl text, col text,
  pol int, vw int, fn int, idx int,
  n_true bigint, n_false bigint, n_null bigint,
  note text
) on commit drop;

do $$
declare
  c      record;
  v_pol  int;
  v_vw   int;
  v_fn   int;
  v_idx  int;
  v_t    bigint;
  v_f    bigint;
  v_n    bigint;
begin
  for c in
    select ic.table_name as t, ic.column_name as col
      from information_schema.columns ic
      join information_schema.tables it
        on it.table_schema = ic.table_schema and it.table_name = ic.table_name
     where ic.table_schema = 'public'
       and it.table_type = 'BASE TABLE'
       and ic.data_type = 'boolean'
     order by ic.table_name, ic.column_name
  loop
    v_pol := 0; v_vw := 0; v_fn := 0; v_idx := 0;
    v_t := null; v_f := null; v_n := null;

    -- سياسات RLS
    begin
      select count(*) into v_pol
        from pg_policies p
       where p.schemaname = 'public'
         and (coalesce(p.qual,'') ~ ('\m' || c.col || '\M')
              or coalesce(p.with_check,'') ~ ('\m' || c.col || '\M'));
    exception when others then v_pol := -1; end;

    -- views
    begin
      select count(*) into v_vw
        from pg_class cl
        join pg_namespace n on n.oid = cl.relnamespace
       where n.nspname = 'public' and cl.relkind = 'v'
         and pg_get_viewdef(cl.oid, true) ~ ('\m' || c.col || '\M');
    exception when others then v_vw := -1; end;

    -- دوال (بما فيها دوال الترايجـر)
    begin
      select count(*) into v_fn
        from pg_proc pr
        join pg_namespace n on n.oid = pr.pronamespace
       where n.nspname = 'public'
         and pr.prosrc ~ ('\m' || c.col || '\M');
    exception when others then v_fn := -1; end;

    -- indexes جزئية
    begin
      select count(*) into v_idx
        from pg_indexes ix
       where ix.schemaname = 'public'
         and ix.indexdef ~ ('\m' || c.col || '\M');
    exception when others then v_idx := -1; end;

    -- توزيع القيم
    begin
      execute format('select count(*) filter (where %I), count(*) filter (where not %I), count(*) filter (where %I is null) from public.%I',
                     c.col, c.col, c.col, c.t)
        into v_t, v_f, v_n;
    exception when others then null; end;

    insert into _flags values (c.t, c.col, v_pol, v_vw, v_fn, v_idx, v_t, v_f, v_n, null);
  end loop;

  -- الحكم
  update _flags
     set note = case
       when coalesce(pol,0) <= 0 and coalesce(vw,0) <= 0 and coalesce(fn,0) <= 0 and coalesce(idx,0) <= 0
         then 'مالوش قارئ في القاعدة'
       else null end;
end $$;

-- =====================================================================
-- التقرير — آخر جملة في الملف
-- =====================================================================

-- (١) القايمة المختصرة: الفلاج اللي مالوش قارئ
select 'dead' as item,
       tbl || '.' || col as k,
       format('true=%s · false=%s · null=%s', coalesce(n_true,0), coalesce(n_false,0), coalesce(n_null,0)) as v
  from _flags
 where note is not null
union all

-- (٢) ملخص: كام فلاج وكام ميت
select 'summary', 'إجمالي أعمدة boolean',
       (select count(*)::text from _flags)
union all
select 'summary', 'مالهاش قارئ في القاعدة',
       (select count(*)::text from _flags where note is not null)
union all

-- (٣) الأعمدة الحساسة اللي بنتحقق منها بالاسم (حتى لو ليها قارئ، نعرف مين)
select 'sensitive', tbl || '.' || col,
       format('RLS=%s · views=%s · دوال=%s · index=%s · true=%s',
              coalesce(pol,0), coalesce(vw,0), coalesce(fn,0), coalesce(idx,0), coalesce(n_true,0))
  from _flags
 where col in ('is_blocked','is_test','is_open','is_active','hide_test_data','is_hidden','is_featured','is_available')
order by 1, 2;
