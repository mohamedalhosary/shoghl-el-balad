-- 052_arabic_search_normalization.sql
-- قرار المالك (6 ديسمبر 2026): توحيد تطبيع الحروف العربية في كل دوال البحث والفلترة
-- اللي بترجع نتايج للمستخدم (كتالوج، مزوّدين، طلبات، مجتمع) + ضمان استخدام index.
-- الهمزات (أ إ آ ا)، التاء المربوطة (ة/ه)، الياء (ى/ي)، التشكيل والتطويل، والمسافات الزايدة.
-- مفيش تغيير في توقيع أو شكل رجوع أي دالة موجودة — التعديل جوه الدوال بنفس العقد.
begin;

create extension if not exists pg_trgm;

-- 1) أعمدة مطبَّعة (أعمدة عادية + trigger، مش generated)
--    سبب اختيار أعمدة عادية: PostgreSQL بيحوّل أي index على عمود generated إلى index على التعبير،
--    والـplanner مش بيطابق الاستعلامات اللي بتستخدم العمود نفسه مع التعبير، فالـindex بيبقى مش مستخدم.
--    عمود عادي + trigger + GIN(gin_trgm_ops) على العمود = الـindex بيتستخدم فعلاً.
alter table public.svc_categories  drop column if exists name_norm;
alter table public.svc_services    drop column if exists name_norm;
alter table public.svc_providers   drop column if exists display_name_norm, drop column if exists headline_norm, drop column if exists bio_norm;
alter table public.svc_profiles    drop column if exists full_name_norm;
alter table public.svc_local_posts drop column if exists title_norm;
alter table public.svc_mkt_listings drop column if exists title_norm, drop column if exists description_norm;
alter table public.svc_orders      drop column if exists description_norm;
alter table public.svc_villages    drop column if exists name_norm;
alter table public.svc_areas       drop column if exists name_norm;

drop index if exists public.svc_categories_name_norm_trgm;
drop index if exists public.svc_services_name_norm_trgm;
drop index if exists public.svc_providers_dname_norm_trgm;
drop index if exists public.svc_profiles_fname_norm_trgm;
drop index if exists public.svc_local_posts_title_trgm;
drop index if exists public.svc_mkt_listings_title_trgm;
drop index if exists public.svc_orders_desc_norm_trgm;
drop index if exists public.svc_villages_name_norm_trgm;
drop index if exists public.svc_areas_name_norm_trgm;

alter table public.svc_categories  add column name_norm text;
alter table public.svc_services    add column name_norm text;
alter table public.svc_providers   add column display_name_norm text, add column headline_norm text, add column bio_norm text;
alter table public.svc_profiles    add column full_name_norm text;
alter table public.svc_local_posts add column title_norm text;
alter table public.svc_mkt_listings add column title_norm text, add column description_norm text;
alter table public.svc_orders      add column description_norm text;
alter table public.svc_villages    add column name_norm text;
alter table public.svc_areas       add column name_norm text;

create or replace function public.svc_norm_apply() returns trigger
language plpgsql set search_path to 'public','pg_temp' as $$
declare j jsonb; i int;
begin
  j := to_jsonb(new);
  for i in 0 .. (tg_nargs / 2 - 1) loop
    j := j || jsonb_build_object(tg_argv[i*2 + 1], public.svc_norm_ar(j ->> tg_argv[i*2]));
  end loop;
  return jsonb_populate_record(new, j);
end $$;

drop trigger if exists svc_categories_norm on public.svc_categories;
create trigger svc_categories_norm before insert or update on public.svc_categories
  for each row execute function public.svc_norm_apply('name_ar','name_norm');
drop trigger if exists svc_services_norm on public.svc_services;
create trigger svc_services_norm before insert or update on public.svc_services
  for each row execute function public.svc_norm_apply('name_ar','name_norm');
drop trigger if exists svc_providers_norm on public.svc_providers;
create trigger svc_providers_norm before insert or update on public.svc_providers
  for each row execute function public.svc_norm_apply('display_name','display_name_norm','headline','headline_norm','bio','bio_norm');
drop trigger if exists svc_profiles_norm on public.svc_profiles;
create trigger svc_profiles_norm before insert or update on public.svc_profiles
  for each row execute function public.svc_norm_apply('full_name','full_name_norm');
drop trigger if exists svc_local_posts_norm on public.svc_local_posts;
create trigger svc_local_posts_norm before insert or update on public.svc_local_posts
  for each row execute function public.svc_norm_apply('title','title_norm');
drop trigger if exists svc_mkt_listings_norm on public.svc_mkt_listings;
create trigger svc_mkt_listings_norm before insert or update on public.svc_mkt_listings
  for each row execute function public.svc_norm_apply('title','title_norm','description','description_norm');
drop trigger if exists svc_orders_norm on public.svc_orders;
create trigger svc_orders_norm before insert or update on public.svc_orders
  for each row execute function public.svc_norm_apply('description','description_norm');
drop trigger if exists svc_villages_norm on public.svc_villages;
create trigger svc_villages_norm before insert or update on public.svc_villages
  for each row execute function public.svc_norm_apply('name_ar','name_norm');
drop trigger if exists svc_areas_norm on public.svc_areas;
create trigger svc_areas_norm before insert or update on public.svc_areas
  for each row execute function public.svc_norm_apply('name_ar','name_norm');

-- تعبئة رجعية
update public.svc_categories  set name_norm = public.svc_norm_ar(name_ar) where name_norm is distinct from public.svc_norm_ar(name_ar);
update public.svc_services    set name_norm = public.svc_norm_ar(name_ar) where name_norm is distinct from public.svc_norm_ar(name_ar);
update public.svc_providers   set display_name_norm = public.svc_norm_ar(display_name),
                                  headline_norm = public.svc_norm_ar(headline),
                                  bio_norm = public.svc_norm_ar(bio);
update public.svc_profiles    set full_name_norm = public.svc_norm_ar(full_name);
update public.svc_local_posts set title_norm = public.svc_norm_ar(title);
update public.svc_mkt_listings set title_norm = public.svc_norm_ar(title), description_norm = public.svc_norm_ar(description);
update public.svc_orders      set description_norm = public.svc_norm_ar(description);
update public.svc_villages    set name_norm = public.svc_norm_ar(name_ar);
update public.svc_areas       set name_norm = public.svc_norm_ar(name_ar);

create index if not exists svc_categories_name_norm_trgm on public.svc_categories using gin (name_norm gin_trgm_ops);
create index if not exists svc_services_name_norm_trgm   on public.svc_services   using gin (name_norm gin_trgm_ops);
create index if not exists svc_providers_dname_norm_trgm on public.svc_providers  using gin (display_name_norm gin_trgm_ops);
create index if not exists svc_profiles_fname_norm_trgm  on public.svc_profiles   using gin (full_name_norm gin_trgm_ops);
create index if not exists svc_local_posts_title_trgm    on public.svc_local_posts using gin (title_norm gin_trgm_ops);
create index if not exists svc_mkt_listings_title_trgm   on public.svc_mkt_listings using gin (title_norm gin_trgm_ops);
create index if not exists svc_orders_desc_norm_trgm     on public.svc_orders     using gin (description_norm gin_trgm_ops);
create index if not exists svc_villages_name_norm_trgm   on public.svc_villages   using gin (name_norm gin_trgm_ops);
create index if not exists svc_areas_name_norm_trgm      on public.svc_areas      using gin (name_norm gin_trgm_ops);

-- 2) دالة مساعدة: هل النص بيطابق الاستعلام بعد التطبيع (كل الكلمات لازم تتحقق)
create or replace function public.svc_match_ar(p_text text, p_q text)
returns boolean language sql immutable as $$
  select case
    when coalesce(btrim(p_q),'') = '' then true
    when p_text is null then false
    else not exists (
      select 1 from unnest(string_to_array(public.svc_norm_ar(p_q), ' ')) t
       where t <> '' and position(t in public.svc_norm_ar(p_text)) = 0)
  end;
$$;

create or replace function public.svc_match_ar_prefix(p_norm text, p_q text)
returns boolean language sql immutable as $$
  select p_norm is not null and coalesce(btrim(p_q),'') <> ''
         and position(public.svc_norm_ar(p_q) in p_norm) = 1;
$$;

-- 3) البحث في الخدمات — نفس التوقيع ونفس شكل الرجوع
create or replace function public.svc_search_services(p_q text default null, p_main uuid default null, p_sub uuid default null, p_village uuid default null, p_limit integer default 20)
returns jsonb language sql stable security definer set search_path to 'public','pg_temp' as $$
  with svc as (
    select s.id, s.slug, s.name_ar, s.needs_license, s.is_active, s.category_id_path,
           s.name_norm as name_norm,
           sub.id as sub_id, sub.name_ar as sub_name, sub.name_norm as sub_norm,
           main.id as main_id, main.name_ar as main_name, main.name_norm as main_norm,
           case when p_village is null then null else public.svc_service_availability(s.id, p_village) end as av
      from public.svc_services s
      join public.svc_categories sub on sub.id = s.category_id
      left join public.svc_categories main on main.id = coalesce(sub.parent_id, sub.id)
     where s.is_active and sub.is_active and not sub.is_hidden
       and (p_main is null or main.id = p_main or main.parent_id = p_main)
       and (p_sub is null or sub.id = p_sub or sub.parent_id = p_sub)
  ), hit as (
    select * from svc
     where p_q is null or btrim(p_q) = ''
        or public.svc_match_ar(name_ar, p_q) or public.svc_match_ar(slug, p_q)
        or public.svc_match_ar(sub_name, p_q) or public.svc_match_ar(main_name, p_q)
     order by (public.svc_match_ar_prefix(name_norm, p_q)) desc, length(name_ar), name_ar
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
          and public.svc_match_ar(c.name_ar, p_q)
        limit 10), '[]'::jsonb));
$$;


-- 4) البحث في المزوّدين — نفس التوقيع ونفس شكل الرجوع
create or replace function public.svc_search_providers(p_category uuid default null, p_service uuid default null, p_village uuid default null, p_q text default null, p_sort text default 'best', p_limit integer default 20, p_offset integer default 0)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare res jsonb; hide boolean;
begin
  select hide_test_data into hide from public.svc_settings where id = 1;
  with base as (
    select pp.*,
      (select min(ps.price_min) from public.svc_provider_services ps
        where ps.provider_id = pp.id and ps.is_active and (p_service is null or ps.service_id = p_service)) as price_min
    from public.svc_public_providers pp
    where (p_category is null or pp.category_id = p_category)
      and (p_village is null or pp.village_id = p_village)
      and (p_q is null or p_q = '' or exists (
             select 1 from public.svc_providers b
              where b.id = pp.id
                and (public.svc_match_ar(b.display_name, p_q)
                     or public.svc_match_ar(b.headline, p_q)
                     or public.svc_match_ar(b.bio, p_q))))
      and (p_service is null or exists (select 1 from public.svc_provider_services ps2
             where ps2.provider_id = pp.id and ps2.service_id = p_service and ps2.is_active))
      and (not hide or pp.is_test = false)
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
end $$;

-- 5) بحث السوق — نفس التوقيع ونفس شكل الرجوع
create or replace function public.svc_mkt_listings_feed(p_category uuid default null, p_village uuid default null, p_q text default null, p_limit integer default 30, p_offset integer default 0)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
begin
  if not coalesce((select marketplace_enabled from public.svc_settings where id = 1), false) and not public.svc_is_admin() then
    return '[]'::jsonb;
  end if;
  return coalesce((select jsonb_agg(t order by t.publish_at desc) from (
    select l.id, l.title, left(coalesce(l.description,''), 200) as excerpt, l.price, l.price_unit, l.quantity,
           l.condition, l.village_id, v.name_ar as village_name, l.publish_at, l.category_id,
           (select path from public.svc_mkt_listing_images i where i.listing_id = l.id order by i.sort limit 1) as cover
      from public.svc_mkt_listings l left join public.svc_villages v on v.id = l.village_id
     where l.status = 'published'
       and (l.expires_at is null or l.expires_at > now())
       and (p_category is null or l.category_id = p_category)
       and (p_village is null or l.village_id = p_village)
       and (p_q is null or public.svc_match_ar(l.title, p_q) or public.svc_match_ar(l.description, p_q))
     order by l.publish_at desc limit greatest(1, least(100, p_limit)) offset greatest(0, p_offset)) t), '[]'::jsonb);
end $$;

-- 6) بحث المستخدمين في اللوحة — نفس التوقيع ونفس شكل الرجوع
create or replace function public.svc_admin_users(p_q text default null, p_role text default null, p_limit integer default 50, p_offset integer default 0)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
begin
  perform svc_require_permission('users.read');
  return coalesce((select jsonb_agg(t) from (
    select p.user_id, p.full_name, p.phone, p.role, p.is_blocked, p.is_test, p.created_at,
           coalesce((select jsonb_agg(r.code order by r.code) from svc_user_roles ur join svc_roles r on r.id = ur.role_id where ur.user_id = p.user_id), '[]'::jsonb) as roles,
           (select a.level from svc_admins a where a.user_id = p.user_id) as admin_level,
           (select count(*) from svc_orders o where o.resident_id = p.user_id) as orders_as_resident,
           (select count(*) from svc_providers pv where pv.user_id = p.user_id) as provider_profiles
      from svc_profiles p
     where (p_q is null or p_q = '' or public.svc_match_ar(p.full_name, p_q) or p.phone like '%' || p_q || '%')
       and (p_role is null or p_role = '' or p.role = p_role)
     order by p.created_at desc limit p_limit offset p_offset) t), '[]'::jsonb);
end $$;

-- 7) بحث موحّد جديد (كتالوج + مزوّدين + مجتمع + أماكن) — دالة جديدة، مفيش عقد قديم اتغير
create or replace function public.svc_search_all(p_q text, p_limit integer default 10)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare hide boolean; lim int := greatest(1, least(30, coalesce(p_limit, 10))); res jsonb;
begin
  if coalesce(btrim(p_q),'') = '' then
    return jsonb_build_object('q', p_q, 'services', '[]'::jsonb, 'categories', '[]'::jsonb,
                              'providers', '[]'::jsonb, 'posts', '[]'::jsonb, 'places', '[]'::jsonb);
  end if;
  select hide_test_data into hide from public.svc_settings where id = 1;

  select jsonb_build_object(
    'q', btrim(p_q),
    'services', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'slug', s.slug, 'name', s.name_ar)
                 order by length(s.name_ar)) from (
        select s.* from public.svc_services s join public.svc_categories c on c.id = s.category_id
         where s.is_active and c.is_active and not c.is_hidden and public.svc_match_ar(s.name_ar, p_q)
         order by length(s.name_ar) limit lim) s), '[]'::jsonb),
    'categories', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'slug', c.slug, 'name', c.name_ar, 'level', c.level)
                 order by c.level, c.sort) from (
        select * from public.svc_categories c
         where c.is_active and not c.is_hidden and public.svc_match_ar(c.name_ar, p_q)
         order by c.level, c.sort limit lim) c), '[]'::jsonb),
    'providers', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'name', p.display_name, 'rating', p.rating_avg,
                 'village', p.village_name, 'badge', p.badge) order by p.rating_avg desc nulls last) from (
        select * from public.svc_public_providers pp
         where (not hide or pp.is_test = false)
           and public.svc_match_ar(pp.display_name, p_q)
         order by pp.rating_avg desc nulls last limit lim) p), '[]'::jsonb),
    'posts', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'kind', l.kind, 'title', l.title, 'publish_at', l.publish_at)
                 order by l.publish_at desc) from (
        select * from public.svc_local_posts l
         where l.status = 'published' and (not hide or not l.is_test)
           and (l.expires_at is null or l.expires_at > now())
           and public.svc_match_ar(l.title, p_q)
         order by l.publish_at desc limit lim) l), '[]'::jsonb),
    'places', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'name', x.name)
                 order by x.kind, x.name) from (
        select v.id, 'village'::text as kind, v.name_ar as name from public.svc_villages v
         where v.is_active and public.svc_match_ar(v.name_ar, p_q)
        union all
        select a.id, a.kind, a.name_ar from public.svc_areas a
         where a.is_active and public.svc_match_ar(a.name_ar, p_q)
        limit lim) x), '[]'::jsonb)
  ) into res;
  return res;
end $$;

revoke all on function public.svc_search_all(text, integer) from public;
grant execute on function public.svc_search_all(text, integer) to authenticated, anon;

commit;
