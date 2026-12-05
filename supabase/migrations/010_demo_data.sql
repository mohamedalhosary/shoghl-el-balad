-- =====================================================================
-- 010_demo_data.sql — حسابات الاختبار + طلبات مكتملة تجريبية (لنطاق السعر العادل والتقييمات)
-- حسابات: 01100000001 ساكن · 01100000002 مزوّد سباك · 01100000003 مزوّد كهرباء
-- =====================================================================
set client_min_messages = warning;

do $$
declare
  u_res uuid := 'cac1d770-0d86-448f-a166-f419abd7411b';
  u_plb uuid := 'e767728b-8778-407a-875f-8f91ab4f37bb';
  u_elc uuid := 'f8e60a2d-eb28-4032-abc2-766fd9b37c7b';
  v_arab uuid; a_faqous uuid; g_sharqia uuid;
  p_plb uuid; p_elc uuid; s_plb uuid; s_elc uuid; c_crafts uuid;
  i int; o_id uuid; price numeric; days int; ord public.svc_orders;
begin
  select id into g_sharqia from public.svc_governorates where slug = 'sharqia';
  select id into a_faqous from public.svc_areas where slug = 'faqous-markaz';
  select id into v_arab from public.svc_villages where slug = 'arab-darwish';
  select id into c_crafts from public.svc_categories where slug = 'crafts';
  select id into s_plb from public.svc_services where slug = 'plumbing';
  select id into s_elc from public.svc_services where slug = 'electric';

  -- ---------- ملفات شخصية ----------
  insert into public.svc_profiles (user_id, full_name, phone, role, governorate_id, area_id, village_id, is_test)
  values (u_res, 'ساكن تجريبي', '01100000001', 'resident', g_sharqia, a_faqous, v_arab, true)
  on conflict (user_id) do update set is_test = true, village_id = excluded.village_id;

  insert into public.svc_profiles (user_id, full_name, phone, role, governorate_id, area_id, village_id, is_test)
  values (u_plb, 'مزوّد تجريبي سباك', '01100000002', 'provider', g_sharqia, a_faqous, v_arab, true)
  on conflict (user_id) do update set is_test = true, role = 'provider';

  insert into public.svc_profiles (user_id, full_name, phone, role, governorate_id, area_id, village_id, is_test)
  values (u_elc, 'مزوّد تجريبي كهرباء', '01100000003', 'provider', g_sharqia, a_faqous, v_arab, true)
  on conflict (user_id) do update set is_test = true, role = 'provider';

  -- ---------- مزوّدين مربوطين بحسابات ----------
  select id into p_plb from public.svc_providers where user_id = u_plb;
  if p_plb is null then
    insert into public.svc_providers (user_id, display_name, category_id, headline, bio, years_experience,
      phone, village_id, area_id, governorate_id, verification_status, discipline_points, rating_avg,
      rating_count, is_test)
    values (u_plb, 'مزوّد تجريبي سباك', c_crafts, 'سباكة وتأسيس حمامات', 'حساب اختبار للمرحلة الأولى.', 9,
      '01100000002', v_arab, a_faqous, g_sharqia, 'approved', 100, 0, 0, true)
    returning id into p_plb;
    insert into public.svc_provider_services (provider_id, service_id, price_min, price_max)
    values (p_plb, s_plb, 120, 400);
    insert into public.svc_provider_areas (provider_id, village_id) values (p_plb, v_arab) on conflict do nothing;
  end if;

  select id into p_elc from public.svc_providers where user_id = u_elc;
  if p_elc is null then
    insert into public.svc_providers (user_id, display_name, category_id, headline, bio, years_experience,
      phone, village_id, area_id, governorate_id, verification_status, discipline_points, rating_avg,
      rating_count, is_test)
    values (u_elc, 'مزوّد تجريبي كهرباء', c_crafts, 'كهرباء منازل', 'حساب اختبار للمرحلة الأولى.', 7,
      '01100000003', v_arab, a_faqous, g_sharqia, 'approved', 100, 0, 0, true)
    returning id into p_elc;
    insert into public.svc_provider_services (provider_id, service_id, price_min, price_max)
    values (p_elc, s_elc, 100, 350);
    insert into public.svc_provider_areas (provider_id, village_id) values (p_elc, v_arab) on conflict do nothing;
  end if;

  -- ---------- تنظيف الداتا التجريبية القديمة (قبل إعادة الإدخال) ----------
  delete from public.svc_orders where is_test and resident_id = u_res;

  -- ---------- محفظة الساكن ----------
  insert into public.svc_wallets (user_id, available) values (u_res, 0)
  on conflict (user_id) do nothing;

  -- ---------- 24 طلب سباكة مكتمل + 22 كهرباء (تجريبي) ----------
  for i in 1..24 loop
    price := 120 + (i * 11) + ((i % 4) * 15);
    days := 70 - (i * 2);
    insert into public.svc_orders (code, resident_id, provider_id, service_id, category_id, village_id,
      description, address_text, mode, status, estimate_max, agreed_price, final_price,
      resident_confirmed_at, provider_confirmed_at, created_at, is_test)
    values (public.svc_order_code(), u_res, p_plb, s_plb, c_crafts, v_arab,
      'طلب تجريبي رقم ' || i || ' — تسليك مواسير', 'عرب درويش', 'direct', 'completed', price, price, price,
      now() - make_interval(days => days), now() - make_interval(days => days), now() - make_interval(days => days + 1), true)
    returning id into o_id;
    insert into public.svc_escrow_holds (order_id, resident_id, provider_id, amount, status, held_at, released_at, release_amount, refund_amount)
    values (o_id, u_res, p_plb, price, 'released', now() - make_interval(days => days + 1), now() - make_interval(days => days), price, 0)
    on conflict (order_id) do nothing;
    insert into public.svc_commission_ledger (order_id, provider_id, final_price, rate, commission, net_to_provider)
    values (o_id, p_plb, price, 0.10, round(price - round(price / 1.10, 2), 2), round(price / 1.10, 2))
    on conflict (order_id) do nothing;
    insert into public.svc_reviews (order_id, resident_id, provider_id, stars, tags, comment, created_at)
    values (o_id, u_res, p_plb, 4 + (i % 2), array['ملتزم'], 'شغل نضيف (تجريبي)',
            now() - make_interval(days => days))
    on conflict (order_id) do nothing;
  end loop;

  for i in 1..22 loop
    price := 100 + (i * 9) + ((i % 3) * 20);
    days := 65 - (i * 2);
    insert into public.svc_orders (code, resident_id, provider_id, service_id, category_id, village_id,
      description, address_text, mode, status, estimate_max, agreed_price, final_price,
      resident_confirmed_at, provider_confirmed_at, created_at, is_test)
    values (public.svc_order_code(), u_res, p_elc, s_elc, c_crafts, v_arab,
      'طلب تجريبي رقم ' || i || ' — توصيلات كهرباء', 'عرب درويش', 'direct', 'completed', price, price, price,
      now() - make_interval(days => days), now() - make_interval(days => days), now() - make_interval(days => days + 1), true)
    returning id into o_id;
    insert into public.svc_escrow_holds (order_id, resident_id, provider_id, amount, status, held_at, released_at, release_amount, refund_amount)
    values (o_id, u_res, p_elc, price, 'released', now() - make_interval(days => days + 1), now() - make_interval(days => days), price, 0)
    on conflict (order_id) do nothing;
    insert into public.svc_commission_ledger (order_id, provider_id, final_price, rate, commission, net_to_provider)
    values (o_id, p_elc, price, 0.10, round(price - round(price / 1.10, 2), 2), round(price / 1.10, 2))
    on conflict (order_id) do nothing;
    insert into public.svc_reviews (order_id, resident_id, provider_id, stars, tags, comment, created_at)
    values (o_id, u_res, p_elc, 3 + (i % 3), array['سعر عادل'], 'تمام (تجريبي)',
            now() - make_interval(days => days))
    on conflict (order_id) do nothing;
  end loop;

  -- ---------- تحديث التقييمات والعدادات ----------
  update public.svc_providers p set
    rating_avg = coalesce((select round(avg(r.stars),2) from public.svc_reviews r where r.provider_id = p.id), 0),
    rating_count = coalesce((select count(*) from public.svc_reviews r where r.provider_id = p.id), 0),
    completed_orders = coalesce((select count(*) from public.svc_orders o where o.provider_id = p.id and o.status = 'completed'), 0)
  where p.user_id in (u_plb, u_elc);

  -- ---------- حساب نطاق السعر العادل ----------
  perform public.svc_refresh_fair_prices();
end $$;

select 'DONE_010' as marker;
