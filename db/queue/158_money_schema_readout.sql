-- =====================================================================
-- 158_money_schema_readout.sql   (قراءة فقط — مفيش أي كتابة)
--
-- الغرض: نقرا شكل مسار الفلوس على الحي مرة واحدة، عشان كل فحص وكل اختبار
-- سباق بعد كده يبقى بأسماء حقيقية مش تخمين.
--
-- بيطلّع: (أ) توقيعات كل الدوال المالية · (ب) أعمدة جداول الفلوس بالأنواع
--         والافتراضيات · (ج) القيود (constraints) على الحالات المالية.
--
-- مفيش أي تغيير على القاعدة. التقرير آخر جملة.
-- =====================================================================

create temp table if not exists _r (ord int, kind text, obj text, detail text) on commit drop;

-- ---------------------------------------------------------------- (أ) الدوال المالية
insert into _r (ord, kind, obj, detail)
select 1, 'FUNC', p.proname,
       format('%s(%s) → %s%s',
              p.proname,
              pg_get_function_identity_arguments(p.oid),
              pg_get_function_result(p.oid),
              case when p.prosecdef then '  [SECURITY DEFINER]' else '' end)
  from pg_proc p
  join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public'
   and (p.proname ilike '%commission%'
        or p.proname ilike '%collection%'
        or p.proname ilike '%settle%'
        or p.proname ilike '%receipt%'
        or p.proname ilike '%payment%'
        or p.proname ilike '%transaction%'
        or p.proname ilike '%revenue%'
        or p.proname ilike '%payout%')
 order by p.proname;

-- ---------------------------------------------------------------- (ب) أعمدة جداول الفلوس
insert into _r (ord, kind, obj, detail)
select 2, 'COLUMN', c.table_name,
       format('%s · %s%s%s',
              c.column_name,
              c.data_type,
              case when c.is_nullable = 'NO' then ' · NOT NULL' else '' end,
              case when c.column_default is not null then ' · default ' || left(c.column_default, 60) else '' end)
  from information_schema.columns c
 where c.table_schema = 'public'
   and c.table_name in (
     'svc_commissions','svc_commission_rules','svc_commission_settlements',
     'svc_commission_settlement_items','svc_collections','svc_receipts',
     'svc_transactions','svc_jobs','svc_providers')
 order by c.table_name, c.ordinal_position;

-- ---------------------------------------------------------------- (ج) القيود على الحالات
insert into _r (ord, kind, obj, detail)
select 3, 'CONSTRAINT', con.conrelid::regclass::text,
       format('%s · %s', con.conname, pg_get_constraintdef(con.oid))
  from pg_constraint con
  join pg_class rel on rel.oid = con.conrelid
  join pg_namespace n on n.oid = rel.relnamespace
 where n.nspname = 'public'
   and rel.relname in ('svc_commissions','svc_collections','svc_commission_settlements',
                       'svc_receipts','svc_transactions')
   and con.contype in ('c','u','f')
 order by con.conrelid::regclass::text, con.conname;

-- ---------------------------------------------------------------- (د) هل عمود المبلغ موجود في البنود؟
insert into _r (ord, kind, obj, detail)
select 4, 'CHECK', 'svc_commission_settlement_items',
       case when exists (select 1 from information_schema.columns
                          where table_schema='public'
                            and table_name='svc_commission_settlement_items'
                            and column_name='amount')
            then 'البنود فيها عمود amount → I10 في 157 هيقدر يقارن'
            else 'البنود مفيهاش عمود amount → I10 هيبقى SKIP (ومحتاجين نعرف المبلغ بيتحفظ فين)'
       end;

-- ---------------------------------------------------------------- التقرير
select kind, obj, detail
  from _r
 order by ord, obj, detail;
