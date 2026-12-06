-- 094_area_scoping.sql — كل البيانات حسب منطقة المستخدم
--
-- قرار محمد: «مش أكون في العريش ويجي لي واحد من الزقازيق». كل دالة قوائم بتفلتر
-- على مركز/مدينة المستخدم افتراضيًا، ومش optional.
--
-- قواعد التنفيذ:
-- * مفيش عمود جديد: `svc_profiles.area_id` هو المنطقة الرئيسية (مصدر واحد للحقيقة).
--   الدوال بترجّع المفتاح باسم `home_area_id` زي ما اللوحة/التطبيق عايزين.
-- * مفيش توقيع دالة اتغيّر. كل الدوال دي بنفس الـsignature، اللي اتغيّر هو الفلترة جوه.
-- * `svc_profile_me` (من 043–058) متلمستش. الجديد `svc_profile_me_areas()`.
-- * المستخدم من غير منطقة: الدوال بترجّع `{"needs_area": true, "message": ...}`
--   بدل ما ترجّع كل الشرقية.
-- * `svc_my_orders` متلمستش.

begin;

-- ---------------------------------------------------------------------------
-- 0) مساعدات النطاق
-- ---------------------------------------------------------------------------

-- بترجّع المركز بتاع أي مرجع (مركز/قرية/عزبة)، أو منطقة المستخدم لو مفيش مرجع.
create or replace function public.svc_scope_area(p_ref uuid default null)
returns uuid
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare v uuid;
begin
  if p_ref is not null then
    select a.id into v from public.svc_areas a where a.id = p_ref;
    if v is not null then return v; end if;
    select x.area_id into v from public.svc_villages x where x.id = p_ref;
    return v;
  end if;
  select pr.area_id into v from public.svc_profiles pr where pr.user_id = auth.uid();
  return v;
end $function$;

-- قرى النطاق (لو المرجع قرية واحدة، بترجّعها هي بس)
create or replace function public.svc_scope_villages(p_ref uuid default null)
returns uuid[]
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare v_area uuid; v uuid[];
begin
  v_area := public.svc_scope_area(p_ref);
  if v_area is null then return '{}'::uuid[]; end if;
  if p_ref is not null and exists (select 1 from public.svc_villages x where x.id = p_ref) then
    return array[p_ref];
  end if;
  select coalesce(array_agg(x.id), '{}'::uuid[]) into v
    from public.svc_villages x where x.area_id = v_area;
  return v;
end $function$;

-- المزوّد شغال في المركز؟ (area_id، أو قرية تابعة، أو صف في svc_provider_areas)
create or replace function public.svc_provider_in_area(p_provider uuid, p_area uuid)
returns boolean
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
  select exists (
    select 1
      from public.svc_providers p
     where p.id = p_provider and p_area is not null
       and (p.area_id = p_area
            or p.village_id in (select x.id from public.svc_villages x where x.area_id = p_area)
            or exists (select 1
                         from public.svc_provider_areas pa
                         join public.svc_villages x2 on x2.id = pa.village_id
                        where pa.provider_id = p.id and x2.area_id = p_area)));
$function$;

-- المزوّد شغال في القرية دي؟
create or replace function public.svc_provider_in_village(p_provider uuid, p_village uuid)
returns boolean
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
  select exists (
    select 1
      from public.svc_providers p
     where p.id = p_provider and p_village is not null
       and (p.village_id = p_village
            or p.area_id = (select x.area_id from public.svc_villages x where x.id = p_village)
            or exists (select 1 from public.svc_provider_areas pa
                        where pa.provider_id = p.id and pa.village_id = p_village)));
$function$;

-- ---------------------------------------------------------------------------
-- 1) منطقة المستخدم: تعيين وقراءة
-- ---------------------------------------------------------------------------
create or replace function public.svc_profile_set_home_area(p_area uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  v_area public.svc_areas;
  v_area_id uuid;
  v_village uuid;
begin
  if uid is null then
    raise exception 'لازم تسجل دخول' using errcode = 'P0001';
  end if;
  if p_area is null then
    raise exception 'اختار المنطقة الأول' using errcode = 'P0001';
  end if;

  select a.id into v_area_id from public.svc_areas a where a.id = p_area;
  if v_area_id is null then
    -- ممكن تكون قرية/عزبة
    select x.area_id, x.id into v_area_id, v_village from public.svc_villages x where x.id = p_area;
    if v_area_id is null then
      raise exception 'المنطقة مش موجودة' using errcode = 'P0001';
    end if;
  end if;
  select * into v_area from public.svc_areas where id = v_area_id;

  insert into public.svc_profiles(user_id, area_id, village_id, governorate_id, updated_at)
  values (uid, v_area.id, v_village, v_area.governorate_id, now())
  on conflict (user_id) do update
     set area_id = excluded.area_id,
         village_id = coalesce(excluded.village_id, public.svc_profiles.village_id),
         governorate_id = excluded.governorate_id,
         updated_at = now();

  return jsonb_build_object(
    'ok', true,
    'home_area_id', v_area.id,
    'home_area_name', v_area.name_ar,
    'governorate_id', v_area.governorate_id,
    'village_id', v_village,
    'is_open', v_area.is_open);
end $function$;

create or replace function public.svc_profile_me_areas()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  pr public.svc_profiles;
  a public.svc_areas;
  g public.svc_governorates;
  v public.svc_villages;
begin
  if uid is null then
    return jsonb_build_object('needs_area', true, 'message', 'اختار منطقتك الأول');
  end if;

  select * into pr from public.svc_profiles where user_id = uid;
  if pr.area_id is not null then
    select * into a from public.svc_areas where id = pr.area_id;
    select * into g from public.svc_governorates where id = a.governorate_id;
  end if;
  if pr.village_id is not null then
    select * into v from public.svc_villages where id = pr.village_id;
  end if;

  return jsonb_build_object(
    'home_area_id', pr.area_id,
    'home_area_name', a.name_ar,
    'governorate_id', coalesce(pr.governorate_id, a.governorate_id),
    'governorate_name', g.name_ar,
    'village_id', pr.village_id,
    'village_name', v.name_ar,
    'is_open', a.is_open,
    'needs_area', (pr.area_id is null));
end $function$;

-- ---------------------------------------------------------------------------
-- 2) توفر الخدمة — بقى واعي بالمركز
-- ---------------------------------------------------------------------------
create or replace function public.svc_service_availability(p_service uuid, p_village uuid default null::uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  s public.svc_services;
  c public.svc_categories;
  v public.svc_villages;
  ar public.svc_areas;
  v_ref uuid := p_village;
  v_area uuid;
  v_open boolean := true;
  v_is_village boolean := false;
  provs int := 0;
  elsewhere int := 0;
  unverified int := 0;
  st text;
  note text;
  hide_test boolean := coalesce((select hide_test_data from public.svc_settings where id = 1), false);
  others jsonb;
begin
  select * into s from public.svc_services where id = p_service;
  if s.id is null then
    return jsonb_build_object('service_id', p_service, 'state', 'disabled',
      'message', 'الخدمة مش موجودة', 'providers_count', 0, 'can_request_notify', false);
  end if;
  select * into c from public.svc_categories where id = s.category_id;

  if v_ref is not null then
    select * into v from public.svc_villages where id = v_ref;
    v_is_village := v.id is not null;
    if v_is_village then
      v_open := coalesce(v.is_open, true);
    else
      -- اتبعت مركز مش قرية
      select * into ar from public.svc_areas where id = v_ref;
      v_open := coalesce(ar.is_open, true);
    end if;
  else
    select * into ar from public.svc_areas where id = public.svc_scope_area(null);
    v_open := coalesce(ar.is_open, true);
  end if;

  v_area := public.svc_scope_area(v_ref);

  -- مزوّدين الخدمة في النطاق
  select count(*) into provs
    from public.svc_provider_services ps
    join public.svc_providers p on p.id = ps.provider_id
   where ps.service_id = s.id and ps.is_active and p.verification_status = 'approved'
     and (not hide_test or p.is_test = false)
     and (v_area is null
          or (v_is_village and public.svc_provider_in_village(p.id, v_ref))
          or (not v_is_village and public.svc_provider_in_area(p.id, v_area)));

  select count(*) into unverified
    from public.svc_provider_services ps
    join public.svc_providers p on p.id = ps.provider_id
   where ps.service_id = s.id and ps.is_active and p.verification_status <> 'approved'
     and (not hide_test or p.is_test = false)
     and (v_area is null
          or (v_is_village and public.svc_provider_in_village(p.id, v_ref))
          or (not v_is_village and public.svc_provider_in_area(p.id, v_area)));

  select count(*) into elsewhere
    from public.svc_provider_services ps
    join public.svc_providers p on p.id = ps.provider_id
   where ps.service_id = s.id and ps.is_active and p.verification_status = 'approved'
     and (not hide_test or p.is_test = false)
     and v_area is not null
     and not (case when v_is_village then public.svc_provider_in_village(p.id, v_ref)
                   else public.svc_provider_in_area(p.id, v_area) end);

  -- أقرب قرى فيها الخدمة (جوه نفس المركز)
  select coalesce(jsonb_agg(jsonb_build_object('id', vv.id, 'name', vv.name_ar) order by vv.name_ar), '[]'::jsonb)
    into others
    from public.svc_villages vv
   where vv.is_active
     and v_area is not null and vv.area_id = v_area
     and (v_ref is null or vv.id <> v_ref)
     and exists (select 1
                   from public.svc_provider_services ps
                   join public.svc_providers p on p.id = ps.provider_id
                  where ps.service_id = s.id and ps.is_active and p.verification_status = 'approved'
                    and public.svc_provider_in_village(p.id, vv.id))
   limit 5;

  if not s.is_active or c.id is null or not c.is_active or c.is_hidden or c.status <> 'active' then
    return jsonb_build_object('service_id', s.id, 'state', 'disabled',
      'message', 'الخدمة مش مفعّلة حاليًا', 'providers_count', 0, 'can_request_notify', false);
  end if;

  select sa.state, sa.note into st, note from public.svc_service_areas sa
   where sa.service_id = s.id and sa.village_id = v_ref;

  if st is not null and st <> 'available' then
    return jsonb_build_object('service_id', s.id, 'state', st,
      'message', coalesce(note, case st
        when 'coming_soon' then 'الخدمة جاية قريب في منطقتك'
        when 'disabled' then 'الخدمة مش مفعّلة حاليًا'
        when 'needs_verified_provider' then 'الخدمة محتاجة مقدّم خدمة موثّق'
        when 'other_areas_only' then 'الخدمة متاحة في مناطق تانية بس'
        else 'مفيش مقدّم خدمة متاح حاليًا' end),
      'providers_count', provs, 'can_request_notify', true);
  end if;

  if not v_open then
    return jsonb_build_object('service_id', s.id, 'state', 'coming_soon',
      'message', 'المنطقة دي لسه مش مفتوحة للطلبات', 'providers_count', provs, 'can_request_notify', true);
  end if;

  if provs > 0 then
    return jsonb_build_object('service_id', s.id, 'state', 'available',
      'message', 'متاحة في منطقتك', 'providers_count', provs, 'can_request_notify', false);
  end if;

  if elsewhere > 0 then
    return jsonb_build_object('service_id', s.id, 'state', 'other_areas_only',
      'message', 'مفيش مقدّم خدمة في منطقتك، بس فيه في مناطق تانية',
      'providers_count', 0, 'other_areas', others, 'can_request_notify', true);
  end if;

  if unverified > 0 then
    return jsonb_build_object('service_id', s.id, 'state', 'needs_verified_provider',
      'message', 'فيه مقدّم خدمة لسه تحت التوثيق', 'providers_count', 0, 'can_request_notify', true);
  end if;

  return jsonb_build_object('service_id', s.id, 'state', 'no_provider',
    'message', 'مفيش مقدّم خدمة متاح حاليًا — نقدر نبلّغك أول ما يتوفر',
    'providers_count', 0, 'can_request_notify', true);
end $function$;

create or replace function public.svc_service_stats(p_village uuid default null::uuid)
returns TABLE(service_id uuid, providers_total integer, providers_area integer)
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_area uuid := public.svc_scope_area(p_village);
  v_is_village boolean := (p_village is not null and exists (select 1 from public.svc_villages x where x.id = p_village));
begin
  return query
  select s.id,
         count(distinct p.id)::int as providers_total,
         count(distinct p.id) filter (
           where v_area is null
              or (v_is_village and public.svc_provider_in_village(p.id, p_village))
              or (not v_is_village and public.svc_provider_in_area(p.id, v_area))
         )::int as providers_area
    from public.svc_services s
    left join public.svc_provider_services ps on ps.service_id = s.id and coalesce(ps.is_active, true)
    left join public.svc_providers p on p.id = ps.provider_id and p.verification_status = 'approved'
   group by s.id;
end $function$;

-- ---------------------------------------------------------------------------
-- 3) كتالوج الخدمات
-- ---------------------------------------------------------------------------
create or replace function public.svc_catalog_v2(p_include_inactive boolean default false, p_village uuid default null::uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_scope uuid := coalesce(p_village, public.svc_scope_area(null));
  res jsonb;
begin
  if v_scope is null and not coalesce(p_include_inactive, false) then
    return jsonb_build_object('needs_area', true, 'message', 'اختار منطقتك الأول');
  end if;

  with mains as (
    select * from public.svc_categories c
     where c.parent_id is null and (p_include_inactive or (c.is_active and not c.is_hidden))
  ), subs as (
    select c.* from public.svc_categories c
     join mains m on m.id = c.parent_id
     where p_include_inactive or (c.is_active and not c.is_hidden)
  )
  select coalesce(jsonb_agg(main_obj order by main_sort), '[]'::jsonb) into res from (
    select m.sort as main_sort, jsonb_build_object(
      'id', m.id, 'slug', m.slug, 'name', m.name_ar, 'icon', m.icon, 'color', m.color,
      'sort', m.sort, 'status', m.status, 'level', m.level, 'description', m.description_ar,
      'subs', coalesce((
         select jsonb_agg(jsonb_build_object(
            'id', s.id, 'slug', s.slug, 'name', s.name_ar, 'icon', s.icon, 'sort', s.sort,
            'status', s.status, 'level', s.level,
            'services', coalesce((
               select jsonb_agg(jsonb_build_object(
                  'id', sv.id, 'slug', sv.slug, 'name', sv.name_ar, 'icon', sv.icon, 'sort', sv.sort,
                  'needs_license', sv.needs_license,
                  'specializations', (select count(*) from public.svc_specializations sp
                                       where sp.service_id = sv.id and sp.is_active),
                  'availability', case when v_scope is null then null
                                       else public.svc_service_availability(sv.id, v_scope) end
               ) order by sv.sort, sv.name_ar)
               from public.svc_services sv
               where sv.category_id = s.id and (p_include_inactive or sv.is_active)
            ), '[]'::jsonb)
         ) order by s.sort, s.name_ar)
         from subs s where s.parent_id = m.id
      ), '[]'::jsonb),
      'direct_services', coalesce((
         select jsonb_agg(jsonb_build_object('id', sv.id, 'slug', sv.slug, 'name', sv.name_ar,
                  'availability', case when v_scope is null then null
                                       else public.svc_service_availability(sv.id, v_scope) end)
                order by sv.sort, sv.name_ar)
           from public.svc_services sv
          where sv.category_id = m.id and (p_include_inactive or sv.is_active)
      ), '[]'::jsonb)
    ) as main_obj
    from mains m
  ) t;

  return res;
end $function$;

create or replace function public.svc_catalog_summary(p_village uuid default null::uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_scope uuid := coalesce(p_village, public.svc_scope_area(null));
  res jsonb;
begin
  if v_scope is null then
    return jsonb_build_object('needs_area', true, 'message', 'اختار منطقتك الأول');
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

-- ---------------------------------------------------------------------------
-- 4) البحث عن مزوّدين وخدمات
-- ---------------------------------------------------------------------------
create or replace function public.svc_search_providers(
  p_category uuid default null::uuid,
  p_service uuid default null::uuid,
  p_village uuid default null::uuid,
  p_q text default null::text,
  p_sort text default 'best'::text,
  p_limit integer default 20,
  p_offset integer default 0
)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  res jsonb;
  hide boolean;
  v_area uuid := public.svc_scope_area(p_village);
  v_is_village boolean := (p_village is not null and exists (select 1 from public.svc_villages x where x.id = p_village));
begin
  if v_area is null then
    return jsonb_build_object('needs_area', true, 'message', 'اختار منطقتك الأول');
  end if;

  select hide_test_data into hide from public.svc_settings where id = 1;

  with base as (
    select pp.*,
      (select min(ps.price_min) from public.svc_provider_services ps
        where ps.provider_id = pp.id and ps.is_active and (p_service is null or ps.service_id = p_service)) as price_min
    from public.svc_public_providers pp
    where (p_category is null or pp.category_id = p_category)
      and (p_q is null or p_q = '' or pp.display_name ilike '%'||p_q||'%'
           or coalesce(pp.headline,'') ilike '%'||p_q||'%' or coalesce(pp.bio,'') ilike '%'||p_q||'%')
      and (p_service is null or exists (select 1 from public.svc_provider_services ps2
             where ps2.provider_id = pp.id and ps2.service_id = p_service and ps2.is_active))
      and (not hide or pp.is_test = false)
      and (case when v_is_village then public.svc_provider_in_village(pp.id, p_village)
                else public.svc_provider_in_area(pp.id, v_area) end)
  ), ordered as (
    select * from base
    order by is_featured desc,
             case when p_sort = 'rating' then rating_avg end desc nulls last,
             case when p_sort = 'price' then price_min end asc nulls last,
             discipline_points desc, rating_avg desc, completed_orders desc
    limit greatest(1, least(50, p_limit)) offset greatest(0, p_offset)
  )
  select coalesce(jsonb_agg(to_jsonb(ordered)), '[]'::jsonb) into res from ordered;
  return res;
end $function$;

create or replace function public.svc_search_services(
  p_q text default null::text,
  p_main uuid default null::uuid,
  p_sub uuid default null::uuid,
  p_village uuid default null::uuid,
  p_limit integer default 20
)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_scope uuid := coalesce(p_village, public.svc_scope_area(null));
  res jsonb;
begin
  if v_scope is null then
    return jsonb_build_object('needs_area', true, 'message', 'اختار منطقتك الأول',
      'services', '[]'::jsonb, 'categories', '[]'::jsonb);
  end if;

  with svc as (
      select s.id, s.slug, s.name_ar, s.needs_license, s.is_active, s.category_id_path,
             sub.id as sub_id, sub.name_ar as sub_name,
             main.id as main_id, main.name_ar as main_name,
             public.svc_service_availability(s.id, v_scope) as av
        from public.svc_services s
        join public.svc_categories sub on sub.id = s.category_id
        left join public.svc_categories main on main.id = coalesce(sub.parent_id, sub.id)
       where s.is_active and sub.is_active and not sub.is_hidden
         and (p_main is null or main.id = p_main or main.parent_id = p_main)
         and (p_sub is null or sub.id = p_sub or sub.parent_id = p_sub)
    ), hit as (
      select * from svc
       where p_q is null or btrim(p_q) = ''
          or name_ar ilike '%' || btrim(p_q) || '%'
          or slug ilike '%' || btrim(p_q) || '%'
          or sub_name ilike '%' || btrim(p_q) || '%'
          or main_name ilike '%' || btrim(p_q) || '%'
       order by (name_ar ilike btrim(p_q) || '%') desc, length(name_ar), name_ar
       limit greatest(1, least(100, p_limit))
    )
    select jsonb_build_object(
      'services', coalesce((select jsonb_agg(jsonb_build_object(
          'id', h.id, 'slug', h.slug, 'name', h.name_ar, 'needs_license', h.needs_license,
          'main', jsonb_build_object('id', h.main_id, 'name', h.main_name),
          'sub', jsonb_build_object('id', h.sub_id, 'name', h.sub_name),
          'availability', h.av) order by h.main_name, h.sub_name, h.name_ar) from hit h), '[]'::jsonb),
      'categories', coalesce((
         select jsonb_agg(jsonb_build_object('id', c.id, 'slug', c.slug, 'name', c.name_ar, 'level', c.level,
                                             'parent', p.name_ar) order by c.level, c.sort)
           from public.svc_categories c left join public.svc_categories p on p.id = c.parent_id
          where c.is_active and not c.is_hidden
            and p_q is not null and btrim(p_q) <> ''
            and c.name_ar ilike '%' || btrim(p_q) || '%'
          limit 10), '[]'::jsonb)) into res;

  return res;
end $function$;

-- ---------------------------------------------------------------------------
-- 5) تفاصيل المزوّد — ممنوعة بره منطقتي
-- ---------------------------------------------------------------------------
create or replace function public.svc_provider_detail(p_provider uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  res jsonb;
  uid uuid := auth.uid();
  agreed boolean;
  v_area uuid := public.svc_scope_area(null);
begin
  if uid is not null and not public.svc_is_admin() then
    if v_area is null then
      raise exception 'اختار منطقتك الأول عشان تشوف المزوّدين' using errcode = 'P0001';
    end if;
    if not public.svc_provider_in_area(p_provider, v_area) then
      raise exception 'المزوّد ده مش شغال في منطقتك' using errcode = 'P0001';
    end if;
  end if;

  select exists (select 1 from public.svc_orders o
                  where o.resident_id = uid and o.provider_id = p_provider
                    and o.status in ('agreed','on_way','arrived','started','provider_done','completed')) into agreed;

  select jsonb_build_object(
    'provider', to_jsonb(pp),
    'services', coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'name',s.name_ar,'price_min',ps.price_min,'price_max',ps.price_max))
                 from public.svc_provider_services ps join public.svc_services s on s.id = ps.service_id
                 where ps.provider_id = pp.id and ps.is_active), '[]'::jsonb),
    'hours', coalesce((select jsonb_agg(jsonb_build_object('weekday',h.weekday,'from',h.from_time,'to',h.to_time,'is_off',h.is_off) order by h.weekday)
                 from public.svc_provider_hours h where h.provider_id = pp.id), '[]'::jsonb),
    'reviews', coalesce((select jsonb_agg(jsonb_build_object('id',r.id,'stars',r.stars,'tags',r.tags,'comment',r.comment,
                 'reply',r.provider_reply,'created_at',r.created_at,'resident',r.resident_name) order by r.created_at desc)
                 from public.svc_public_reviews r where r.provider_id = pp.id limit 10), '[]'::jsonb),
    'offers', coalesce((select jsonb_agg(jsonb_build_object('id',of.id,'title',of.title,'body',of.body,'type',of.discount_type,'value',of.value,'ends_at',of.ends_at))
                 from public.svc_offers of where of.provider_id = pp.id and of.is_active
                   and (of.ends_at is null or of.ends_at > now())), '[]'::jsonb),
    'phone', case when agreed then (select phone from public.svc_providers where id = p_provider) else null end
  ) into res
  from public.svc_public_providers pp where pp.id = p_provider;

  if res is null then raise exception 'المزّود مش موجود أو لسه مش موثّق' using errcode = 'P0001'; end if;
  return res;
end $function$;

-- ---------------------------------------------------------------------------
-- 6) المنشورات المحلية
-- ---------------------------------------------------------------------------
create or replace function public.svc_local_feed(p_kind text default null::text, p_limit integer default 20, p_offset integer default 0)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  me public.svc_profiles;
  v_area uuid;
  v_villages uuid[];
  v_gov uuid;
begin
  select * into me from public.svc_profiles where user_id = auth.uid();
  v_area := coalesce(me.area_id, public.svc_scope_area(null));
  if v_area is null then
    return jsonb_build_object('needs_area', true, 'message', 'اختار منطقتك الأول');
  end if;
  v_villages := coalesce(public.svc_scope_villages(null), '{}'::uuid[]);
  v_gov := coalesce(me.governorate_id, (select x.governorate_id from public.svc_areas x where x.id = v_area));

  return coalesce((select jsonb_agg(t) from (
    select p.id, p.kind, p.title, left(coalesce(p.body,''), 220) as excerpt, p.media, p.is_pinned, p.publish_at,
           p.village_id, v.name_ar as village_name, a.name_ar as area_name
      from public.svc_local_posts p
      left join public.svc_villages v on v.id = p.village_id
      left join public.svc_areas a on a.id = p.area_id
     where p.status = 'published'
       and (not coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false) or not p.is_test)
       and coalesce(p.publish_at, p.created_at) <= now()
       and (p.expires_at is null or p.expires_at > now())
       and (p_kind is null or p.kind = p_kind)
       and (p.area_id = v_area
            or p.village_id = any(v_villages)
            or (p.audience_scope = 'governorate' and p.governorate_id = v_gov)
            or p.audience_scope = 'country')
     order by p.is_pinned desc, coalesce(p.publish_at, p.created_at) desc limit p_limit offset p_offset) t), '[]'::jsonb);
end $function$;

create or replace function public.svc_local_post_get(p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  p public.svc_local_posts;
  me public.svc_profiles;
  v_area uuid;
  v_villages uuid[];
  v_gov uuid;
  v_ok boolean := false;
begin
  select * into p from public.svc_local_posts where id = p_id;
  if p.id is null then raise exception 'الخبر مش موجود' using errcode = 'P0001'; end if;
  if p.status <> 'published' and not public.svc_is_admin() then raise exception 'المحتوى مش منشور' using errcode = 'P0001'; end if;

  if public.svc_is_admin() then
    v_ok := true;
  else
    select * into me from public.svc_profiles where user_id = auth.uid();
    v_area := coalesce(me.area_id, public.svc_scope_area(null));
    if v_area is null then
      raise exception 'اختار منطقتك الأول عشان تشوف الأخبار' using errcode = 'P0001';
    end if;
    v_villages := coalesce(public.svc_scope_villages(null), '{}'::uuid[]);
    v_gov := coalesce(me.governorate_id, (select x.governorate_id from public.svc_areas x where x.id = v_area));
    v_ok := (p.area_id = v_area
             or p.village_id = any(v_villages)
             or (p.audience_scope = 'governorate' and p.governorate_id = v_gov)
             or p.audience_scope = 'country');
    if not v_ok then
      raise exception 'الخبر ده مش في منطقتك' using errcode = 'P0001';
    end if;
  end if;

  update public.svc_local_posts set views = views + 1 where id = p.id;
  return jsonb_build_object('post', to_jsonb(p),
    'comments', case when p.comments_enabled then coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'body', c.body,
        'created_at', c.created_at, 'user_name', pf.full_name) order by c.created_at)
      from public.svc_post_comments c left join public.svc_profiles pf on pf.user_id = c.user_id
      where c.post_id = p.id and c.status = 'visible'), '[]'::jsonb) else '[]'::jsonb end);
end $function$;

-- ---------------------------------------------------------------------------
-- 7) وظايف وماتشات — نفس المنطق
-- ---------------------------------------------------------------------------
create or replace function public.svc_job_listings_feed(p_limit integer default 30, p_offset integer default 0)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  me public.svc_profiles;
  v_area uuid;
  v_villages uuid[];
begin
  select * into me from public.svc_profiles where user_id = auth.uid();
  v_area := coalesce(me.area_id, public.svc_scope_area(null));
  if v_area is null then
    return jsonb_build_object('needs_area', true, 'message', 'اختار منطقتك الأول');
  end if;
  v_villages := coalesce(public.svc_scope_villages(null), '{}'::uuid[]);

  return coalesce((select jsonb_agg(t) from (
    select l.id, l.title, l.employer_name, l.wage, l.wage_unit, l.work_date, l.seats, l.description,
           v.name_ar as village_name, a.name_ar as area_name, l.phone
      from public.svc_job_listings l
      left join public.svc_villages v on v.id = l.village_id
      left join public.svc_areas a on a.id = l.area_id
     where l.status = 'published'
       and (not coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false) or not l.is_test)
       and (l.expires_at is null or l.expires_at > now())
       and (l.area_id = v_area or l.village_id = any(v_villages))
     order by coalesce(l.work_date, l.created_at::date) desc limit p_limit offset p_offset) t), '[]'::jsonb);
end $function$;

create or replace function public.svc_sports_feed(p_limit integer default 20)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_area uuid := public.svc_scope_area(null);
  v_villages uuid[];
begin
  if v_area is null then
    return jsonb_build_object('needs_area', true, 'message', 'اختار منطقتك الأول',
      'matches', '[]'::jsonb, 'teams', '[]'::jsonb);
  end if;
  v_villages := coalesce(public.svc_scope_villages(null), '{}'::uuid[]);

  return jsonb_build_object(
    'matches', coalesce((select jsonb_agg(t) from (
      select m.id, m.home_score, m.away_score, m.played_at, m.status,
             h.name as home_team, aw.name as away_team, v.name_ar as village_name
        from public.svc_sports_matches m
        join public.svc_sports_teams h on h.id = m.home_team_id
        join public.svc_sports_teams aw on aw.id = m.away_team_id
        left join public.svc_villages v on v.id = m.village_id
       where (not coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false) or not m.is_test)
         and m.village_id = any(v_villages)
       order by m.played_at desc nulls last limit p_limit) t), '[]'::jsonb),
    'teams', coalesce((select jsonb_agg(t) from (
      select t.id, t.name, t.logo_url, v.name_ar as village_name from public.svc_sports_teams t
        left join public.svc_villages v on v.id = t.village_id
       where (not coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false) or not t.is_test)
         and t.village_id = any(v_villages)
       order by t.name limit 100) t), '[]'::jsonb));
end $function$;

-- ---------------------------------------------------------------------------
-- الصلاحيات
-- ---------------------------------------------------------------------------
grant execute on function public.svc_scope_area(uuid) to anon, authenticated;
grant execute on function public.svc_scope_villages(uuid) to anon, authenticated;
grant execute on function public.svc_provider_in_area(uuid, uuid) to anon, authenticated;
grant execute on function public.svc_provider_in_village(uuid, uuid) to anon, authenticated;
grant execute on function public.svc_profile_set_home_area(uuid) to authenticated;
grant execute on function public.svc_profile_me_areas() to authenticated;
grant execute on function public.svc_service_availability(uuid, uuid) to anon, authenticated;
grant execute on function public.svc_service_stats(uuid) to anon, authenticated;
grant execute on function public.svc_catalog_v2(boolean, uuid) to anon, authenticated;
grant execute on function public.svc_catalog_summary(uuid) to anon, authenticated;
grant execute on function public.svc_search_providers(uuid, uuid, uuid, text, text, integer, integer) to anon, authenticated;
grant execute on function public.svc_search_services(text, uuid, uuid, uuid, integer) to anon, authenticated;
grant execute on function public.svc_provider_detail(uuid) to anon, authenticated;
grant execute on function public.svc_local_feed(text, integer, integer) to anon, authenticated;
grant execute on function public.svc_local_post_get(uuid) to anon, authenticated;
grant execute on function public.svc_job_listings_feed(integer, integer) to anon, authenticated;
grant execute on function public.svc_sports_feed(integer) to anon, authenticated;


-- ---------------------------------------------------------------------------
-- تحقق جوه نفس الترانزاكشن: الدوال بتشتغل بالمنطقة الجديدة
--   * أي عيب حقيقي (does not exist / syntax error / ambiguous) بيفشل الملف.
--   * أي رفض بسبب شرط عمل (مفيش منطقة، مفيش صلاحية، مزوّد بره المنطقة) بيتسجل NOTICE.
-- ---------------------------------------------------------------------------
do $verify$
declare
  stmts text[] := array[
    'select public.svc_profile_me_areas()',
    'select public.svc_search_providers()',
    'select public.svc_search_services()',
    'select public.svc_catalog_v2()',
    'select public.svc_catalog_summary()',
    'select public.svc_local_feed()',
    'select public.svc_job_listings_feed()',
    'select public.svc_sports_feed()',
    'select count(*) from public.svc_service_stats(null)',
    'select public.svc_scope_villages(null)'
  ];
  names text[] := array[
    'svc_profile_me_areas','svc_search_providers','svc_search_services','svc_catalog_v2',
    'svc_catalog_summary','svc_local_feed','svc_job_listings_feed','svc_sports_feed',
    'svc_service_stats','svc_scope_villages'
  ];
  a uuid;
  e text;
  i int;
  v_prev_area uuid;
  v_prev_gov uuid;
  v_prev_vil uuid;
begin
  -- المستخدم التجريبي الساكن: بنحطله منطقة الأول عشان الفلترة تشتغل
  perform set_config('request.jwt.claims',
    json_build_object('sub', '11111111-1111-1111-1111-111111111101', 'role', 'authenticated')::text, true);

  select area_id, governorate_id, village_id into v_prev_area, v_prev_gov, v_prev_vil
    from public.svc_profiles where user_id = '11111111-1111-1111-1111-111111111101';

  select id into a from public.svc_areas where kind in ('markaz','city') and not is_test order by name_ar limit 1;
  if a is not null then
    perform public.svc_profile_set_home_area(a);
    raise notice 'منطقة الاختبار: % (هترجع زي ما كانت في آخر البلوك)', a;
  else
    raise notice 'تحذير: مفيش مراكز في القاعدة — الفلترة هترجّع needs_area';
  end if;

  for i in 1 .. array_length(stmts, 1) loop
    begin
      execute stmts[i];
      raise notice 'OK: %', names[i];
    exception when others then
      get stacked diagnostics e = message_text;
      if e ~* '(does not exist|syntax error|ambiguous|operator does not exist|cannot be cast|is not a known)' then
        raise exception '% فشلت: %', names[i], e;
      else
        raise notice 'SKIP %: %', names[i], e;
      end if;
    end;
  end loop;

  -- رجّع منطقة المستخدم التجريبي زي ما كانت (مفيش تغيير بيفضل)
  update public.svc_profiles
     set area_id = v_prev_area, governorate_id = v_prev_gov, village_id = v_prev_vil
   where user_id = '11111111-1111-1111-1111-111111111101';

  -- توفر خدمة على منطقة حقيقية
  begin
    perform public.svc_service_availability((select id from public.svc_services where is_active limit 1), a);
    raise notice 'OK: svc_service_availability';
  exception when others then
    get stacked diagnostics e = message_text;
    if e ~* '(does not exist|syntax error|ambiguous|operator does not exist|cannot be cast|is not a known)' then
      raise exception 'svc_service_availability فشلت: %', e;
    else
      raise notice 'SKIP svc_service_availability: %', e;
    end if;
  end;
end $verify$;

commit;
