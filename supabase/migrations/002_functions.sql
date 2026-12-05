-- =====================================================================
-- 002_functions.sql — الدوال الآمنة (كل الكتابة من هنا)
-- كل الدوال SECURITY DEFINER وبتبدأ بـ svc_. مفيش كتابة مباشرة من العميل.
-- =====================================================================

-- ---------- أدوات مساعدة ----------
create or replace function public.svc_is_admin() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.svc_admins a where a.user_id = auth.uid());
$$;

create or replace function public.svc_admin_level() returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select level from public.svc_admins where user_id = auth.uid();
$$;

create or replace function public.svc_setting() returns public.svc_settings
language sql stable security definer set search_path = public, pg_temp as $$
  select * from public.svc_settings where id = 1;
$$;

create or replace function public.svc_my_provider_id() returns uuid
language sql stable security definer set search_path = public, pg_temp as $$
  select id from public.svc_providers where user_id = auth.uid();
$$;

create or replace function public.svc_wallet_ensure(p_user uuid) returns public.svc_wallets
language plpgsql security definer set search_path = public, pg_temp as $$
declare w public.svc_wallets;
begin
  insert into public.svc_wallets(user_id) values (p_user) on conflict (user_id) do nothing;
  select * into w from public.svc_wallets where user_id = p_user for update;
  return w;
end $$;

-- تسجيل حركة في سجل المحفظة
create or replace function public.svc_ledger_add(
  p_user uuid, p_kind text, p_amount numeric, p_order uuid default null,
  p_ref uuid default null, p_note text default null, p_by uuid default null, p_test boolean default false)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare w public.svc_wallets;
begin
  select * into w from public.svc_wallets where user_id = p_user;
  insert into public.svc_wallet_ledger(user_id, kind, amount, available_after, held_after, order_id, ref_id, note, created_by, is_test)
  values (p_user, p_kind, p_amount, coalesce(w.available,0), coalesce(w.held,0), p_order, p_ref, p_note, p_by, p_test);
end $$;

-- حجز مبلغ (ضمان)
create or replace function public.svc_hold_funds(p_user uuid, p_amount numeric, p_order uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare w public.svc_wallets;
begin
  if p_amount is null or p_amount <= 0 then return; end if;
  w := public.svc_wallet_ensure(p_user);
  if w.available < p_amount then
    raise exception 'رصيد المحفظة مش كافي. اشحن محفظتك الأول.' using errcode = 'P0001';
  end if;
  update public.svc_wallets
     set available = available - p_amount, held = held + p_amount, updated_at = now()
   where user_id = p_user returning * into w;
  perform public.svc_ledger_add(p_user, 'hold', -p_amount, p_order, null, 'حجز ضمان الطلب');
end $$;

-- فك الحجز (استرداد)
create or replace function public.svc_release_to_available(p_user uuid, p_amount numeric, p_order uuid, p_kind text, p_note text)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if p_amount is null or p_amount <= 0 then return; end if;
  update public.svc_wallets
     set held = greatest(held - p_amount, 0), available = available + p_amount, updated_at = now()
   where user_id = p_user;
  perform public.svc_ledger_add(p_user, p_kind, p_amount, p_order, null, p_note);
end $$;

-- تسجيل حدث انضباط + تحديث النقاط
create or replace function public.svc_discipline(p_provider uuid, p_event text, p_points int, p_order uuid default null, p_note text default null, p_by uuid default null)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if p_provider is null then return; end if;
  insert into public.svc_discipline_events(provider_id, event, points, order_id, note, created_by)
  values (p_provider, p_event, p_points, p_order, p_note, p_by);
  update public.svc_providers
     set discipline_points = greatest(0, least(150, discipline_points + p_points)), updated_at = now()
   where id = p_provider;
end $$;

create or replace function public.svc_order_code() returns text
language sql volatile as $$
  select 'QRK-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 5));
$$;

-- =====================================================================
-- الملف الشخصي والحساب
-- =====================================================================
create or replace function public.svc_ensure_profile(p_name text default null, p_phone text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); p public.svc_profiles;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  insert into public.svc_profiles(user_id, full_name, phone)
  values (uid, coalesce(p_name, ''), p_phone)
  on conflict (user_id) do update
    set full_name = case when coalesce(p_name,'') <> '' then p_name else public.svc_profiles.full_name end,
        phone     = coalesce(p_phone, public.svc_profiles.phone),
        updated_at = now();
  select * into p from public.svc_profiles where user_id = uid;
  return to_jsonb(p);
end $$;

create or replace function public.svc_me()
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); p public.svc_profiles; w public.svc_wallets; pr public.svc_providers; s public.svc_settings;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select * into p from public.svc_profiles where user_id = uid;
  w := public.svc_wallet_ensure(uid);
  select * into pr from public.svc_providers where user_id = uid;
  s := public.svc_setting();
  return jsonb_build_object(
    'profile', to_jsonb(p),
    'wallet', jsonb_build_object('available', w.available, 'held', w.held),
    'provider', case when pr.id is null then null else to_jsonb(pr) end,
    'is_admin', public.svc_is_admin(),
    'admin_level', public.svc_admin_level(),
    'settings', jsonb_build_object(
       'commission_rate', s.commission_rate, 'min_topup', s.min_topup, 'min_payout', s.min_payout,
       'provider_response_min', s.provider_response_min, 'max_quote_targets', s.max_quote_targets,
       'max_counters', s.max_counters, 'app_wallet_number', s.app_wallet_number,
       'app_instapay', s.app_instapay, 'support_phone', s.support_phone)
  );
end $$;

create or replace function public.svc_set_place(p_governorate uuid default null, p_area uuid default null, p_village uuid default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  update public.svc_profiles
     set governorate_id = coalesce(p_governorate, governorate_id),
         area_id = coalesce(p_area, area_id),
         village_id = coalesce(p_village, village_id),
         updated_at = now()
   where user_id = uid;
  return (select to_jsonb(x) from public.svc_profiles x where user_id = uid);
end $$;

-- =====================================================================
-- الكتالوج والبحث
-- =====================================================================
create or replace function public.svc_places()
returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'governorates', coalesce((select jsonb_agg(jsonb_build_object('id',g.id,'name',g.name_ar,'slug',g.slug) order by g.sort, g.name_ar)
                              from public.svc_governorates g where g.is_active), '[]'::jsonb),
    'areas', coalesce((select jsonb_agg(jsonb_build_object('id',a.id,'governorate_id',a.governorate_id,'kind',a.kind,
                              'name',a.name_ar,'is_open',a.is_open) order by a.sort, a.name_ar)
                       from public.svc_areas a where a.is_active), '[]'::jsonb),
    'villages', coalesce((select jsonb_agg(jsonb_build_object('id',v.id,'area_id',v.area_id,'name',v.name_ar,
                              'is_open',v.is_open,'lat',v.lat,'lng',v.lng) order by v.sort, v.name_ar)
                          from public.svc_villages v where v.is_active), '[]'::jsonb)
  );
$$;

create or replace function public.svc_catalog()
returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(jsonb_agg(cat order by ord), '[]'::jsonb) from (
    select jsonb_build_object(
      'id', c.id, 'slug', c.slug, 'name', c.name_ar, 'icon', c.icon, 'color', c.color, 'sort', c.sort,
      'services', coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'slug',s.slug,'name',s.name_ar,
                     'icon',s.icon,'needs_license',s.needs_license) order by s.sort, s.name_ar)
                 from public.svc_services s where s.category_id = c.id and s.is_active), '[]'::jsonb),
      'provider_count', (select count(*) from public.svc_providers p
                          where p.category_id = c.id and p.verification_status = 'approved'
                            and (not (select hide_test_data from public.svc_settings where id=1) or p.is_test = false))
    ) as cat, c.sort as ord
    from public.svc_categories c where c.is_active
  ) t;
$$;

create or replace function public.svc_search_providers(
  p_category uuid default null, p_service uuid default null, p_village uuid default null,
  p_q text default null, p_sort text default 'best', p_limit int default 20, p_offset int default 0)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare res jsonb; hide boolean;
begin
  select hide_test_data into hide from public.svc_settings where id = 1;
  with base as (
    select pp.*,
      (select min(ps.price_min) from public.svc_provider_services ps
        where ps.provider_id = pp.id and ps.is_active
          and (p_service is null or ps.service_id = p_service)) as price_min,
      (select min(ps.price_max) from public.svc_provider_services ps
        where ps.provider_id = pp.id and ps.is_active
          and (p_service is null or ps.service_id = p_service)) as price_max
    from public.svc_public_providers pp
    where (p_category is null or pp.category_id = p_category)
      and (p_village is null or pp.village_id = p_village)
      and (p_q is null or p_q = '' or pp.display_name ilike '%'||p_q||'%'
           or coalesce(pp.headline,'') ilike '%'||p_q||'%' or coalesce(pp.bio,'') ilike '%'||p_q||'%')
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

create or replace function public.svc_provider_detail(p_provider uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare res jsonb; uid uuid := auth.uid(); agreed boolean;
begin
  select exists (
    select 1 from public.svc_orders o
     where o.resident_id = uid and o.provider_id = p_provider
       and o.status in ('agreed','on_way','arrived','started','provider_done','completed')
  ) into agreed;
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
end $$;

create or replace function public.svc_fair_price(p_service uuid, p_area uuid)
returns jsonb language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(
    (select jsonb_build_object('ok', true, 'p05', f.p05, 'p50', f.p50, 'p95', f.p95,
             'sample_count', f.sample_count, 'updated_at', f.updated_at)
       from public.svc_fair_prices f
      where f.service_id = p_service and f.area_id = p_area and f.sample_count >= 20),
    jsonb_build_object('ok', false, 'message', 'لسه مفيش بيانات كفاية في منطقتك'));
$$;

-- =====================================================================
-- تسجيل المزوّد وتوثيقه
-- =====================================================================
create or replace function public.svc_register_provider(
  p_category uuid, p_headline text, p_years int default 0, p_bio text default null,
  p_service_ids uuid[] default '{}', p_village_ids uuid[] default '{}',
  p_display_name text default null, p_phone text default null, p_travel_fee numeric default 0)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); pid uuid; sids uuid[]; vids uuid[]; p public.svc_profiles;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select * into p from public.svc_profiles where user_id = uid;
  if p.user_id is null then raise exception 'اعمل حساب الأول' using errcode = 'P0001'; end if;
  select id into pid from public.svc_providers where user_id = uid;
  if pid is null then
    insert into public.svc_providers(user_id, display_name, category_id, headline, bio, years_experience,
             phone, travel_fee, village_id, area_id, governorate_id, verification_status)
    values (uid, coalesce(nullif(p_display_name,''), p.full_name, 'مزّود'), p_category, p_headline, p_bio, coalesce(p_years,0),
             coalesce(p_phone, p.phone), coalesce(p_travel_fee,0), p.village_id, p.area_id, p.governorate_id, 'pending')
    returning id into pid;
  else
    update public.svc_providers
       set category_id = p_category, headline = p_headline, bio = p_bio,
           years_experience = coalesce(p_years, years_experience),
           display_name = coalesce(nullif(p_display_name,''), display_name),
           phone = coalesce(p_phone, phone), travel_fee = coalesce(p_travel_fee, travel_fee),
           verification_status = case when verification_status = 'approved' then 'approved' else 'pending' end,
           updated_at = now()
     where id = pid;
  end if;
  select coalesce(array_agg(x), '{}') into sids from unnest(coalesce(p_service_ids, '{}')) x
    where exists (select 1 from public.svc_services s where s.id = x);
  delete from public.svc_provider_services where provider_id = pid and (p_service_ids is not null);
  insert into public.svc_provider_services(provider_id, service_id)
  select pid, x from unnest(sids) x on conflict do nothing;
  select coalesce(array_agg(x), '{}') into vids from unnest(coalesce(p_village_ids, '{}')) x
    where exists (select 1 from public.svc_villages v where v.id = x);
  if array_length(vids,1) is not null then
    insert into public.svc_provider_areas(provider_id, village_id)
    select pid, x from unnest(vids) x on conflict do nothing;
  end if;
  update public.svc_profiles set role = case when role = 'admin' then 'admin' else 'provider' end, updated_at = now()
   where user_id = uid;
  return (select to_jsonb(x) from public.svc_providers x where id = pid);
end $$;

create or replace function public.svc_provider_doc_add(p_kind text, p_path text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare pid uuid := public.svc_my_provider_id(); d public.svc_provider_docs;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  if p_kind not in ('id_front','id_back','selfie','reference','license') then
    raise exception 'نوع المستند غير معروف' using errcode = 'P0001';
  end if;
  insert into public.svc_provider_docs(provider_id, kind, file_path) values (pid, p_kind, p_path) returning * into d;
  update public.svc_providers set verification_status = 'pending', updated_at = now()
   where id = pid and verification_status in ('draft','rejected');
  return to_jsonb(d);
end $$;

create or replace function public.svc_provider_set_availability(p_hours jsonb default null, p_travel_fee numeric default null, p_available boolean default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare pid uuid := public.svc_my_provider_id(); h jsonb;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  if p_hours is not null then
    delete from public.svc_provider_hours where provider_id = pid;
    for h in select * from jsonb_array_elements(p_hours) loop
      insert into public.svc_provider_hours(provider_id, weekday, from_time, to_time, is_off)
      values (pid, (h->>'weekday')::int, nullif(h->>'from','')::time, nullif(h->>'to','')::time,
              coalesce((h->>'is_off')::boolean, false))
      on conflict (provider_id, weekday) do update set from_time = excluded.from_time, to_time = excluded.to_time, is_off = excluded.is_off;
    end loop;
  end if;
  update public.svc_providers
     set travel_fee = coalesce(p_travel_fee, travel_fee),
         is_available = coalesce(p_available, is_available), updated_at = now()
   where id = pid;
  return (select to_jsonb(x) from public.svc_providers x where id = pid);
end $$;

-- =====================================================================
-- الطلبات
-- =====================================================================
create or replace function public.svc_create_order(
  p_service uuid, p_description text, p_village uuid default null, p_address text default null,
  p_lat numeric default null, p_lng numeric default null, p_scheduled timestamptz default null,
  p_targets uuid[] default '{}', p_estimate numeric default null, p_mode text default 'quotes',
  p_photos jsonb default '[]')
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  uid uuid := auth.uid(); s public.svc_settings; cat uuid; o public.svc_orders; n int; tgt uuid; vid uuid;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  s := public.svc_setting();
  select category_id into cat from public.svc_services where id = p_service and is_active;
  if cat is null then raise exception 'الخدمة مش موجودة' using errcode = 'P0001'; end if;
  if coalesce(p_mode,'quotes') not in ('direct','quotes') then raise exception 'نوع الطلب غير معروف' using errcode = 'P0001'; end if;
  vid := coalesce(p_village, (select village_id from public.svc_profiles where user_id = uid));
  n := coalesce(array_length(p_targets, 1), 0);
  if p_mode = 'direct' and n <> 1 then raise exception 'اختار مزّود واحد للطلب المباشر' using errcode = 'P0001'; end if;
  if p_mode = 'quotes' and n > s.max_quote_targets then
    raise exception 'أقصى عدد مزّودين للعرض %', s.max_quote_targets using errcode = 'P0001';
  end if;

  insert into public.svc_orders(code, resident_id, service_id, category_id, village_id, description, photos,
         address_text, lat, lng, scheduled_at, mode, status, estimate_max, response_deadline)
  values (public.svc_order_code(), uid, p_service, cat, vid, coalesce(p_description,''), coalesce(p_photos,'[]'::jsonb),
          p_address, p_lat, p_lng, p_scheduled, coalesce(p_mode,'quotes'), 'sent', p_estimate,
          now() + make_interval(mins => s.provider_response_min))
  returning * into o;

  foreach tgt in array coalesce(p_targets, '{}') loop
    insert into public.svc_order_targets(order_id, provider_id)
    select o.id, tgt where exists (select 1 from public.svc_providers p
       where p.id = tgt and p.verification_status = 'approved');
  end loop;

  if p_mode = 'direct' then
    if p_estimate is null or p_estimate <= 0 then
      raise exception 'اكتب الحد الأعلى لتقدير السعر' using errcode = 'P0001';
    end if;
    perform public.svc_hold_funds(uid, p_estimate, o.id);
    insert into public.svc_escrow_holds(order_id, resident_id, provider_id, amount, status)
    values (o.id, uid, p_targets[1], p_estimate, 'held');
    insert into public.svc_quote_events(order_id, actor, actor_id, kind, price, body)
    values (o.id, 'resident', uid, 'offer', p_estimate, 'طلب مباشر');
  else
    insert into public.svc_quote_events(order_id, actor, actor_id, kind, body)
    values (o.id, 'resident', uid, 'offer', 'طلب عروض سعر');
  end if;
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $$;

create or replace function public.svc_my_orders(p_role text default 'resident', p_limit int default 30)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); pid uuid; res jsonb;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  pid := public.svc_my_provider_id();
  select coalesce(jsonb_agg(x order by x.created_at desc), '[]'::jsonb) into res from (
    select o.id, o.code, o.status, o.mode, o.description, o.address_text, o.scheduled_at,
           o.agreed_price, o.final_price, o.estimate_max, o.created_at, o.is_test,
           c.name_ar as category_name, s.name_ar as service_name,
           pr.display_name as provider_name, pr.id as provider_id,
           rr.full_name as resident_name,
           (select count(*) from public.svc_quotes q where q.order_id = o.id and q.status in ('sent','countered')) as quotes_count,
           (select r.stars from public.svc_reviews r where r.order_id = o.id) as my_review_stars
    from public.svc_orders o
    join public.svc_categories c on c.id = o.category_id
    join public.svc_services s on s.id = o.service_id
    left join public.svc_providers pr on pr.id = o.provider_id
    left join public.svc_profiles rr on rr.user_id = o.resident_id
    where (p_role = 'provider'
             and (o.provider_id = pid
                  or exists (select 1 from public.svc_order_targets t where t.order_id = o.id and t.provider_id = pid)))
       or (p_role <> 'provider' and o.resident_id = uid)
    order by o.created_at desc
    limit greatest(1, least(100, p_limit))
  ) x;
  return res;
end $$;

create or replace function public.svc_order_detail(p_order uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); o public.svc_orders; pid uuid; pr public.svc_providers; rr public.svc_profiles;
        reveal boolean; res jsonb;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  pid := public.svc_my_provider_id();
  if not (o.resident_id = uid or (pid is not null and (o.provider_id = pid
          or exists (select 1 from public.svc_order_targets t where t.order_id = o.id and t.provider_id = pid)))
          or public.svc_is_admin()) then
    raise exception 'مالكش صلاحية على الطلب ده' using errcode = 'P0001';
  end if;
  select * into pr from public.svc_providers where id = o.provider_id;
  select * into rr from public.svc_profiles where user_id = o.resident_id;
  reveal := o.status in ('agreed','on_way','arrived','started','provider_done','completed');
  select jsonb_build_object(
    'order', to_jsonb(o),
    'category', (select name_ar from public.svc_categories where id = o.category_id),
    'service', (select name_ar from public.svc_services where id = o.service_id),
    'village', (select name_ar from public.svc_villages where id = o.village_id),
    'resident', jsonb_build_object('name', rr.full_name,
        'phone', case when reveal then rr.phone else null end),
    'provider', case when pr.id is null then null else jsonb_build_object(
        'id', pr.id, 'name', pr.display_name, 'headline', pr.headline, 'rating_avg', pr.rating_avg,
        'rating_count', pr.rating_count, 'discipline_points', pr.discipline_points,
        'phone', case when reveal then pr.phone else null end) end,
    'quotes', coalesce((select jsonb_agg(jsonb_build_object('id',q.id,'provider_id',q.provider_id,
        'provider_name',(select display_name from public.svc_providers where id = q.provider_id),
        'rating_avg',(select rating_avg from public.svc_providers where id = q.provider_id),
        'discipline_points',(select discipline_points from public.svc_providers where id = q.provider_id),
        'price',q.price,'note',q.note,'eta_minutes',q.eta_minutes,'status',q.status,'created_at',q.created_at)
        order by q.price) from public.svc_quotes q where q.order_id = o.id), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object('id',e.id,'actor',e.actor,'kind',e.kind,
        'price',e.price,'body',e.body,'created_at',e.created_at) order by e.created_at)
        from public.svc_quote_events e where e.order_id = o.id), '[]'::jsonb),
    'messages', coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'sender_id',m.sender_id,
        'role',m.sender_role,'body',m.body,'kind',m.kind,'created_at',m.created_at) order by m.created_at)
        from public.svc_messages m where m.order_id = o.id), '[]'::jsonb),
    'escrow', (select jsonb_build_object('amount',h.amount,'status',h.status,'held_at',h.held_at)
        from public.svc_escrow_holds h where h.order_id = o.id),
    'review', (select jsonb_build_object('id',r.id,'stars',r.stars,'tags',r.tags,'comment',r.comment,
        'reply',r.provider_reply,'created_at',r.created_at) from public.svc_reviews r where r.order_id = o.id),
    'dispute', (select jsonb_build_object('id',d.id,'status',d.status,'reason',d.reason,'decision',d.decision)
        from public.svc_disputes d where d.order_id = o.id order by d.created_at desc limit 1),
    'fair_price', public.svc_fair_price(o.service_id, (select area_id from public.svc_villages where id = o.village_id)),
    'counters_used', (select count(*) from public.svc_quote_events e where e.order_id = o.id and e.kind = 'counter' and e.actor = 'resident')
  ) into res;
  return res;
end $$;

-- =====================================================================
-- العروض والتفاوض
-- =====================================================================
create or replace function public.svc_submit_quote(p_order uuid, p_price numeric, p_note text default null, p_eta int default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare pid uuid := public.svc_my_provider_id(); o public.svc_orders; q public.svc_quotes;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  if p_price is null or p_price <= 0 then raise exception 'اكتب سعر صحيح' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.status not in ('sent','quoted') then raise exception 'الطلب مابقاش بياخد عروض' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.svc_order_targets t where t.order_id = o.id and t.provider_id = pid) then
    raise exception 'الطلب ده مش موجه لك' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.svc_quotes q2 where q2.order_id = o.id and q2.provider_id = pid and q2.status in ('sent','countered')) then
    raise exception 'عندك عرض قايم بالفعل. عدّله أو استنى.' using errcode = 'P0001';
  end if;
  insert into public.svc_quotes(order_id, provider_id, price, note, eta_minutes, expires_at)
  values (o.id, pid, p_price, p_note, p_eta, now() + interval '24 hours') returning * into q;
  update public.svc_order_targets set status = 'quoted', responded_at = now()
   where order_id = o.id and provider_id = pid;
  update public.svc_orders set status = 'quoted', updated_at = now() where id = o.id and status = 'sent';
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (o.id, q.id, 'provider', auth.uid(), 'offer', p_price, p_note);
  return to_jsonb(q);
end $$;

create or replace function public.svc_counter_offer(p_quote uuid, p_price numeric, p_body text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); q public.svc_quotes; o public.svc_orders; s public.svc_settings; used int;
begin
  s := public.svc_setting();
  select * into q from public.svc_quotes where id = p_quote for update;
  if q.id is null then raise exception 'العرض مش موجود' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = q.order_id for update;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status not in ('sent','quoted') then raise exception 'الطلب مابقاش في مرحلة التفاوض' using errcode = 'P0001'; end if;
  if p_price is null or p_price <= 0 then raise exception 'اكتب سعر صحيح' using errcode = 'P0001'; end if;
  select count(*) into used from public.svc_quote_events e
   where e.order_id = o.id and e.kind = 'counter' and e.actor = 'resident';
  if used >= s.max_counters then
    raise exception 'وصلت للحد الأقصى للتفاوض (%) في الطلب ده', s.max_counters using errcode = 'P0001';
  end if;
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (o.id, q.id, 'resident', uid, 'counter', p_price, p_body);
  update public.svc_quotes set status = 'countered', updated_at = now() where id = q.id;
  return jsonb_build_object('ok', true, 'counters_used', used + 1, 'max', s.max_counters);
end $$;

-- المزوّد يرد على عرض العميل: accept / reject / counter
create or replace function public.svc_respond_counter(p_quote uuid, p_action text, p_price numeric default null, p_body text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare pid uuid := public.svc_my_provider_id(); q public.svc_quotes; o public.svc_orders; newprice numeric;
begin
  select * into q from public.svc_quotes where id = p_quote for update;
  if q.id is null then raise exception 'العرض مش موجود' using errcode = 'P0001'; end if;
  if q.provider_id <> pid then raise exception 'مالكش صلاحية على العرض ده' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = q.order_id for update;
  if o.status not in ('sent','quoted') then raise exception 'الطلب مابقاش في مرحلة التفاوض' using errcode = 'P0001'; end if;
  if p_action = 'reject' then
    update public.svc_quotes set status = 'rejected', updated_at = now() where id = q.id;
    insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, body)
    values (o.id, q.id, 'provider', auth.uid(), 'reject', coalesce(p_body,'تم رفض العرض'));
    return jsonb_build_object('ok', true, 'status', 'rejected');
  elsif p_action = 'counter' then
    if p_price is null or p_price <= 0 then raise exception 'اكتب سعر صحيح' using errcode = 'P0001'; end if;
    update public.svc_quotes set price = p_price, status = 'sent', updated_at = now() where id = q.id;
    insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
    values (o.id, q.id, 'provider', auth.uid(), 'offer', p_price, p_body);
    return jsonb_build_object('ok', true, 'status', 'sent', 'price', p_price);
  elsif p_action = 'accept' then
    newprice := coalesce((select price from public.svc_quote_events e
                           where e.order_id = o.id and e.kind = 'counter' and e.actor = 'resident'
                           order by e.created_at desc limit 1), q.price);
    update public.svc_quotes set price = newprice, updated_at = now() where id = q.id;
    return public.svc_agree(o.id, q.id, newprice);
  else
    raise exception 'الإجراء غير معروف' using errcode = 'P0001';
  end if;
end $$;

-- العميل يقبل عرض
create or replace function public.svc_accept_quote(p_quote uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); q public.svc_quotes; o public.svc_orders;
begin
  select * into q from public.svc_quotes where id = p_quote;
  if q.id is null then raise exception 'العرض مش موجود' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = q.order_id;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  return public.svc_agree(o.id, q.id, q.price);
end $$;

-- تثبيت الاتفاق: حجز الضمان + تحديث الطلب والعروض
create or replace function public.svc_agree(p_order uuid, p_quote uuid, p_price numeric)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); o public.svc_orders; q public.svc_quotes;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.status not in ('sent','quoted') then raise exception 'الطلب مش في مرحلة الاتفاق' using errcode = 'P0001'; end if;
  select * into q from public.svc_quotes where id = p_quote;
  if q.id is null then raise exception 'العرض مش موجود' using errcode = 'P0001'; end if;
  if q.order_id <> o.id then raise exception 'العرض مش تابع للطلب' using errcode = 'P0001'; end if;
  perform public.svc_hold_funds(o.resident_id, p_price, o.id);
  insert into public.svc_escrow_holds(order_id, resident_id, provider_id, amount, status)
  values (o.id, o.resident_id, q.provider_id, p_price, 'held')
  on conflict (order_id) do update set amount = p_price, provider_id = q.provider_id, status = 'held';
  update public.svc_orders
     set provider_id = q.provider_id, agreed_price = p_price, status = 'agreed', updated_at = now()
   where id = o.id;
  update public.svc_quotes set status = 'accepted', updated_at = now() where id = q.id;
  update public.svc_quotes set status = 'rejected', updated_at = now()
   where order_id = o.id and id <> q.id and status in ('sent','countered');
  update public.svc_order_targets set status = case when provider_id = q.provider_id then 'accepted' else 'declined' end,
         responded_at = coalesce(responded_at, now())
   where order_id = o.id;
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (o.id, q.id, 'resident', uid, 'accept', p_price, 'تم الاتفاق');
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, uid, 'resident', 'تم الاتفاق على السعر. الطلب اتأكد والمبلغ محجوز في الضمان.', 'system');
  return jsonb_build_object('ok', true, 'order_id', o.id, 'agreed_price', p_price);
end $$;

-- =====================================================================
-- تنفيذ الطلب وإنهاؤه
-- =====================================================================
create or replace function public.svc_provider_status(p_order uuid, p_status text, p_final numeric default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare pid uuid := public.svc_my_provider_id(); o public.svc_orders;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.provider_id <> pid then raise exception 'الطلب ده مش بتاعك' using errcode = 'P0001'; end if;
  if p_status = 'provider_done' then
    if o.status not in ('agreed','on_way','arrived','started') then
      raise exception 'الطلب مش في مرحلة التنفيذ' using errcode = 'P0001';
    end if;
    if p_final is null or p_final <= 0 then raise exception 'اكتب السعر النهائي' using errcode = 'P0001'; end if;
    update public.svc_orders
       set status = 'provider_done', final_price = p_final, provider_confirmed_at = now(),
           increase_requested = case when p_final > coalesce(agreed_price,0) then p_final else null end,
           updated_at = now()
     where id = o.id;
    insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
    values (o.id, auth.uid(), 'provider', 'المزّود أكد إن الشغل خلص. السعر النهائي ' || p_final || ' ج.', 'system');
  elsif p_status in ('on_way','arrived','started') then
    if o.status not in ('agreed','on_way','arrived','started') then
      raise exception 'الطلب مش في مرحلة التنفيذ' using errcode = 'P0001';
    end if;
    update public.svc_orders set status = p_status, updated_at = now() where id = o.id;
    insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
    values (o.id, auth.uid(), 'provider',
      case p_status when 'on_way' then 'المزّود في الطريق إليك'
                    when 'arrived' then 'المزّود وصل'
                    else 'المزّود بدأ الشغل' end, 'system');
  else
    raise exception 'حالة غير مسموحة' using errcode = 'P0001';
  end if;
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $$;

create or replace function public.svc_confirm_completion(p_order uuid, p_accept_increase boolean default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  uid uuid := auth.uid(); o public.svc_orders; h public.svc_escrow_holds; s public.svc_settings;
  final numeric; held numeric; commission numeric; net numeric; refund numeric; pr public.svc_providers;
begin
  s := public.svc_setting();
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status not in ('provider_done','agreed','on_way','arrived','started') then
    raise exception 'الطلب مش جاهز للتأكيد (الحالة: %)', o.status using errcode = 'P0001';
  end if;
  select * into h from public.svc_escrow_holds where order_id = o.id for update;
  if h.id is null then raise exception 'مفيش مبلغ محجوز للطلب ده' using errcode = 'P0001'; end if;
  final := coalesce(o.final_price, o.agreed_price, h.amount);
  held := h.amount;
  if final > held then
    if p_accept_increase is true then
      perform public.svc_hold_funds(uid, final - held, o.id);
      update public.svc_escrow_holds set amount = final where id = h.id;
      update public.svc_orders set increase_approved = true where id = o.id;
      held := final;
    else
      raise exception 'السعر النهائي أعلى من المبلغ المحجوز. وافق على الزيادة الأول.' using errcode = 'P0001';
    end if;
  end if;
  commission := round(final * s.commission_rate, 2);
  net := final - commission;
  refund := held - final;
  select * into pr from public.svc_providers where id = o.provider_id;

  if refund > 0 then
    perform public.svc_release_to_available(uid, refund, o.id, 'refund', 'فرق رجع لمحفظتك بعد إنهاء الطلب');
  end if;
  update public.svc_wallets set held = greatest(held - final, 0), updated_at = now() where user_id = uid;
  perform public.svc_ledger_add(uid, 'hold', 0, o.id, null, 'تسوية الضمان: اتحول ' || final || ' ج للمزّود');

  if pr.user_id is not null then
    perform public.svc_wallet_ensure(pr.user_id);
    update public.svc_wallets set available = available + net, updated_at = now() where user_id = pr.user_id;
    perform public.svc_ledger_add(pr.user_id, 'provider_credit', net, o.id, null,
      'استلام قيمة الطلب بعد خصم العمولة (' || commission || ' ج)');
    perform public.svc_ledger_add(pr.user_id, 'commission', 0, o.id, null, 'عمولة التطبيق ' || round(s.commission_rate*100) || '%');
  end if;

  insert into public.svc_commission_ledger(order_id, provider_id, final_price, rate, commission, net_to_provider)
  values (o.id, o.provider_id, final, s.commission_rate, commission, net)
  on conflict (order_id) do update set final_price = final, commission = commission, net_to_provider = net;

  update public.svc_escrow_holds
     set status = case when refund > 0 then 'partial' else 'released' end,
         released_at = now(), release_amount = final, refund_amount = greatest(refund,0)
   where id = h.id;

  update public.svc_orders
     set status = 'completed', resident_confirmed_at = now(), updated_at = now()
   where id = o.id;

  update public.svc_providers
     set completed_orders = completed_orders + 1, updated_at = now()
   where id = o.provider_id;

  if not exists (select 1 from public.svc_discipline_events d
                  where d.order_id = o.id and d.event = 'late') then
    perform public.svc_discipline(o.provider_id, 'on_time', 1, o.id, 'وصول في الميعاد');
  end if;

  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, uid, 'resident', 'تم تأكيد إتمام الخدمة. المبلغ اتحول للمزّود بعد خصم العمولة.', 'system');

  return jsonb_build_object('ok', true, 'final_price', final, 'commission', commission,
                            'net_to_provider', net, 'refund', greatest(refund,0));
end $$;

create or replace function public.svc_cancel_order(p_order uuid, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); o public.svc_orders;
        h public.svc_escrow_holds; is_resident boolean; is_provider boolean;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  is_resident := o.resident_id = uid;
  is_provider := pid is not null and o.provider_id = pid;
  if not (is_resident or is_provider or public.svc_is_admin()) then
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  if o.status in ('completed','cancelled') then raise exception 'الطلب مقفول' using errcode = 'P0001'; end if;
  if o.status in ('on_way','arrived','started','provider_done') and is_resident then
    raise exception 'مينفعش تلغي بعد ما المزّود وصل. كلّم الدعم.' using errcode = 'P0001';
  end if;
  select * into h from public.svc_escrow_holds where order_id = o.id for update;
  if h.id is not null and h.status = 'held' then
    perform public.svc_release_to_available(o.resident_id, h.amount, o.id, 'refund', 'استرداد مبلغ الطلب الملغي');
    update public.svc_wallets set held = greatest(held - h.amount, 0), updated_at = now() where user_id = o.resident_id;
    update public.svc_escrow_holds set status = 'refunded', released_at = now(), refund_amount = h.amount where id = h.id;
  end if;
  if is_provider and o.status = 'agreed' then
    perform public.svc_discipline(pid, 'cancel_after_accept', -5, o.id, 'إلغاء بعد القبول');
    update public.svc_providers set cancelled_orders = cancelled_orders + 1, updated_at = now() where id = pid;
  end if;
  update public.svc_orders set status = 'cancelled', cancel_reason = p_reason,
         cancelled_by = case when is_resident then 'resident' when is_provider then 'provider' else 'admin' end,
         updated_at = now()
   where id = o.id;
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, uid, case when is_provider then 'provider' else 'resident' end,
          'الطلب اتلغى. ' || coalesce(p_reason,''), 'system');
  return jsonb_build_object('ok', true, 'status', 'cancelled');
end $$;

create or replace function public.svc_send_message(p_order uuid, p_body text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); o public.svc_orders; m public.svc_messages; r text;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id = uid then r := 'resident';
  elsif pid is not null and o.provider_id = pid then r := 'provider';
  elsif public.svc_is_admin() then r := 'admin';
  else raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if coalesce(trim(p_body),'') = '' then raise exception 'اكتب رسالة' using errcode = 'P0001'; end if;
  insert into public.svc_messages(order_id, sender_id, sender_role, body)
  values (o.id, uid, r, trim(p_body)) returning * into m;
  return to_jsonb(m);
end $$;

-- =====================================================================
-- المحفظة والشحن والسحب
-- =====================================================================
create or replace function public.svc_wallet()
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); w public.svc_wallets;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  w := public.svc_wallet_ensure(uid);
  return jsonb_build_object(
    'available', w.available, 'held', w.held,
    'ledger', coalesce((select jsonb_agg(jsonb_build_object('id',l.id,'kind',l.kind,'amount',l.amount,
        'available_after',l.available_after,'held_after',l.held_after,'note',l.note,'order_id',l.order_id,
        'created_at',l.created_at) order by l.created_at desc)
      from (select * from public.svc_wallet_ledger where user_id = uid order by created_at desc limit 50) l), '[]'::jsonb),
    'topups', coalesce((select jsonb_agg(jsonb_build_object('id',t.id,'amount',t.amount,'method',t.method,
        'status',t.status,'txn_ref',t.txn_ref,'created_at',t.created_at) order by t.created_at desc)
      from (select * from public.svc_topup_requests where user_id = uid order by created_at desc limit 20) t), '[]'::jsonb),
    'payouts', coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'amount',p.amount,'status',p.status,
        'wallet_number',p.wallet_number,'requested_at',p.requested_at) order by p.requested_at desc)
      from public.svc_payouts p where p.user_id = uid), '[]'::jsonb)
  );
end $$;

create or replace function public.svc_request_topup(p_amount numeric, p_method text, p_ref text, p_sender text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); s public.svc_settings; today numeric; t public.svc_topup_requests;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  s := public.svc_setting();
  if p_amount is null or p_amount < s.min_topup then
    raise exception 'أقل مبلغ شحن % ج', s.min_topup using errcode = 'P0001';
  end if;
  if p_method not in ('vodafone_cash','instapay') then raise exception 'طريقة الشحن غير معروفة' using errcode = 'P0001'; end if;
  if coalesce(trim(p_ref),'') = '' then raise exception 'اكتب رقم العملية' using errcode = 'P0001'; end if;
  select coalesce(sum(amount),0) into today from public.svc_topup_requests
   where user_id = uid and status in ('pending','approved') and created_at > now() - interval '1 day';
  if today + p_amount > s.daily_topup_limit then
    raise exception 'وصلت للحد اليومي للشحن (%)', s.daily_topup_limit using errcode = 'P0001';
  end if;
  if exists (select 1 from public.svc_topup_requests where txn_ref = trim(p_ref)) then
    raise exception 'رقم العملية ده مستخدم قبل كده' using errcode = 'P0001';
  end if;
  insert into public.svc_topup_requests(user_id, amount, method, txn_ref, sender_phone)
  values (uid, p_amount, p_method, trim(p_ref), p_sender) returning * into t;
  return to_jsonb(t);
end $$;

create or replace function public.svc_request_payout(p_amount numeric, p_wallet text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); s public.svc_settings;
        w public.svc_wallets; p public.svc_payouts;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  s := public.svc_setting();
  if p_amount is null or p_amount < s.min_payout then
    raise exception 'أقل مبلغ سحب % ج', s.min_payout using errcode = 'P0001';
  end if;
  if coalesce(trim(p_wallet),'') = '' then raise exception 'اكتب رقم فودافون كاش' using errcode = 'P0001'; end if;
  w := public.svc_wallet_ensure(uid);
  if w.available < p_amount then raise exception 'الرصيد المتاح مش كافي' using errcode = 'P0001'; end if;
  update public.svc_wallets set available = available - p_amount, updated_at = now() where user_id = uid;
  insert into public.svc_payouts(provider_id, user_id, amount, wallet_number)
  values (pid, uid, p_amount, trim(p_wallet)) returning * into p;
  perform public.svc_ledger_add(uid, 'payout', -p_amount, null, p.id, 'طلب سحب على فودافون كاش');
  return to_jsonb(p);
end $$;

-- =====================================================================
-- التقييمات والنزاعات
-- =====================================================================
create or replace function public.svc_submit_review(p_order uuid, p_stars int, p_tags text[] default '{}', p_comment text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); o public.svc_orders; r public.svc_reviews; avg_ numeric; cnt int;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status <> 'completed' then raise exception 'التقييم بعد إتمام الطلب بس' using errcode = 'P0001'; end if;
  if p_stars is null or p_stars < 1 or p_stars > 5 then raise exception 'النجوم من 1 لـ5' using errcode = 'P0001'; end if;
  if exists (select 1 from public.svc_reviews where order_id = o.id) then
    raise exception 'قيّمت الطلب ده قبل كده' using errcode = 'P0001';
  end if;
  insert into public.svc_reviews(order_id, resident_id, provider_id, stars, tags, comment)
  values (o.id, uid, o.provider_id, p_stars, coalesce(p_tags,'{}'), p_comment) returning * into r;
  select coalesce(avg(stars),0), count(*) into avg_, cnt from public.svc_reviews where provider_id = o.provider_id;
  update public.svc_providers set rating_avg = round(avg_,2), rating_count = cnt, updated_at = now()
   where id = o.provider_id;
  if p_stars = 5 then perform public.svc_discipline(o.provider_id, 'five_star', 1, o.id, 'تقييم 5 نجوم'); end if;
  return to_jsonb(r);
end $$;

create or replace function public.svc_provider_reply_review(p_review uuid, p_text text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare pid uuid := public.svc_my_provider_id(); r public.svc_reviews;
begin
  select * into r from public.svc_reviews where id = p_review;
  if r.id is null then raise exception 'التقييم مش موجود' using errcode = 'P0001'; end if;
  if r.provider_id <> pid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  update public.svc_reviews set provider_reply = p_text, replied_at = now() where id = p_review returning * into r;
  return to_jsonb(r);
end $$;

create or replace function public.svc_open_dispute(p_order uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); o public.svc_orders; d public.svc_disputes;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if not (o.resident_id = uid or (pid is not null and o.provider_id = pid)) then
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.svc_disputes where order_id = o.id and status = 'open') then
    raise exception 'فيه نزاع مفتوح على الطلب ده بالفعل' using errcode = 'P0001';
  end if;
  insert into public.svc_disputes(order_id, opened_by, reason) values (o.id, uid, p_reason) returning * into d;
  update public.svc_orders set status = 'disputed', updated_at = now() where id = o.id;
  update public.svc_escrow_holds set status = 'disputed' where order_id = o.id and status = 'held';
  return to_jsonb(d);
end $$;

-- =====================================================================
-- السعر العادل
-- =====================================================================
create or replace function public.svc_refresh_fair_prices()
returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare n int;
begin
  if not (public.svc_is_admin() or auth.uid() is null) then
    raise exception 'للإدارة بس' using errcode = 'P0001';
  end if;
  delete from public.svc_fair_prices;
  insert into public.svc_fair_prices(service_id, area_id, p05, p50, p95, sample_count, updated_at)
  select o.service_id, v.area_id,
         round(percentile_cont(0.05) within group (order by o.final_price)::numeric, 2),
         round(percentile_cont(0.50) within group (order by o.final_price)::numeric, 2),
         round(percentile_cont(0.95) within group (order by o.final_price)::numeric, 2),
         count(*), now()
    from public.svc_orders o
    join public.svc_villages v on v.id = o.village_id
   where o.status = 'completed' and o.final_price is not null
     and o.created_at > now() - interval '90 days'
   group by 1,2 having count(*) >= 20;
  get diagnostics n = row_count;
  return n;
end $$;
