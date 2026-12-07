-- قراءة فقط — نتيجة واحدة
-- السؤال: فيه تريجر على svc_orders بيطلع برّه القاعدة (pg_net / http)؟
--
-- (أ) كل تريجر على svc_orders: تعريفه · دالته · **هل جسمها فيه نداء خارجي**
-- (ب) جسم كل دالة بتشتغل على UPDATE لعمود عادي (زي address_text) — **دي اللي
--     `215t` اختبار ٥ بيفجّرها**
-- (ج) الامتدادات اللي بتسمح بالنداء الخارجي: موجودة ولا لأ
with trg as (
  select t.tgname,
         pg_get_triggerdef(t.oid) as def,
         (regexp_match(pg_get_triggerdef(t.oid), 'EXECUTE FUNCTION ([a-z0-9_]+)'))[1] as fn
    from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'svc_orders' and not t.tgisinternal
), j as (
  select trg.tgname, trg.def, trg.fn,
         coalesce(pr.prosrc, '') as src,
         (pr.oid is not null) as fn_found
    from trg
    left join pg_proc pr on pr.proname = trg.fn
    left join pg_namespace pn on pn.oid = pr.pronamespace and pn.nspname = 'public'
)
select 'أ) تريجر على svc_orders' as section,
       tgname as item,
       def
       || ' · الدالة=' || coalesce(fn, '?')
       || ' · الدالة موجودة=' || case when fn_found then 'أيوه' else 'لأ' end
       || ' · نداء خارجي='
       || case
            when not fn_found then '؟ (الدالة مش في public)'
            when src ~* '(net\.http_post|pg_net|http_post|http_get|http_delete|dblink|extensions\.http|aws_lambda|invoke)' then '⚠️ أيوه'
            else 'لأ'
          end
  from j
union all
select 'ب) جسم دالة بتشتغل على UPDATE عادي', tgname, src
  from j
 where tgname in ('svc_order_events_upd','svc_orders_norm','svc_orders_touch')
union all
select 'ج) امتداد', extname, extversion
  from pg_extension
union all
select 'د) عدّاد', 'تريجرات على svc_orders', count(*)::text from trg
order by section, item;
