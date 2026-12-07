-- قراءة آمنة: بتقول طول السر وبصمته، مش قيمته.
with t as (
  select c.relname as tbl, tg.tgname, pg_get_triggerdef(tg.oid) as def
    from pg_trigger tg
    join pg_class c on c.oid = tg.tgrelid
    join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and not tg.tgisinternal
     and c.relname = 'svc_push_outbox'
), h as (
  select tbl, tgname, def,
         (select array_agg(m[1]) from regexp_matches(def, '[0-9a-fA-F]{32,}', 'g') as m) as hexes
    from t
)
select 'أ' as section,
  (select string_agg(tbl || '.' || tgname || ' · x-push-secret=' ||
          (case when def ilike '%x-push-secret%' then 'أيوه' else 'لأ' end) ||
          ' · hex_count=' || coalesce(array_length(hexes,1),0), ' ⟂ ') from h) as detail
union all
select 'ب',
  (select string_agg('hex#' || ord || ' len=' || length(x) || ' sha256=' || encode(sha256(convert_to(x,'UTF8')),'hex'), ' ⟂ ')
     from (select unnest(hexes) as x, generate_subscripts(hexes,1) as ord from h) z);
