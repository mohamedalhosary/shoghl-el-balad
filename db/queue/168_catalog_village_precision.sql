-- =====================================================================
-- 168_catalog_village_precision.sql
--
-- تكميل لـ167: رجّع دقة القرية.
--   svc_service_stats بترجع تاخد p_village الخام (زي الأصل) — هي بتفسّر
--   القرية→منطقتها جوه نفسها وبتعدّ المزوّدين اللي جوه القرية.
--   النطاق المفسّر (v_area) بقى مستخدم للطلبات بس.
--
-- النتيجة المتوقعة: قرية فاقوس تختلف عن منطقة فاقوس لو فيه مزوّدين جوه
-- القرية — ومتطابقة لو مفيش. الملف بيقيس الاتنين ويطبع الفرق.
--
-- نفس التوقيع · نفس أسماء البارامترات · نفس شكل الـjsonb · مفيش تعديل نصي.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (٠) قبل: أرقام 167 (قرية = منطقة)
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
  v_area uuid; v_vil uuid; s record;
begin
  select a.id into v_area from public.svc_areas a where a.name_ar ilike '%فاقوس%' and a.is_active order by a.id limit 1;
  select v.id into v_vil  from public.svc_villages v where v.name_ar ilike '%فاقوس%' and v.is_active order by v.id limit 1;

  if v_vil is not null then
    select * into s from pg_temp.cat_stats(v_vil);
    insert into _r values (10,'(٠) قبل (167)','قرية فاقوس',
      format('خدمات=%s · متاح=%s · مزوّدين=%s · طلبات=%s', s.svcs, s.avail, s.provs, s.ords));
  end if;
  if v_area is not null then
    select * into s from pg_temp.cat_stats(v_area);
    insert into _r values (11,'(٠) قبل (167)','منطقة فاقوس',
      format('خدمات=%s · متاح=%s · مزوّدين=%s · طلبات=%s', s.svcs, s.avail, s.provs, s.ords));
  end if;
end $$;

-- ---------------------------------------------------------------------
-- (١) التعريف الكامل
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

  with stats as (select * from public.svc_service_stats(p_village)),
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
-- (٢) إثبات من الكتالوج
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 20, '(٢) الكتالوج', 'التوقيع',
       format('(%s) → %s · STABLE=%s · SECURITY DEFINER=%s',
              pg_get_function_identity_arguments(p.oid),
              pg_get_function_result(p.oid),
              p.provolatile = 's', p.prosecdef)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_catalog_summary';

insert into _r (ord, sec, item, detail)
select 21, '(٢) الكتالوج', 'بنبعت للـstats المعرّف الخام',
       case when p.prosrc ilike '%svc_service_stats(p_village)%' then 'PASS'
            else 'FAIL — لسه بتبعت النطاق المفسّر' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_catalog_summary';

insert into _r (ord, sec, item, detail)
select 22, '(٢) الكتالوج', 'فرع الـ[] القديم',
       case when p.prosrc ~* 'if\s+v_scope\s+is\s+null\s+then\s+return\s+''\[\]''' then '⚠ لسه موجود' else 'PASS — اتشال' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_catalog_summary';

-- ---------------------------------------------------------------------
-- (٣) بعد
-- ---------------------------------------------------------------------
do $$
declare
  v_area uuid; v_vil uuid; s record; s2 record; v_in_vil int;
begin
  select a.id into v_area from public.svc_areas a where a.name_ar ilike '%فاقوس%' and a.is_active order by a.id limit 1;
  select v.id into v_vil  from public.svc_villages v where v.name_ar ilike '%فاقوس%' and v.is_active order by v.id limit 1;

  select * into s from pg_temp.cat_stats(null::uuid);
  insert into _r values (30,'(٣) بعد','NULL',
    format('أقسام=%s · خدمات=%s · متاح=%s · مزوّدين=%s · طلبات=%s · طول=%s',
           s.cats, s.svcs, s.avail, s.provs, s.ords, s.bytes));

  if v_area is not null then
    select * into s2 from pg_temp.cat_stats(v_area);
    insert into _r values (31,'(٣) بعد','منطقة فاقوس',
      format('خدمات=%s · متاح=%s · مزوّدين=%s · طلبات=%s', s2.svcs, s2.avail, s2.provs, s2.ords));
    insert into _r values (32,'(٣) بعد','منطقة فاقوس — مطابقة خط الأساس (40/5/7/11)',
      case when s2.svcs=40 and s2.avail=5 and s2.provs=7 and s2.ords=11
           then 'PASS — نفس الأرقام' else format('⚠ خدمات=%s/40 · متاح=%s/5 · مزوّدين=%s/7 · طلبات=%s/11',
                s2.svcs, s2.avail, s2.provs, s2.ords) end);
  end if;

  if v_vil is not null then
    select * into s from pg_temp.cat_stats(v_vil);
    insert into _r values (33,'(٣) بعد','قرية فاقوس',
      format('خدمات=%s · متاح=%s · مزوّدين=%s · طلبات=%s', s.svcs, s.avail, s.provs, s.ords));

    select count(*) into v_in_vil from public.svc_providers p
     where public.svc_provider_in_village(p.id, v_vil);
    insert into _r values (34,'(٣) بعد','مزوّدين جوه القرية',
      format('عدد=%s · ده اللي بيفسّر الفرق في متاح/مزوّدين', v_in_vil));

    if v_area is not null then
      insert into _r values (35,'(٣) بعد','الفرق (منطقة − قرية)',
        format('متاح: %s − %s = %s · مزوّدين: %s − %s = %s',
               s2.avail, s.avail, s2.avail - s.avail,
               s2.provs, s.provs, s2.provs - s.provs));
      insert into _r values (36,'(٣) بعد','دقة القرية شغالة',
        case when v_in_vil > 0 and s.avail <> s2.avail then 'PASS — القرية بتختلف عن المنطقة'
             when v_in_vil = 0 then 'القرية = المنطقة لأن مفيش مزوّدين جوه القرية (صح)'
             else 'القرية = المنطقة رغم وجود مزوّدين — محتاج مراجعة' end);
    end if;
  end if;

  insert into _r values (40,'(٤) تأكيد','summary(null) مش []',
    case when length(public.svc_catalog_summary(null::uuid)::text) > 10 then 'PASS' else 'FAIL' end);

  insert into _r values (41,'(٤) تأكيد','popular(null) مش []',
    case when length(public.svc_popular_categories(null::uuid, 6)::text) > 10 then 'PASS' else 'FAIL' end);

  insert into _r values (42,'(٤) تأكيد','شكل الـjsonb ما اتغيّرش',
    case when (select bool_and(c ? 'id' and c ? 'available_count' and c ? 'orders_count'
                                  and c ? 'providers_count' and c ? 'empty_count' and c ? 'services_count')
                 from jsonb_array_elements(public.svc_catalog_summary(null::uuid)) c)
              then 'PASS — نفس المفاتيح' else 'FAIL' end);
exception when others then
  insert into _r values (99,'(٤) تأكيد','FAIL عام', sqlstate || ' · ' || sqlerrm);
end $$;

-- ---------------------------------------------------------------------
select sec, item, detail from _r order by ord, item;
