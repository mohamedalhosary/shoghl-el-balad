-- 099_list_shape_fix.sql — توحيد شكل الرد في دوال القوائم (عطل `_Map is not a subtype of List`)
--
-- المشكلة: 094 كانت بترجّع array في حالة النجاح وobject في حالة `needs_area`
-- (وكذلك `svc_my_place_suggestions` كانت بترجّع object لو المستخدم مش مسجل).
-- Flutter بيفشل في الحالتين لأنه بيفك الرد كـList.
--
-- القاعدة الجديدة (شكل واحد لكل دالة، في كل الحالات):
--   * الدالة اللي بترجّع **array** → array دايماً. من غير منطقة = `[]` فاضية.
--   * الدالة اللي بترجّع **object** → نفس المفاتيح دايماً. من غير منطقة = المفاتيح
--     فاضية + `needs_area: true`.
--   * التطبيق يعرف إن المستخدم من غير منطقة من `svc_profile_me_areas().needs_area`
--     (نداء واحد عند فتح الشاشة)، مش من شكل الرد.
--
-- مفيش أي تغيير في التوقيعات. آمن يتنفّذ أكتر من مرة. الترتيب: بعد 094.

begin;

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
    return '[]'::jsonb;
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
    return '[]'::jsonb;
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
    return '[]'::jsonb;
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
    return '[]'::jsonb;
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

create or replace function public.svc_my_place_suggestions(p_limit integer default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
begin
  -- الشكل ثابت: array دايماً. من غير تسجيل دخول = array فاضية (مش object)
  if uid is null then
    return '[]'::jsonb;
  end if;
  return coalesce((select jsonb_agg(t order by t.created_at desc) from (
    select s.id, s.kind, s.name, s.status, s.note, s.review_reason, s.created_at, s.reviewed_at,
           g.name_ar as governorate, a.name_ar as markaz,
           case when s.created_village_id is not null then s.created_village_id else s.created_area_id end as created_place_id,
           v.name_ar as created_village_name, ca.name_ar as created_area_name
      from public.svc_place_suggestions s
      left join public.svc_governorates g on g.id = s.governorate_id
      left join public.svc_areas a on a.id = s.markaz_id
      left join public.svc_villages v on v.id = s.created_village_id
      left join public.svc_areas ca on ca.id = s.created_area_id
     where s.user_id = uid
     order by s.created_at desc
     limit greatest(coalesce(p_limit, 50), 1)) t), '[]'::jsonb);
end $function$;

-- ---------------------------------------------------------------------------
-- تحقق: كل دالة بترجّع نفس النوع في الحالتين (مع منطقة / من غير منطقة)
-- ---------------------------------------------------------------------------
do $verify$
declare
  arr_fns text[] := array['svc_catalog_v2','svc_catalog_summary','svc_search_providers',
                           'svc_local_feed','svc_job_listings_feed','svc_my_place_suggestions'];
  obj_fns text[] := array['svc_search_services','svc_sports_feed'];
  r jsonb;
  i int;
  e text;
  v_prev uuid;
  v_prev_vil uuid;
  v_area uuid;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', '11111111-1111-1111-1111-111111111101', 'role', 'authenticated')::text, true);

  -- (أ) من غير منطقة: لازم array فاضية لكل دوال الـarray
  select area_id, village_id into v_prev, v_prev_vil from public.svc_profiles where user_id = '11111111-1111-1111-1111-111111111101';
  update public.svc_profiles set area_id = null, village_id = null
   where user_id = '11111111-1111-1111-1111-111111111101';

  for i in 1 .. array_length(arr_fns, 1) loop
    begin
      execute format('select public.%I()', arr_fns[i]) into r;
      if jsonb_typeof(r) is distinct from 'array' then
        raise exception '% رجّعت % من غير منطقة — لازم array', arr_fns[i], jsonb_typeof(r);
      end if;
      raise notice 'OK (من غير منطقة): % = array(%)', arr_fns[i], jsonb_array_length(r);
    exception when others then
      get stacked diagnostics e = message_text;
      raise exception '% فشلت: %', arr_fns[i], e;
    end;
  end loop;

  -- (ب) من غير منطقة: دوال الـobject بترجّع نفس المفاتيح + needs_area
  foreach e in array obj_fns loop
    execute format('select public.%I()', e) into r;
    if jsonb_typeof(r) is distinct from 'object' or not (r ? 'needs_area') then
      raise exception '% من غير منطقة لازم object فيه needs_area', e;
    end if;
    raise notice 'OK (من غير منطقة): % = object + needs_area', e;
  end loop;

  -- (ج) مع منطقة: array فيها صفوف أو فاضية، والنوع array برضه
  select id into v_area from public.svc_areas where kind in ('markaz','city') and not is_test order by name_ar limit 1;
  if v_area is not null then
    update public.svc_profiles set area_id = v_area where user_id = '11111111-1111-1111-1111-111111111101';
    for i in 1 .. array_length(arr_fns, 1) loop
      execute format('select public.%I()', arr_fns[i]) into r;
      if jsonb_typeof(r) is distinct from 'array' then
        raise exception '% رجّعت % مع منطقة — لازم array', arr_fns[i], jsonb_typeof(r);
      end if;
    end loop;
    raise notice 'OK (مع منطقة): كل دوال الـarray رجّعت array';
  end if;

  -- رجّع الحالة زي ما كانت
  update public.svc_profiles set area_id = v_prev, village_id = v_prev_vil
   where user_id = '11111111-1111-1111-1111-111111111101';
end $verify$;

commit;
