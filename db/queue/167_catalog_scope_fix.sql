-- =====================================================================
-- 167_catalog_scope_fix.sql
--
-- المشكلة المقاسة:
--   svc_scope_area(null) = NULL · svc_catalog_summary(null) = []  ← الشاشة فاضية
--   svc_catalog_summary(منطقة فاقوس) = 40 خدمة / 5 متاحة / 7 مزوّدين / 11 طلب
--   svc_catalog_summary(قرية فاقوس) = []
--   svc_catalog_full(null) = 148 قسم (شغالة، NULL مش بيقتلها).
--
-- اللي بيحصل هنا:
--   (١) svc_catalog_summary — تعريف كامل: أي معرّف بيتفسّر لنطاق صحيح،
--       والفرع اللي بيرجّع '[]' لما النطاق فاضي اتشال، وشروط «الكل»
--       بقت (v_area is null or ...).
--   (٢) svc_catalog_full — مالمستها. طلبك (٣) كان مبني على افتراض إن NULL
--       بيقتل الكاتالوج؛ الدليل المقاس إن NULL رجّع 148 قسم، لأن
--       (NULL OR TRUE) = TRUE. اللي كان فاضي هو summary/popular بس.
--   (٣) svc_popular_categories — مالمستها: بتنادي summary.
--   (٤) svc_service_stats — مالمستها: بتفسّر القرية→منطقتها جوه نفسها.
--       التغيير الوحيد إننا بنبعتلها النطاق المفسّر بدل المعرّف الخام.
--
-- مفيش تعديل نصي على prosrc: التعريف مكتوب كامل من pg_get_functiondef
-- اللي رجّعه التطبيق. نفس التوقيع · نفس أسماء البارامترات · نفس شكل الـjsonb.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (٠) قبل
-- ---------------------------------------------------------------------
insert into _r values (5, '(٠) قبل', 'summary(null)',
  'طول=' || length(public.svc_catalog_summary(null::uuid)::text) || ' · ' ||
  left(public.svc_catalog_summary(null::uuid)::text, 120));

insert into _r values (6, '(٠) قبل', 'catalog_full(null) أقسام',
  jsonb_array_length(coalesce(public.svc_catalog_full(null::boolean)->'categories','[]'::jsonb))::text);

-- ---------------------------------------------------------------------
-- (١) svc_catalog_summary — تعريف كامل
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_catalog_summary(p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_area uuid;
  res jsonb;
begin
  -- أي معرّف: قرية → منطقتها · منطقة → زي ما هي · مجهول → النطاق الافتراضي
  -- ومفيش نطاق خالص → v_area = null = مفيش فلتر (يعرض الكل، مش [])
  v_area := public.svc_scope_area(p_village);
  if v_area is null then
    v_area := public.svc_scope_area(null);
  end if;

  with stats as (select * from public.svc_service_stats(v_area)),
    svc as (
      select s.id, coalesce(sc.parent_id, s.category_id) as category_id, s.is_active,
             coalesce(st.providers_total,0) total, coalesce(st.providers_area,0) area,
             sa.state as override_state,
             case
               when not s.is_active then 'disabled'
               when sa.state is not null then sa.state
               when coalesce(st.providers_area,0) > 0 then 'available'
               when s.needs_license and coalesce(st.providers_total,0) = 0 then 'needs_verified_provider'
               when coalesce(st.providers_total,0) > 0 then 'other_areas_only'
               else 'no_provider'
             end as state
        from public.svc_services s
        left join public.svc_categories sc on sc.id = s.category_id
        left join stats st on st.service_id = s.id
        left join public.svc_service_areas sa on sa.service_id = s.id and sa.village_id = p_village
    ),
    agg as (
      select category_id, count(*) svc_count,
             count(*) filter (where state = 'available') available_count,
             count(*) filter (where state in ('no_provider','needs_verified_provider','other_areas_only')) empty_count,
             coalesce(sum(area),0) prov_area
        from svc group by 1
    ),
    ord as (
      select coalesce(c.parent_id, c.id) main_id, count(*) cnt
        from public.svc_orders o join public.svc_categories c on c.id = o.category_id
       where o.created_at > now() - interval '90 days'
         and (v_area is null
              or o.area_id = v_area
              or o.village_id in (select x.id from public.svc_villages x where x.area_id = v_area))
       group by 1
    )
    select coalesce(jsonb_agg(jsonb_build_object(
        'id', c.id, 'slug', c.slug, 'name_ar', c.name_ar, 'icon', c.icon, 'color', c.color,
        'status', c.status, 'is_active', c.is_active, 'sort', c.sort,
        'services_count', coalesce(a.svc_count,0),
        'available_count', coalesce(a.available_count,0),
        'empty_count', coalesce(a.empty_count,0),
        'providers_count', coalesce(a.prov_area,0),
        'orders_count', coalesce(o.cnt,0)
      ) order by c.sort), '[]'::jsonb) into res
      from public.svc_categories c
      left join agg a on a.category_id = c.id
      left join ord o on o.main_id = c.id
     where c.parent_id is null and c.is_active;

  return res;
end $function$;

-- ---------------------------------------------------------------------
-- (٣) إثبات من الكتالوج: التوقيع زي ما هو · الفرع القديم اختفى
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 20, '(٣) الكتالوج', p.proname,
       format('(%s) → %s · طول الجسم=%s · فيه الفرع القديم؟ %s',
              pg_get_function_identity_arguments(p.oid),
              pg_get_function_result(p.oid),
              length(p.prosrc),
              case when p.prosrc ~* 'if\s+v_scope\s+is\s+null\s+then\s+return\s+''\[\]''' then '⚠ لسه موجود' else 'لأ — اتشال' end)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname in ('svc_catalog_summary','svc_catalog_full')
 order by 1, 3;

insert into _r (ord, sec, item, detail)
select 22, '(٣) الكتالوج', 'svc_catalog_full — مالمستها',
       format('NULL لسه بترجّع %s قسم · %s',
              jsonb_array_length(coalesce(public.svc_catalog_full(null::boolean)->'categories','[]'::jsonb)),
              case when public.svc_catalog_full(null::boolean)::text = public.svc_catalog_full(false)::text
                   then 'PASS — NULL = false (NULL OR TRUE = TRUE)' else 'FAIL' end);

insert into _r (ord, sec, item, detail)
select 23, '(٣) الكتالوج', 'svc_popular_categories — مالمستها',
       'بتنادي svc_catalog_summary، فاتصلحت معاها · طول(null)=' ||
       length(public.svc_popular_categories(null::uuid, 6)::text)::text;

insert into _r (ord, sec, item, detail)
select 24, '(٣) الكتالوج', 'svc_service_stats — مالمستها',
       'بتفسّر القرية→منطقتها جوه نفسها (svc_scope_area + v_is_village) · بنبعتلها النطاق المفسّر';

-- ---------------------------------------------------------------------
-- (٤) أداة قياس: ملخّص أرقام مخرجات summary لأي معرّف
-- ---------------------------------------------------------------------
create or replace function pg_temp.cat_stats(p uuid, out cats int, out svcs int, out avail int,
                                             out empt int, out provs int, out ords int, out bytes int)
language plpgsql as $fn$
declare v jsonb; c jsonb;
begin
  v := public.svc_catalog_summary(p);
  bytes := length(v::text);
  cats := 0; svcs := 0; avail := 0; empt := 0; provs := 0; ords := 0;
  for c in select jsonb_array_elements(v) loop
    cats  := cats + 1;
    svcs  := svcs  + coalesce((c->>'services_count')::int, 0);
    avail := avail + coalesce((c->>'available_count')::int, 0);
    empt  := empt  + coalesce((c->>'empty_count')::int, 0);
    provs := provs + coalesce((c->>'providers_count')::int, 0);
    ords  := ords  + coalesce((c->>'orders_count')::int, 0);
  end loop;
end $fn$;

do $$
declare
  v_area uuid;
  v_vil  uuid;
  s record;
  v_ovl  int;
  v_eq   boolean;
begin
  select a.id into v_area from public.svc_areas a where a.name_ar ilike '%فاقوس%' and a.is_active order by a.id limit 1;
  select v.id into v_vil  from public.svc_villages v where v.name_ar ilike '%فاقوس%' and v.is_active order by v.id limit 1;

  insert into _r values (30,'(٤) قبل/بعد','منطقة فاقوس', coalesce(v_area::text,'(مفيش)'));
  insert into _r values (31,'(٤) قبل/بعد','قرية فاقوس', coalesce(v_vil::text,'(مفيش)'));

  -- NULL
  select * into s from pg_temp.cat_stats(null::uuid);
  insert into _r values (40,'(٤) قبل/بعد','NULL (مفيش نطاق)',
    format('أقسام=%s · خدمات=%s · متاح=%s · فاضي=%s · مزوّدين=%s · طلبات=%s · طول=%s',
           s.cats, s.svcs, s.avail, s.empt, s.provs, s.ords, s.bytes));

  -- منطقة
  if v_area is not null then
    select * into s from pg_temp.cat_stats(v_area);
    insert into _r values (41,'(٤) قبل/بعد','منطقة فاقوس',
      format('أقسام=%s · خدمات=%s · متاح=%s · فاضي=%s · مزوّدين=%s · طلبات=%s · طول=%s',
             s.cats, s.svcs, s.avail, s.empt, s.provs, s.ords, s.bytes));
  end if;

  -- قرية
  if v_vil is not null then
    select * into s from pg_temp.cat_stats(v_vil);
    insert into _r values (42,'(٤) قبل/بعد','قرية فاقوس',
      format('أقسام=%s · خدمات=%s · متاح=%s · فاضي=%s · مزوّدين=%s · طلبات=%s · طول=%s',
             s.cats, s.svcs, s.avail, s.empt, s.provs, s.ords, s.bytes));

    select count(*) into v_ovl from public.svc_service_areas sa where sa.village_id = v_vil;
    insert into _r values (43,'(٤) قبل/بعد','تجاوزات على مستوى القرية (svc_service_areas)',
      format('عدد=%s · لو صفر يبقى قرية فاقوس = منطقة فاقوس بالظبط', v_ovl));
  end if;

  -- معرّف مجهول
  select * into s from pg_temp.cat_stats(gen_random_uuid());
  insert into _r values (44,'(٤) قبل/بعد','معرّف مجهول',
    format('أقسام=%s · خدمات=%s · متاح=%s · طول=%s', s.cats, s.svcs, s.avail, s.bytes));

  -- تأكيدات
  insert into _r values (50,'(٥) تأكيد','NULL مش []',
    case when length(public.svc_catalog_summary(null::uuid)::text) > 10 then 'PASS' else 'FAIL — لسه []' end);

  insert into _r values (51,'(٥) تأكيد','popular_categories(null) مش []',
    case when length(public.svc_popular_categories(null::uuid, 6)::text) > 10 then 'PASS' else 'FAIL' end);

  if v_vil is not null then
    insert into _r values (52,'(٥) تأكيد','popular_categories(قرية فاقوس) مش []',
      case when length(public.svc_popular_categories(v_vil, 6)::text) > 10 then 'PASS' else 'FAIL' end);
  end if;

  insert into _r values (53,'(٥) تأكيد','catalog_full(null) فيه أقسام',
    case when jsonb_array_length(coalesce(public.svc_catalog_full(null::boolean)->'categories','[]'::jsonb)) > 0
         then 'PASS' else 'FAIL' end);

  insert into _r values (54,'(٥) تأكيد','catalog_full() = catalog_full(false)',
    case when public.svc_catalog_full()::text = public.svc_catalog_full(false)::text then 'PASS' else 'FAIL' end);

  if v_area is not null then
    select * into s from pg_temp.cat_stats(v_area);
    insert into _r values (56,'(٥) تأكيد','منطقة فاقوس — مطابقة خط الأساس (40/5/7/11)',
      case when s.svcs = 40 and s.avail = 5 and s.provs = 7 and s.ords = 11
           then 'PASS — نفس الأرقام بالظبط'
           else format('⚠ اختلفت: خدمات=%s/40 · متاح=%s/5 · مزوّدين=%s/7 · طلبات=%s/11',
                       s.svcs, s.avail, s.provs, s.ords) end);
  end if;

  insert into _r values (55,'(٥) تأكيد','شكل الـjsonb ما اتغيّرش',
    case when (select bool_and(c ? 'id' and c ? 'available_count' and c ? 'orders_count'
                                  and c ? 'providers_count' and c ? 'empty_count' and c ? 'services_count')
                 from jsonb_array_elements(public.svc_catalog_summary(null::uuid)) c)
              then 'PASS — نفس المفاتيح' else 'FAIL' end);
exception when others then
  insert into _r values (99,'(٥) تأكيد','FAIL عام', sqlstate || ' · ' || sqlerrm);
end $$;

-- ---------------------------------------------------------------------
-- (٦) التقرير
-- ---------------------------------------------------------------------
select sec, item, detail from _r order by ord, item;
