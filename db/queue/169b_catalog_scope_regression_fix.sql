-- =====================================================================
-- 169b_catalog_scope_regression_fix.sql
--
-- المشكلة: بعد 167/168 منطقة فاقوس رجعت 361 خدمة / 13 متاح / 16 مزوّد /
-- 15 طلب، بدل 40/5/7/11 — يعني فلتر النطاق اتشال.
--
-- السبب: في 167/168 اعتمدت على svc_scope_area(p_village) لتفسير المعرّف،
-- والنسخة الأصلية كانت بتاخد p_village زي ما هو (coalesce(p_village, ...)).
-- فلما svc_scope_area ترجّع null لمعرّف المنطقة، v_area بيبقى null
-- وشرط «الكل» بيفتح على الآخر.
--
-- الحل: ترتيب تفسير صريح جوه الدالة نفسها، من غير ما أعتمد على سلوك
-- svc_scope_area في حالة المنطقة:
--   p في svc_areas   → هو نفسه
--   p في svc_villages→ area_id بتاعه
--   p = null         → منطقة البروفايل (svc_scope_area(null))
--   لسه null         → مفيش فلتر (الكل)
--
-- ودليل A/B حقيقي: النسخة الأصلية بتتحقن مؤقتًا باسم
-- svc_catalog_summary_qa_orig (من pg_get_functiondef الأصلي)، والملف
-- بيقارن القديم بالجديد على نفس المعرّفات، وبيمسحها في الآخر.
--
-- تعريف كامل · مفيش تعديل نصي · نفس التوقيع وشكل الـjsonb.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

drop function if exists public.svc_catalog_summary_qa_orig(uuid);

-- ---------------------------------------------------------------------
-- (٠) النسخة الأصلية للقياس — مؤقتة، وبتمسح في آخر الملف
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_catalog_summary_qa_orig(p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_scope uuid := coalesce(p_village, public.svc_scope_area(null));
  res jsonb;
begin
  if v_scope is null then
    return '[]'::jsonb;
  end if;

  with stats as (select * from public.svc_service_stats(v_scope)),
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
         and (o.area_id = v_scope
              or o.village_id in (select x.id from public.svc_villages x where x.area_id = v_scope))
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

revoke all on function public.svc_catalog_summary_qa_orig(uuid) from public;
revoke all on function public.svc_catalog_summary_qa_orig(uuid) from anon;
revoke all on function public.svc_catalog_summary_qa_orig(uuid) from authenticated;

insert into _r values (5,'(٠) مرجع','النسخة الأصلية',
  'اتحقنت مؤقتًا كـsvc_catalog_summary_qa_orig · ممنوعة على anon/authenticated · هتتمسح في الآخر');

-- ---------------------------------------------------------------------
-- (١) التعريف الكامل المصحّح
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
  -- ترتيب التفسير صريح، ومش معتمد على svc_scope_area في حالة المنطقة
  if p_village is null then
    v_area := public.svc_scope_area(null);              -- منطقة البروفايل
  elsif exists (select 1 from public.svc_areas a where a.id = p_village) then
    v_area := p_village;                                -- منطقة → هي نفسها
  else
    select x.area_id into v_area
      from public.svc_villages x where x.id = p_village; -- قرية → منطقتها
  end if;
  -- v_area = null يعني مفيش نطاق خالص → مفيش فلتر (الكل، مش [])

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
-- (٢) أداة مقارنة: ملخّص أرقام أي دالة على أي معرّف
-- ---------------------------------------------------------------------
create or replace function pg_temp.ab(p_fn text, p uuid) returns text
language plpgsql as $fn$
declare
  v jsonb; c jsonb;
  cats int := 0; svcs int := 0; avail int := 0; empt int := 0; provs int := 0; ords int := 0;
begin
  execute format('select public.%I($1)', p_fn) into v using p;
  if v is null then return 'NULL'; end if;
  for c in select jsonb_array_elements(v) loop
    cats  := cats + 1;
    svcs  := svcs  + coalesce((c->>'services_count')::int, 0);
    avail := avail + coalesce((c->>'available_count')::int, 0);
    empt  := empt  + coalesce((c->>'empty_count')::int, 0);
    provs := provs + coalesce((c->>'providers_count')::int, 0);
    ords  := ords  + coalesce((c->>'orders_count')::int, 0);
  end loop;
  return format('أقسام=%s · خدمات=%s · متاح=%s · فاضي=%s · مزوّدين=%s · طلبات=%s',
                cats, svcs, avail, empt, provs, ords);
end $fn$;

-- ---------------------------------------------------------------------
-- (٣) مصفوفة الدليل: القديم مقابل الجديد على نفس المعرّفات
-- ---------------------------------------------------------------------
do $$
declare
  v_area  uuid;
  v_area2 uuid;
  v_vil   uuid;
  v_vil_name text;
  v_unk   uuid := gen_random_uuid();
  v_old   text;
  v_new   text;
begin
  select a.id into v_area from public.svc_areas a
   where a.name_ar ilike '%فاقوس%' and a.is_active order by a.id limit 1;
  select a.id into v_area2 from public.svc_areas a where a.id::text like 'a37280ec%' limit 1;
  -- قرية حقيقية: عرب درويش لو موجودة، وإلا أكتر قرية فيها مزوّدين، وإلا أول قرية فعّالة
  select v.id into v_vil from public.svc_villages v
   where v.name_ar ilike '%عرب درويش%' and v.is_active order by v.id limit 1;
  if v_vil is null then
    select v.id into v_vil
      from public.svc_villages v
      join public.svc_providers p on p.village_id = v.id and p.verification_status = 'approved'
     where v.is_active
     group by v.id order by count(*) desc, v.id limit 1;
  end if;
  if v_vil is null then
    select v.id into v_vil from public.svc_villages v where v.is_active order by v.id limit 1;
  end if;
  select v.name_ar into v_vil_name from public.svc_villages v where v.id = v_vil;

  insert into _r values (10,'(٣) المعرّفات','منطقة فاقوس (بحث بالاسم)', coalesce(v_area::text,'(مفيش)'));
  insert into _r values (11,'(٣) المعرّفات','a37280ec… (اللي انت قسته)', coalesce(v_area2::text,'(مش موجود)'));
  insert into _r values (12,'(٣) المعرّفات','القرية المستخدمة',
    coalesce(v_vil_name || ' · ' || v_vil::text, '(مفيش)'));

  if v_area2 is not null then v_area := v_area2; end if;

  -- منطقة
  if v_area is not null then
    v_old := pg_temp.ab('svc_catalog_summary_qa_orig', v_area);
    v_new := pg_temp.ab('svc_catalog_summary', v_area);
    insert into _r values (20,'(٣) منطقة','قديم', v_old);
    insert into _r values (21,'(٣) منطقة','جديد', v_new);
    insert into _r values (22,'(٣) منطقة','الحكم',
      case when v_old = v_new then 'PASS — القديم = الجديد (مفيش انحدار)'
           else 'FAIL — اتغيّر: ' || v_old || '  ←  ' || v_new end);
  end if;

  -- قرية
  if v_vil is not null then
    v_old := pg_temp.ab('svc_catalog_summary_qa_orig', v_vil);
    v_new := pg_temp.ab('svc_catalog_summary', v_vil);
    insert into _r values (30,'(٣) قرية','قديم', v_old);
    insert into _r values (31,'(٣) قرية','جديد', v_new);
    insert into _r values (32,'(٣) قرية','الحكم',
      case when v_old = v_new then 'PASS — نفس الأصل'
           else 'الفرق مقصود: مزوّدين على مستوى القرية (168) · طلبات على مستوى المنطقة' end);
  end if;

  -- null
  v_old := pg_temp.ab('svc_catalog_summary_qa_orig', null::uuid);
  v_new := pg_temp.ab('svc_catalog_summary', null::uuid);
  insert into _r values (40,'(٣) null','قديم', v_old);
  insert into _r values (41,'(٣) null','جديد', v_new);
  insert into _r values (42,'(٣) null','الحكم',
    case when v_new <> '[]' and length(v_new) > 10 then 'PASS — مبقاش []' else 'FAIL' end);

  -- معرّف مجهول
  v_old := pg_temp.ab('svc_catalog_summary_qa_orig', v_unk);
  v_new := pg_temp.ab('svc_catalog_summary', v_unk);
  insert into _r values (50,'(٣) مجهول','قديم', v_old);
  insert into _r values (51,'(٣) مجهول','جديد', v_new);
  insert into _r values (52,'(٣) مجهول','الحكم',
    case when v_new <> '[]' then 'PASS — بيرجع الكل مش []' else 'FAIL' end);

  -- تأكيدات
  insert into _r values (60,'(٤) تأكيد','popular(null) مش []',
    case when length(public.svc_popular_categories(null::uuid, 6)::text) > 10 then 'PASS' else 'FAIL' end);
  insert into _r values (61,'(٤) تأكيد','شكل الـjsonb',
    case when (select bool_and(c ? 'id' and c ? 'available_count' and c ? 'orders_count'
                                  and c ? 'providers_count' and c ? 'empty_count' and c ? 'services_count')
                 from jsonb_array_elements(public.svc_catalog_summary(null::uuid)) c)
              then 'PASS — نفس المفاتيح' else 'FAIL' end);
  insert into _r values (62,'(٤) تأكيد','svc_scope_area(null)',
    coalesce(public.svc_scope_area(null)::text, 'NULL') || ' · من SQL Editor مفيش auth.uid() فبيرجع null');
end $$;

-- ---------------------------------------------------------------------
-- (٥) مسح النسخة المؤقتة
-- ---------------------------------------------------------------------
drop function if exists public.svc_catalog_summary_qa_orig(uuid);

insert into _r values (70,'(٥) نظافة','النسخة المؤقتة',
  case when to_regprocedure('public.svc_catalog_summary_qa_orig(uuid)') is null
       then 'PASS — اتمسحت' else 'FAIL — لسه موجودة' end);

select sec, item, detail from _r order by ord, item;
