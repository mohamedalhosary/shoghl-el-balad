-- قراءة فقط — نتيجة واحدة (محرر Supabase بيعرض آخر استعلام بس)
-- أ: تريجرات التدقيق الموجودة · ب: جسم دالة التدقيق · ج: أعمدة التلات جداول الناقصة
-- د: دوال الطلبات في public (اسم الـRPC الصح للوحة) · هـ: تريجرات التلات جداول
with a as (
  select 'أ: تريجر تدقيق موجود' as section,
         c.relname || ' · ' || t.tgname as item,
         pg_get_triggerdef(t.oid) as detail
    from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and not t.tgisinternal and t.tgname ilike '%audit%'
), b as (
  select 'ب: جسم دالة التدقيق', p.oid::regprocedure::text, pg_get_functiondef(p.oid)
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname ilike '%audit%'
), c as (
  select 'ج: أعمدة ' || table_name, column_name,
         data_type || ' · null=' || is_nullable || ' · default=' || coalesce(column_default,'—')
    from information_schema.columns
   where table_schema = 'public'
     and table_name in ('svc_wallets','svc_wallet_txns','svc_commission_settlements')
), d as (
  select 'د: دوال الطلبات', p.oid::regprocedure::text,
         'definer=' || p.prosecdef || ' · ret=' || pg_get_function_result(p.oid)
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname ilike '%order%'
), e as (
  select 'هـ: تريجرات التلات جداول', c.relname || ' · ' || t.tgname, pg_get_triggerdef(t.oid)
    from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and not t.tgisinternal
     and c.relname in ('svc_wallets','svc_wallet_txns','svc_commission_settlements')
)
select section, item, detail
  from (select * from a union all select * from b union all select * from c
        union all select * from d union all select * from e) x
 order by section, item;
