-- =====================================================================
-- 003_admin.sql — دوال لوحة الإدارة (كلها محمية بصلاحية أدمن)
-- =====================================================================
create or replace function public.svc_require_admin() returns void
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if not public.svc_is_admin() then
    raise exception 'للإدارة بس' using errcode = 'P0001';
  end if;
end $$;

create or replace function public.svc_admin_overview()
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select jsonb_build_object(
    'providers_pending', (select count(*) from public.svc_providers where verification_status = 'pending'),
    'providers_approved', (select count(*) from public.svc_providers where verification_status = 'approved'),
    'topups_pending', (select count(*) from public.svc_topup_requests where status = 'pending'),
    'topups_pending_amount', (select coalesce(sum(amount),0) from public.svc_topup_requests where status = 'pending'),
    'payouts_requested', (select count(*) from public.svc_payouts where status in ('requested','approved')),
    'disputes_open', (select count(*) from public.svc_disputes where status = 'open'),
    'orders_today', (select count(*) from public.svc_orders where created_at > now() - interval '1 day'),
    'orders_open', (select count(*) from public.svc_orders where status in ('sent','quoted','agreed','on_way','arrived','started','provider_done')),
    'orders_completed', (select count(*) from public.svc_orders where status = 'completed'),
    'held_total', (select coalesce(sum(held),0) from public.svc_wallets),
    'commission_month', (select coalesce(sum(commission),0) from public.svc_commission_ledger where created_at > date_trunc('month', now())),
    'commission_total', (select coalesce(sum(commission),0) from public.svc_commission_ledger),
    'users_total', (select count(*) from public.svc_profiles),
    'hide_test_data', (select hide_test_data from public.svc_settings where id = 1)
  ) into res;
  return res;
end $$;

create or replace function public.svc_admin_providers(p_status text default 'pending')
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select coalesce(jsonb_agg(x order by x.created_at desc), '[]'::jsonb) into res from (
    select p.id, p.display_name, p.headline, p.years_experience, p.verification_status, p.phone,
           p.discipline_points, p.rating_avg, p.rating_count, p.completed_orders, p.is_test, p.created_at,
           p.verification_note, p.user_id,
           (select name_ar from public.svc_categories where id = p.category_id) as category_name,
           (select name_ar from public.svc_villages where id = p.village_id) as village_name,
           coalesce((select jsonb_agg(jsonb_build_object('kind',d.kind,'path',d.file_path,'status',d.status))
              from public.svc_provider_docs d where d.provider_id = p.id), '[]'::jsonb) as docs
      from public.svc_providers p
     where p_status = 'all' or p.verification_status = p_status
     order by p.created_at desc limit 200) x;
  return res;
end $$;

create or replace function public.svc_admin_provider_review(p_provider uuid, p_ok boolean, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare p public.svc_providers;
begin
  perform public.svc_require_admin();
  update public.svc_providers
     set verification_status = case when p_ok then 'approved' else 'rejected' end,
         verification_note = p_note,
         verified_at = now(), verified_by = auth.uid(), updated_at = now()
   where id = p_provider returning * into p;
  if p.id is null then raise exception 'المزّود مش موجود' using errcode = 'P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), case when p_ok then 'provider_approve' else 'provider_reject' end, 'provider', p_provider::text,
          jsonb_build_object('note', p_note));
  return to_jsonb(p);
end $$;

create or replace function public.svc_admin_topups(p_status text default 'pending')
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select coalesce(jsonb_agg(x order by x.created_at), '[]'::jsonb) into res from (
    select t.*, pr.full_name, pr.phone
      from public.svc_topup_requests t
      left join public.svc_profiles pr on pr.user_id = t.user_id
     where p_status = 'all' or t.status = p_status
     order by t.created_at limit 200) x;
  return res;
end $$;

create or replace function public.svc_admin_topup_review(p_id uuid, p_ok boolean, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare t public.svc_topup_requests; s public.svc_settings; w public.svc_wallets;
begin
  perform public.svc_require_admin();
  s := public.svc_setting();
  select * into t from public.svc_topup_requests where id = p_id for update;
  if t.id is null then raise exception 'طلب الشحن مش موجود' using errcode = 'P0001'; end if;
  if t.status <> 'pending' then raise exception 'طلب الشحن اتراجع قبل كده' using errcode = 'P0001'; end if;
  if p_ok then
    w := public.svc_wallet_ensure(t.user_id);
    if w.available + w.held + t.amount > s.max_balance then
      raise exception 'الشحن هيتعدى الحد الأقصى للرصيد (%)', s.max_balance using errcode = 'P0001';
    end if;
    update public.svc_wallets set available = available + t.amount, updated_at = now() where user_id = t.user_id;
    perform public.svc_ledger_add(t.user_id, 'topup', t.amount, null, t.id,
      'شحن محفظة (' || t.method || ' · ' || t.txn_ref || ')', auth.uid(), t.is_test);
    update public.svc_topup_requests set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
     where id = t.id returning * into t;
  else
    update public.svc_topup_requests set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(),
           reject_reason = p_reason where id = t.id returning * into t;
  end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), case when p_ok then 'topup_approve' else 'topup_reject' end, 'topup', p_id::text,
          jsonb_build_object('amount', t.amount, 'reason', p_reason));
  return to_jsonb(t);
end $$;

create or replace function public.svc_admin_payouts(p_status text default 'requested')
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select coalesce(jsonb_agg(x order by x.requested_at), '[]'::jsonb) into res from (
    select p.*, pr.display_name, pr.phone
      from public.svc_payouts p
      left join public.svc_providers pr on pr.id = p.provider_id
     where p_status = 'all' or p.status = p_status
     order by p.requested_at limit 200) x;
  return res;
end $$;

create or replace function public.svc_admin_payout_action(p_id uuid, p_action text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare p public.svc_payouts;
begin
  perform public.svc_require_admin();
  select * into p from public.svc_payouts where id = p_id for update;
  if p.id is null then raise exception 'طلب السحب مش موجود' using errcode = 'P0001'; end if;
  if p_action = 'approve' then
    update public.svc_payouts set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(), note = p_note
     where id = p.id returning * into p;
  elsif p_action = 'paid' then
    update public.svc_payouts set status = 'paid', reviewed_by = auth.uid(), reviewed_at = now(), paid_at = now(), note = p_note
     where id = p.id returning * into p;
  elsif p_action = 'reject' then
    if p.status = 'paid' then raise exception 'مينفعش ترفض سحب مدفوع' using errcode = 'P0001'; end if;
    update public.svc_wallets set available = available + p.amount, updated_at = now() where user_id = p.user_id;
    perform public.svc_ledger_add(p.user_id, 'payout_rejected', p.amount, null, p.id, 'رفض طلب السحب: ' || coalesce(p_note,''));
    update public.svc_payouts set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(), note = p_note
     where id = p.id returning * into p;
  else
    raise exception 'إجراء غير معروف' using errcode = 'P0001';
  end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'payout_' || p_action, 'payout', p_id::text, jsonb_build_object('amount', p.amount));
  return to_jsonb(p);
end $$;

create or replace function public.svc_admin_disputes(p_status text default 'open')
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select coalesce(jsonb_agg(x order by x.created_at), '[]'::jsonb) into res from (
    select d.*, o.code, o.status as order_status, o.agreed_price, o.final_price, o.description,
           pr.display_name as provider_name, rr.full_name as resident_name,
           (select amount from public.svc_escrow_holds h where h.order_id = d.order_id) as held_amount,
           coalesce((select jsonb_agg(jsonb_build_object('role',m.sender_role,'body',m.body,'created_at',m.created_at) order by m.created_at)
              from public.svc_messages m where m.order_id = d.order_id), '[]'::jsonb) as messages
      from public.svc_disputes d
      join public.svc_orders o on o.id = d.order_id
      left join public.svc_providers pr on pr.id = o.provider_id
      left join public.svc_profiles rr on rr.user_id = o.resident_id
     where p_status = 'all' or d.status = p_status
     order by d.created_at limit 200) x;
  return res;
end $$;

create or replace function public.svc_admin_dispute_resolve(p_id uuid, p_status text, p_decision text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare d public.svc_disputes; o public.svc_orders; h public.svc_escrow_holds; s public.svc_settings;
        commission numeric; net numeric;
begin
  perform public.svc_require_admin();
  if p_status not in ('resolved_refund','resolved_repair','resolved_reject') then
    raise exception 'قرار غير معروف' using errcode = 'P0001';
  end if;
  select * into d from public.svc_disputes where id = p_id for update;
  if d.id is null then raise exception 'النزاع مش موجود' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = d.order_id for update;
  select * into h from public.svc_escrow_holds where order_id = o.id for update;
  s := public.svc_setting();

  if p_status = 'resolved_refund' then
    if h.id is not null and h.amount > 0 then
      perform public.svc_release_to_available(o.resident_id, h.amount, o.id, 'refund', 'استرداد بعد قرار الإدارة');
      update public.svc_wallets set held = greatest(held - h.amount, 0), updated_at = now() where user_id = o.resident_id;
      update public.svc_escrow_holds set status = 'refunded', released_at = now(), refund_amount = h.amount where id = h.id;
    end if;
    update public.svc_orders set status = 'cancelled', cancelled_by = 'admin', cancel_reason = 'قرار الإدارة: استرداد', updated_at = now()
     where id = o.id;
  elsif p_status = 'resolved_reject' then
    if h.id is not null and h.amount > 0 then
      commission := round(h.amount * s.commission_rate, 2);
      net := h.amount - commission;
      if o.provider_id is not null then
        declare pv public.svc_providers;
        begin
          select * into pv from public.svc_providers where id = o.provider_id;
          if pv.user_id is not null then
            perform public.svc_wallet_ensure(pv.user_id);
            update public.svc_wallets set available = available + net, updated_at = now() where user_id = pv.user_id;
            perform public.svc_ledger_add(pv.user_id, 'provider_credit', net, o.id, null, 'تحويل بعد قرار الإدارة');
          end if;
        end;
      end if;
      update public.svc_wallets set held = greatest(held - h.amount, 0), updated_at = now() where user_id = o.resident_id;
      perform public.svc_ledger_add(o.resident_id, 'hold', 0, o.id, null, 'تحويل المبلغ للمزّود بعد قرار الإدارة');
      insert into public.svc_commission_ledger(order_id, provider_id, final_price, rate, commission, net_to_provider)
      values (o.id, o.provider_id, h.amount, s.commission_rate, commission, net)
      on conflict (order_id) do nothing;
      update public.svc_escrow_holds set status = 'released', released_at = now(), release_amount = h.amount where id = h.id;
    end if;
    update public.svc_orders set status = 'completed', updated_at = now() where id = o.id;
  else -- resolved_repair: يرجع للتنفيذ تاني والمبلغ يفضل محجوز
    update public.svc_escrow_holds set status = 'held' where id = h.id;
    update public.svc_orders set status = 'agreed', updated_at = now() where id = o.id;
  end if;

  update public.svc_disputes set status = p_status, decision = p_decision, decided_by = auth.uid(), decided_at = now()
   where id = d.id returning * into d;
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, auth.uid(), 'admin', 'قرار الإدارة: ' || coalesce(p_decision, p_status), 'system');
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'dispute_resolve', 'dispute', p_id::text, jsonb_build_object('status', p_status, 'decision', p_decision));
  return to_jsonb(d);
end $$;

create or replace function public.svc_admin_settings_get()
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform public.svc_require_admin();
  return (select to_jsonb(s) from public.svc_settings s where id = 1);
end $$;

create or replace function public.svc_admin_settings_set(p jsonb)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare s public.svc_settings;
begin
  perform public.svc_require_admin();
  update public.svc_settings set
    commission_rate        = coalesce((p->>'commission_rate')::numeric, commission_rate),
    min_topup              = coalesce((p->>'min_topup')::numeric, min_topup),
    min_payout             = coalesce((p->>'min_payout')::numeric, min_payout),
    daily_topup_limit      = coalesce((p->>'daily_topup_limit')::numeric, daily_topup_limit),
    max_balance            = coalesce((p->>'max_balance')::numeric, max_balance),
    provider_response_min  = coalesce((p->>'provider_response_min')::int, provider_response_min),
    max_quote_targets      = coalesce((p->>'max_quote_targets')::int, max_quote_targets),
    max_counters           = coalesce((p->>'max_counters')::int, max_counters),
    auto_review_hours      = coalesce((p->>'auto_review_hours')::int, auto_review_hours),
    hide_test_data         = coalesce((p->>'hide_test_data')::boolean, hide_test_data),
    app_wallet_number      = coalesce(p->>'app_wallet_number', app_wallet_number),
    app_instapay           = coalesce(p->>'app_instapay', app_instapay),
    support_phone          = coalesce(p->>'support_phone', support_phone),
    updated_at = now()
  where id = 1 returning * into s;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'settings_update', 'settings', '1', p);
  return to_jsonb(s);
end $$;

create or replace function public.svc_admin_category_save(p jsonb)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare c public.svc_categories;
begin
  perform public.svc_require_admin();
  if coalesce(p->>'id','') <> '' then
    update public.svc_categories set
      name_ar = coalesce(p->>'name', name_ar),
      icon = coalesce(p->>'icon', icon),
      color = coalesce(p->>'color', color),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active)
     where id = (p->>'id')::uuid returning * into c;
  else
    insert into public.svc_categories(slug, name_ar, icon, color, sort)
    values (coalesce(p->>'slug', 'cat-'||substr(gen_random_uuid()::text,1,6)), p->>'name',
            p->>'icon', p->>'color', coalesce((p->>'sort')::int, 100))
    returning * into c;
  end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'category_save', 'category', c.id::text, p);
  return to_jsonb(c);
end $$;

create or replace function public.svc_admin_service_save(p jsonb)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare s public.svc_services;
begin
  perform public.svc_require_admin();
  if coalesce(p->>'id','') <> '' then
    update public.svc_services set
      name_ar = coalesce(p->>'name', name_ar),
      icon = coalesce(p->>'icon', icon),
      needs_license = coalesce((p->>'needs_license')::boolean, needs_license),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active),
      category_id = coalesce((p->>'category_id')::uuid, category_id)
     where id = (p->>'id')::uuid returning * into s;
  else
    insert into public.svc_services(category_id, slug, name_ar, icon, needs_license, sort)
    values ((p->>'category_id')::uuid, coalesce(p->>'slug','svc-'||substr(gen_random_uuid()::text,1,6)),
            p->>'name', p->>'icon', coalesce((p->>'needs_license')::boolean,false), coalesce((p->>'sort')::int,100))
    returning * into s;
  end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'service_save', 'service', s.id::text, p);
  return to_jsonb(s);
end $$;

create or replace function public.svc_admin_points(p_provider uuid, p_points int, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare p public.svc_providers;
begin
  perform public.svc_require_admin();
  perform public.svc_discipline(p_provider, 'manual', p_points, null, p_note, auth.uid());
  select * into p from public.svc_providers where id = p_provider;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'points_manual', 'provider', p_provider::text, jsonb_build_object('points', p_points, 'note', p_note));
  return to_jsonb(p);
end $$;

create or replace function public.svc_admin_orders(p_status text default 'all', p_limit int default 100)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select coalesce(jsonb_agg(x order by x.created_at desc), '[]'::jsonb) into res from (
    select o.id, o.code, o.status, o.mode, o.description, o.agreed_price, o.final_price, o.created_at, o.is_test,
           (select name_ar from public.svc_services where id = o.service_id) as service_name,
           (select display_name from public.svc_providers where id = o.provider_id) as provider_name,
           (select full_name from public.svc_profiles where user_id = o.resident_id) as resident_name,
           (select name_ar from public.svc_villages where id = o.village_id) as village_name
      from public.svc_orders o
     where p_status = 'all' or o.status = p_status
     order by o.created_at desc limit greatest(1, least(500, p_limit))) x;
  return res;
end $$;

create or replace function public.svc_admin_reports()
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select jsonb_build_object(
    'revenue_by_month', coalesce((select jsonb_agg(jsonb_build_object('month', m, 'commission', c, 'gmv', gmv, 'orders', n) order by m)
        from (select date_trunc('month', created_at)::date as m, sum(commission) c, sum(final_price) gmv, count(*) n
                from public.svc_commission_ledger group by 1) r), '[]'::jsonb),
    'by_category', coalesce((select jsonb_agg(jsonb_build_object('category', cname, 'orders', n, 'gmv', gmv) order by n desc)
        from (select cat.name_ar as cname, count(*) n, coalesce(sum(o.final_price),0) gmv
                from public.svc_orders o join public.svc_categories cat on cat.id = o.category_id
               where o.status = 'completed' group by 1) c), '[]'::jsonb),
    'top_providers', coalesce((select jsonb_agg(jsonb_build_object('name', display_name, 'completed', completed_orders,
        'rating', rating_avg, 'points', discipline_points) order by completed_orders desc)
        from (select * from public.svc_providers order by completed_orders desc limit 10) p), '[]'::jsonb)
  ) into res;
  return res;
end $$;

create or replace function public.svc_admin_set_test_mode(p_hide boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
begin
  perform public.svc_require_admin();
  update public.svc_settings set hide_test_data = p_hide, updated_at = now() where id = 1;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'test_mode', 'settings', '1', jsonb_build_object('hide', p_hide));
  return jsonb_build_object('ok', true, 'hide_test_data', p_hide);
end $$;
