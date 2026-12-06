-- 015: كتالوج التصنيفات مع حالات التوفر
create or replace function public.svc_service_stats(p_village uuid default null)
returns table(service_id uuid, providers_total int, providers_area int)
language sql stable security definer set search_path to 'public','pg_temp' as $$
  select s.id,
         count(distinct p.id)::int as providers_total,
         count(distinct p.id) filter (
           where p_village is null
              or exists (select 1 from public.svc_provider_areas pa
                          where pa.provider_id = p.id and pa.village_id = p_village)
         )::int as providers_area
  from public.svc_services s
  left join public.svc_provider_services ps on ps.service_id = s.id and coalesce(ps.is_active, true)
  left join public.svc_providers p on p.id = ps.provider_id and p.verification_status = 'approved'
  group by s.id
$$;

create or replace function public.svc_catalog(p_village uuid default null)
returns jsonb language sql stable security definer set search_path to 'public','pg_temp' as $$
  with stats as (select * from public.svc_service_stats(p_village)),
  svc as (
    select s.id, coalesce(sc.parent_id, s.category_id) as category_id, s.name_ar, s.slug, s.is_active, s.needs_license, s.sort,
           coalesce(st.providers_total,0) total, coalesce(st.providers_area,0) area,
           case
             when not s.is_active then 'disabled'
             when coalesce(st.providers_area,0) > 0 then 'available'
             when s.needs_license and coalesce(st.providers_total,0) = 0 then 'needs_verified'
             when coalesce(st.providers_total,0) > 0 then 'other_areas'
             else 'no_provider'
           end as state
    from public.svc_services s
    left join public.svc_categories sc on sc.id = s.category_id
    left join stats st on st.service_id = s.id
  ),
  agg as (
    select svc.category_id, count(*) svc_count,
           count(*) filter (where svc.state = 'available') available_count,
           count(*) filter (where svc.state = 'no_provider') empty_count,
           coalesce(sum(svc.area),0) prov_area
    from svc group by 1
  ),
  ord as (
    select coalesce(c.parent_id, c.id) main_id, count(*) cnt
    from public.svc_orders o join public.svc_categories c on c.id = o.category_id
    where o.created_at > now() - interval '90 days'
      and (p_village is null or o.village_id = p_village)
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
    ) order by c.sort), '[]'::jsonb)
  from public.svc_categories c
  left join agg a on a.category_id = c.id
  left join ord o on o.main_id = c.id
  where c.parent_id is null and c.is_active
$$;

create or replace function public.svc_category(p_slug text, p_village uuid default null)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare c public.svc_categories; res jsonb;
begin
  select * into c from public.svc_categories where slug = p_slug;
  if c.id is null then raise exception 'القسم مش موجود' using errcode = 'P0001'; end if;
  select jsonb_build_object(
    'category', to_jsonb(c),
    'subcategories', coalesce((
      select jsonb_agg(jsonb_build_object('id', s.id, 'slug', s.slug, 'name_ar', s.name_ar,
        'status', s.status, 'services_count', (select count(*) from public.svc_services v where v.category_id = s.id and v.is_active))
        order by s.sort)
      from public.svc_categories s where s.parent_id = c.id and s.is_active), '[]'::jsonb),
    'services', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', v.id, 'slug', v.slug, 'name_ar', v.name_ar, 'category_id', v.category_id,
        'state', case
          when c.status = 'coming_soon' then 'soon'
          when not v.is_active then 'disabled'
          when coalesce(st.providers_area,0) > 0 then 'available'
          when v.needs_license and coalesce(st.providers_total,0) = 0 then 'needs_verified'
          when coalesce(st.providers_total,0) > 0 then 'other_areas'
          else 'no_provider' end,
        'providers_area', coalesce(st.providers_area,0),
        'providers_total', coalesce(st.providers_total,0)
      ) order by v.sort)
      from public.svc_services v
      left join public.svc_service_stats(p_village) st on st.service_id = v.id
      where (v.category_id = c.id
             or v.category_id in (select s2.id from public.svc_categories s2 where s2.parent_id = c.id))
        and v.is_active), '[]'::jsonb)
  ) into res;
  return res;
end $$;

create or replace function public.svc_popular_categories(p_village uuid default null, p_limit int default 8)
returns jsonb language sql stable security definer set search_path to 'public','pg_temp' as $$
  select coalesce(jsonb_agg(x.obj order by x.orders_count desc, x.providers_count desc, x.sort), '[]'::jsonb)
  from (
    select (c->>'sort')::int sort, (c->>'orders_count')::int orders_count, (c->>'providers_count')::int providers_count, c as obj
    from jsonb_array_elements(public.svc_catalog(p_village)) c
    where (c->>'status') = 'active'
    limit greatest(p_limit, 1)
  ) x
$$;

grant execute on function public.svc_service_stats(uuid) to authenticated, anon;
grant execute on function public.svc_catalog(uuid) to authenticated, anon;
grant execute on function public.svc_category(text, uuid) to authenticated, anon;
grant execute on function public.svc_popular_categories(uuid, int) to authenticated, anon;
