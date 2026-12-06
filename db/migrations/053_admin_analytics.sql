-- 053_admin_analytics.sql
-- المواصفة 20 (تحليلات) — قرار المالك (6 ديسمبر 2026): RPC للأدمن بس، بفترة زمنية كباراميتر،
-- بدون أي داتا شخصية في النتايج (أسماء أشخاص/تليفونات/عناوين ممنوعة — أسماء أقسام وأماكن بس).
-- دالة جديدة — مفيش أي دالة موجودة اتغير توقيعها أو رجوعها.
begin;

create or replace function public.svc_admin_analytics(
  p_from timestamptz default null,
  p_to   timestamptz default null)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public','pg_temp'
as $$
declare
  v_from timestamptz := coalesce(p_from, now() - interval '30 days');
  v_to   timestamptz := coalesce(p_to, now());
  hide boolean;
  n_orders int; n_cancelled int; n_completed int; n_open int;
  n_jobs int; n_jobs_done int; n_jobs_cancelled int;
  n_disputes int; n_disputes_open int;
  n_offers int; n_orders_with_offers int; n_accepted int;
  avg_first numeric; avg_done numeric;
  c_total numeric; c_due numeric; c_settled numeric; c_waived numeric; collected numeric;
  active_prov int; prov_with_offers int; prov_with_jobs int;
begin
  perform public.svc_require_permission('dashboard.read');
  if v_from > v_to then
    raise exception 'الفترة غلط: البداية بعد النهاية' using errcode = 'P0001';
  end if;
  select hide_test_data into hide from public.svc_settings where id = 1;

  -- الطلبات
  select count(*),
         count(*) filter (where o.status = 'cancelled'),
         count(*) filter (where o.status = 'completed'),
         count(*) filter (where o.status not in ('draft','completed','cancelled'))
    into n_orders, n_cancelled, n_completed, n_open
    from public.svc_orders o
   where o.created_at between v_from and v_to and (not hide or not o.is_test);

  -- الشغلانات
  select count(*),
         count(*) filter (where j.status = 'completed'),
         count(*) filter (where j.status = 'cancelled')
    into n_jobs, n_jobs_done, n_jobs_cancelled
    from public.svc_jobs j
   where j.created_at between v_from and v_to and (not hide or not j.is_test);

  -- النزاعات
  select count(*), count(*) filter (where d.status = 'open')
    into n_disputes, n_disputes_open
    from public.svc_disputes d
   where d.created_at between v_from and v_to and (not hide or not d.is_test);

  -- العروض والتحويل
  select count(*), count(distinct q.order_id), count(*) filter (where q.status = 'accepted')
    into n_offers, n_orders_with_offers, n_accepted
    from public.svc_quotes q join public.svc_orders o2 on o2.id = q.order_id
   where q.created_at between v_from and v_to and (not hide or not o2.is_test);

  -- زمن أول عرض
  select round(avg(extract(epoch from (f.first_at - o.created_at)) / 60.0)::numeric, 1)
    into avg_first
    from (select order_id, min(created_at) as first_at from public.svc_quotes group by 1) f
    join public.svc_orders o on o.id = f.order_id
   where o.created_at between v_from and v_to;

  -- زمن الإتمام
  select round(avg(extract(epoch from (j.completed_at - j.created_at)) / 3600.0)::numeric, 1)
    into avg_done
    from public.svc_jobs j
   where j.status = 'completed' and j.completed_at between v_from and v_to;

  -- الفلوس
  select coalesce(sum(c.amount) filter (where c.status <> 'waived'), 0),
         coalesce(sum(c.amount) filter (where c.status in ('pending','invoiced')), 0),
         coalesce(sum(case when c.status = 'collected' then coalesce(c.settled_amount, c.amount) else 0 end), 0),
         coalesce(sum(c.amount) filter (where c.status = 'waived'), 0)
    into c_total, c_due, c_settled, c_waived
    from public.svc_commissions c
   where c.created_at between v_from and v_to;

  select coalesce(sum(r.amount), 0) into collected
    from public.svc_receipts r
   where r.issued_at between v_from and v_to and (not hide or not r.is_test);

  -- نشاط المزوّدين (أرقام مجمّعة بس)
  select count(*) into active_prov from public.svc_providers p
   where p.verification_status = 'approved' and p.is_available and (not hide or not p.is_test);
  select count(distinct q.provider_id) into prov_with_offers
    from public.svc_quotes q where q.created_at between v_from and v_to;
  select count(distinct j.provider_id) into prov_with_jobs
    from public.svc_jobs j where j.created_at between v_from and v_to;

  return jsonb_build_object(
    'ok', true,
    'from', v_from,
    'to', v_to,
    'hide_test_data', hide,

    'users', jsonb_build_object(
      'customers', (select count(*) from public.svc_profiles where role = 'resident' and (not hide or not is_test)),
      'providers', (select count(*) from public.svc_providers where (not hide or not is_test)),
      'providers_verified', (select count(*) from public.svc_providers where verification_status = 'approved' and (not hide or not is_test)),
      'new_customers', (select count(*) from public.svc_profiles where role = 'resident' and created_at between v_from and v_to),
      'new_providers', (select count(*) from public.svc_providers where created_at between v_from and v_to)
    ),

    'providers_by_area', coalesce((
      select jsonb_agg(jsonb_build_object('area', t.area, 'providers', t.cnt) order by t.cnt desc, t.area)
        from (select v.name_ar as area, count(distinct pa.provider_id) as cnt
                from public.svc_provider_areas pa
                join public.svc_villages v on v.id = pa.village_id
                join public.svc_providers p on p.id = pa.provider_id
               where p.verification_status = 'approved' and (not hide or not p.is_test)
               group by v.name_ar
               order by count(distinct pa.provider_id) desc, v.name_ar
               limit 20) t), '[]'::jsonb),

    'requests', jsonb_build_object(
      'total', n_orders,
      'open', n_open,
      'completed', n_completed,
      'cancelled', n_cancelled,
      'cancellation_rate', case when n_orders = 0 then 0 else round(n_cancelled::numeric / n_orders, 3) end,
      'by_status', coalesce((
        select jsonb_object_agg(s.status, s.cnt)
          from (select o.status, count(*) as cnt from public.svc_orders o
                 where o.created_at between v_from and v_to and (not hide or not o.is_test)
                 group by o.status) s), '{}'::jsonb),
      'by_category', coalesce((
        select jsonb_agg(jsonb_build_object('category', t.name, 'requests', t.cnt) order by t.cnt desc, t.name)
          from (select c.name_ar as name, count(*) as cnt
                  from public.svc_orders o join public.svc_categories c on c.id = o.category_id
                 where o.created_at between v_from and v_to and (not hide or not o.is_test)
                 group by c.name_ar order by count(*) desc, c.name_ar limit 15) t), '[]'::jsonb),
      'by_place', coalesce((
        select jsonb_agg(jsonb_build_object('place', t.name, 'requests', t.cnt) order by t.cnt desc, t.name)
          from (select v.name_ar as name, count(*) as cnt
                  from public.svc_orders o join public.svc_villages v on v.id = o.village_id
                 where o.created_at between v_from and v_to and (not hide or not o.is_test)
                 group by v.name_ar order by count(*) desc, v.name_ar limit 15) t), '[]'::jsonb)
    ),

    'offers', jsonb_build_object(
      'total', n_offers,
      'orders_with_offers', n_orders_with_offers,
      'accepted', n_accepted,
      'conversion_rate', case when n_orders = 0 then 0 else round(n_orders_with_offers::numeric / n_orders, 3) end,
      'acceptance_rate', case when n_offers = 0 then 0 else round(n_accepted::numeric / n_offers, 3) end,
      'avg_per_order', case when n_orders_with_offers = 0 then 0
                            else round(n_offers::numeric / n_orders_with_offers, 2) end
    ),

    'jobs', jsonb_build_object(
      'total', n_jobs,
      'completed', n_jobs_done,
      'cancelled', n_jobs_cancelled,
      'completion_rate', case when n_jobs = 0 then 0 else round(n_jobs_done::numeric / n_jobs, 3) end
    ),

    'disputes', jsonb_build_object(
      'total', n_disputes,
      'open_now', n_disputes_open,
      'rate', case when n_jobs = 0 then 0 else round(n_disputes::numeric / n_jobs, 3) end
    ),

    'timing', jsonb_build_object(
      'avg_first_offer_minutes', coalesce(avg_first, 0),
      'avg_completion_hours', coalesce(avg_done, 0)
    ),

    'money', jsonb_build_object(
      'collected_service_value', collected,
      'commission_charged', c_total,
      'commission_due', c_due,
      'commission_settled', c_settled,
      'commission_outstanding', greatest(c_due - c_settled, 0),
      'commission_waived', c_waived,
      'commission_rate_now', public.svc_commission_rate()
    ),

    'provider_activity', jsonb_build_object(
      'active_providers', active_prov,
      'providers_with_offers', prov_with_offers,
      'providers_with_jobs', prov_with_jobs,
      'avg_jobs_per_active_provider', case when active_prov = 0 then 0
                                           else round(n_jobs::numeric / active_prov, 2) end
    )
  );
end $$;

revoke all on function public.svc_admin_analytics(timestamptz, timestamptz) from public;
grant execute on function public.svc_admin_analytics(timestamptz, timestamptz) to authenticated;

commit;
