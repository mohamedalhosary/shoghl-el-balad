-- =====================================================================
-- 164_readonly_inventory.sql   —  قراءة فقط. صفر كتابة. صفر DDL.
--
-- (٠) هل قاعدة 7% التاريخية اتضافت فعلًا (162 (٠) كان بيضيفها) — ولو أيوه، الـid بتاعها
-- (١) كل enum في public وقيمه
-- (٢) كل عمود حالة/مرحلة + القيد بتاعه
-- (٣) كل دالة بتكتب status: إيه الحالات اللي بتنقل ليها
-- (٤) تغطية الكلمات المفتاحية: منتهي · انسحاب مزوّد · إلغاء بعد البدء · بدء
-- (٥) كل سطر فيه 'void' في أي دالة — بفحص توازن الأقواس والتنصيص
--     (عشان نعرف أي دالة اتلمست في 162 وشكلها سليم ولا لأ)
--
-- التقرير آخر جملة.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------- (٠) قاعدة 7%
insert into _r (ord, sec, item, detail)
select 5, '(٠) قاعدة 7%', coalesce(r.id::text, 'مش موجودة'),
       format('rate=%s · من %s · لـ %s · نشطة=%s',
              r.rate, r.effective_from, coalesce(r.effective_to::text,'مفتوح'), r.is_active)
  from public.svc_commission_rules r
 where r.effective_from < (select min(c.created_at) from public.svc_commissions c)
    or r.rate in (0.07, 7);

insert into _r (ord, sec, item, detail)
select 6, '(٠) قاعدة 7%', 'عدد قواعد العمولة', count(*)::text from public.svc_commission_rules;

-- ---------------------------------------------------------------- (١) enums
insert into _r (ord, sec, item, detail)
select 10, '(١) enums', t.typname,
       string_agg(e.enumlabel, ' · ' order by e.enumsortorder)
  from pg_type t
  join pg_enum e on e.enumtypid = t.oid
  join pg_namespace n on n.oid = t.typnamespace
 where n.nspname = 'public'
 group by t.typname
 order by t.typname;

-- ---------------------------------------------------------------- (٢) أعمدة الحالة + القيود
insert into _r (ord, sec, item, detail)
select 20, '(٢) أعمدة الحالة', c.table_name || '.' || c.column_name,
       format('%s%s · %s',
              c.data_type,
              case when c.column_default is not null then ' · default ' || left(c.column_default,40) else '' end,
              coalesce((select pg_get_constraintdef(con.oid)
                          from pg_constraint con
                         where con.conrelid = (quote_ident(c.table_schema)||'.'||quote_ident(c.table_name))::regclass
                           and con.contype = 'c'
                           and pg_get_constraintdef(con.oid) ilike '%' || c.column_name || '%'
                         limit 1), 'مفيش check'))
  from information_schema.columns c
 where c.table_schema = 'public'
   and c.column_name in ('status','state','phase','lifecycle_state')
 order by c.table_name, c.column_name;

-- ---------------------------------------------------------------- (٣) دوال بتكتب status
insert into _r (ord, sec, item, detail)
select 30, '(٣) دوال بتنقل الحالة', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       coalesce((select string_agg(distinct m[1], ' → ' order by m[1])
                   from regexp_matches(p.prosrc, 'set\s+status\s*=\s*''([a-z_]+)''', 'gi') m),
                'مفيش set status مباشر')
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public'
   and p.prosrc ~* 'update\s+(public\.)?(svc_orders|svc_jobs|svc_job_|svc_offers?)'
   and p.prosrc ~* 'status'
 order by 1, 3;

-- ---------------------------------------------------------------- (٤) تغطية السيناريوهات
insert into _r (ord, sec, item, detail)
select 40, '(٤) تغطية', p.proname,
       format('منتهي=%s · انسحاب=%s · إلغاء=%s · بدء=%s',
              case when p.prosrc ~* 'expire' then '✓' else '—' end,
              case when p.prosrc ~* 'withdraw|provider_left|abandon' then '✓' else '—' end,
              case when p.prosrc ~* 'cancel' then '✓' else '—' end,
              case when p.prosrc ~* 'started|in_progress|start_job|begin_work' then '✓' else '—' end)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public'
   and (p.prosrc ilike '%svc_orders%' or p.prosrc ilike '%svc_jobs%'
        or p.prosrc ilike '%svc_offers%' or p.prosrc ilike '%svc_job_offers%')
 order by 1, 2;

-- ---------------------------------------------------------------- (٥) سطور void
do $$
declare
  f  record;
  l  text;
  ln int;
  q  int;
  op int;
  cp int;
begin
  for f in
    select p.proname, p.prosrc
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.prosrc ~* '''void'''
     order by p.proname
  loop
    ln := 0;
    foreach l in array string_to_array(f.prosrc, E'\n') loop
      ln := ln + 1;
      if l ~* '''void''' then
        q  := length(l) - length(replace(l, '''', ''));
        op := length(l) - length(replace(l, '(', ''));
        cp := length(l) - length(replace(l, ')', ''));
        insert into _r values (50, '(٥) سطور void', f.proname || ' · سطر ' || ln,
          case when (q % 2) = 1 or op <> cp then '⚠ مشتبه · ' else 'سليم · ' end
          || 'أقواس ' || op || '/' || cp || ' · تنصيص ' || q || ' · ' || left(btrim(l), 320));
      end if;
    end loop;
  end loop;
end $$;

-- ---------------------------------------------------------------- التقرير
select sec, item, detail from _r order by ord, item;
