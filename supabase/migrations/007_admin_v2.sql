-- =====================================================================
-- 007_admin_v2.sql — لوحة الإدارة بعد التعديلات + جدولة المهام
-- =====================================================================

create or replace function public.svc_admin_withdrawals(p_status text default 'requested')
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select coalesce(jsonb_agg(x order by x.requested_at), '[]'::jsonb) into res from (
    select p.*, pr.display_name as provider_name, pf.full_name as user_name, pf.phone as user_phone
      from public.svc_payouts p
      left join public.svc_providers pr on pr.id = p.provider_id
      left join public.svc_profiles pf on pf.user_id = p.user_id
     where p_status = 'all' or p.status = p_status
     order by p.requested_at limit 200) x;
  return res;
end $$;

create or replace function public.svc_admin_withdrawal_action(p_id uuid, p_action text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare p public.svc_payouts;
begin
  perform public.svc_require_admin();
  select * into p from public.svc_payouts where id = p_id for update;
  if p.id is null then raise exception 'طلب السحب مش موجود' using errcode = 'P0001'; end if;
  if p_action = 'review' then
    update public.svc_payouts set status = 'under_review', reviewed_by = auth.uid(), reviewed_at = now(), note = p_note
     where id = p.id returning * into p;
    perform public.svc_notify(p.user_id, 'money', 'طلب السحب تحت المراجعة', 'طلب ' || p.amount || ' ج تحت المراجعة.', null);
  elsif p_action = 'paid' then
    update public.svc_payouts set status = 'paid', reviewed_by = auth.uid(), reviewed_at = now(), paid_at = now(), note = p_note
     where id = p.id returning * into p;
    perform public.svc_notify(p.user_id, 'money', 'تم تحويل طلبك',
      'اتحول ' || p.amount || ' ج على ' || p.wallet_number || '.', null);
  elsif p_action = 'reject' then
    if p.status = 'paid' then raise exception 'مينفعش ترفض سحب مدفوع' using errcode = 'P0001'; end if;
    update public.svc_wallets set available = available + p.amount, updated_at = now() where user_id = p.user_id;
    perform public.svc_ledger_add(p.user_id, 'payout_rejected', p.amount, null, p.id,
      'رفض طلب السحب: ' || coalesce(p_note, ''));
    update public.svc_payouts set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(),
           reject_reason = p_note, note = p_note where id = p.id returning * into p;
    perform public.svc_notify(p.user_id, 'money', 'طلب السحب اترفض',
      'طلب ' || p.amount || ' ج اترفض والرصيد رجع لمحفظتك. السبب: ' || coalesce(p_note, 'غير محدد'), null);
  else
    raise exception 'إجراء غير معروف' using errcode = 'P0001';
  end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'withdrawal_' || p_action, 'withdrawal', p_id::text,
          jsonb_build_object('amount', p.amount, 'kind', p.kind, 'note', p_note));
  return to_jsonb(p);
end $$;

create or replace function public.svc_admin_overview()
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare res jsonb; released int; expired int;
begin
  perform public.svc_require_admin();
  released := public.svc_auto_release_sweep();
  expired  := public.svc_topup_sweep();
  select jsonb_build_object(
    'providers_pending', (select count(*) from public.svc_providers where verification_status = 'pending'),
    'providers_approved', (select count(*) from public.svc_providers where verification_status = 'approved'),
    'topups_pending', (select count(*) from public.svc_topup_requests where status = 'pending'),
    'topups_pending_amount', (select coalesce(sum(amount),0) from public.svc_topup_requests where status = 'pending'),
    'withdrawals_requested', (select count(*) from public.svc_payouts where status in ('requested','under_review')),
    'withdrawals_amount', (select coalesce(sum(amount),0) from public.svc_payouts where status in ('requested','under_review')),
    'disputes_open', (select count(*) from public.svc_disputes where status = 'open'),
    'orders_today', (select count(*) from public.svc_orders where created_at > now() - interval '1 day'),
    'orders_open', (select count(*) from public.svc_orders where status in ('sent','quoted','agreed','on_way','arrived','started','provider_done')),
    'orders_completed', (select count(*) from public.svc_orders where status = 'completed'),
    'held_total', (select coalesce(sum(held),0) from public.svc_wallets),
    'commission_month', (select coalesce(sum(commission),0) from public.svc_commission_ledger where created_at > date_trunc('month', now())),
    'commission_total', (select coalesce(sum(commission),0) from public.svc_commission_ledger),
    'users_total', (select count(*) from public.svc_profiles),
    'auto_released_now', released,
    'topups_expired_now', expired,
    'hide_test_data', (select hide_test_data from public.svc_settings where id = 1)
  ) into res;
  return res;
end $$;

create or replace function public.svc_me()
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); p public.svc_profiles; w public.svc_wallets; pr public.svc_providers; s public.svc_settings;
        unread int;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  perform public.svc_auto_release_sweep();
  perform public.svc_topup_sweep();
  select * into p from public.svc_profiles where user_id = uid;
  w := public.svc_wallet_ensure(uid);
  select * into pr from public.svc_providers where user_id = uid;
  s := public.svc_setting();
  select count(*) into unread from public.svc_notifications where user_id = uid and read_at is null;
  return jsonb_build_object(
    'profile', to_jsonb(p),
    'wallet', jsonb_build_object('available', w.available, 'held', w.held),
    'provider', case when pr.id is null then null else to_jsonb(pr) end,
    'is_admin', public.svc_is_admin(),
    'admin_level', public.svc_admin_level(),
    'unread_notifications', unread,
    'settings', jsonb_build_object(
       'commission_rate', s.commission_rate, 'min_topup', s.min_topup, 'min_payout', s.min_payout,
       'provider_response_min', s.provider_response_min, 'max_quote_targets', s.max_quote_targets,
       'max_counters', s.max_counters, 'app_wallet_number', s.app_wallet_number,
       'app_instapay', s.app_instapay, 'support_phone', s.support_phone,
       'auto_release_hours', s.auto_release_hours, 'topup_expiry_hours', s.topup_expiry_hours,
       'fee_note_topup', s.fee_note_topup, 'fee_note_withdraw', s.fee_note_withdraw,
       'commission_note', s.commission_note)
  );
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
    auto_release_hours     = coalesce((p->>'auto_release_hours')::int, auto_release_hours),
    topup_expiry_hours     = coalesce((p->>'topup_expiry_hours')::int, topup_expiry_hours),
    hide_test_data         = coalesce((p->>'hide_test_data')::boolean, hide_test_data),
    app_wallet_number      = coalesce(p->>'app_wallet_number', app_wallet_number),
    app_instapay           = coalesce(p->>'app_instapay', app_instapay),
    support_phone          = coalesce(p->>'support_phone', support_phone),
    fee_note_topup         = coalesce(p->>'fee_note_topup', fee_note_topup),
    fee_note_withdraw      = coalesce(p->>'fee_note_withdraw', fee_note_withdraw),
    commission_note        = coalesce(p->>'commission_note', commission_note),
    updated_at = now()
  where id = 1 returning * into s;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'settings_update', 'settings', '1', p);
  return to_jsonb(s);
end $$;

-- ---------- جدولة المهام (لو pg_cron متاحة) ----------
do $$
begin
  begin
    create extension if not exists pg_cron;
  exception when others then
    raise notice 'pg_cron مش متاحة: %', sqlerrm;
  end;
  begin
    perform cron.unschedule('svc_auto_release');
  exception when others then null;
  end;
  begin
    perform cron.unschedule('svc_topup_sweep');
  exception when others then null;
  end;
  begin
    perform cron.schedule('svc_auto_release', '*/10 * * * *', 'select public.svc_auto_release_sweep()');
    perform cron.schedule('svc_topup_sweep', '*/15 * * * *', 'select public.svc_topup_sweep()');
  exception when others then
    raise notice 'مش قادر أجدول المهام: %', sqlerrm;
  end;
end $$;
