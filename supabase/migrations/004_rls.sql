-- =====================================================================
-- 004_rls.sql — RLS محكمة + المنح
-- القاعدة: الزائر يقرا الكتالوج والمزوّدين المعتمدين بس (من غير أرقام).
-- كل الكتابة عبر دوال svc_ الآمنة. مفيش أي policy للكتابة على الجداول.
-- =====================================================================

-- تنظيف أي سياسات قديمة (يخلي الملف قابل لإعادة التشغيل)
do $$
declare r record;
begin
  for r in select tablename, policyname from pg_policies
            where schemaname = 'public' and tablename like 'svc\_%'
  loop
    execute format('drop policy %I on public.%I', r.policyname, r.tablename);
  end loop;
end $$;

do $$
declare t text;
begin
  foreach t in array array[
    'svc_governorates','svc_areas','svc_villages','svc_categories','svc_services',
    'svc_profiles','svc_admins','svc_providers','svc_provider_services','svc_provider_areas',
    'svc_provider_docs','svc_provider_hours','svc_provider_timeoff','svc_orders','svc_order_targets',
    'svc_quotes','svc_quote_events','svc_messages','svc_wallets','svc_wallet_ledger',
    'svc_topup_requests','svc_escrow_holds','svc_payouts','svc_commission_ledger',
    'svc_discipline_events','svc_reviews','svc_fair_prices','svc_offers','svc_referrals',
    'svc_disputes','svc_settings','svc_audit']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;

-- ---------- الكتالوج والمكان: قراءة عامة ----------
create policy svc_governorates_read on public.svc_governorates for select to anon, authenticated using (true);
create policy svc_areas_read on public.svc_areas for select to anon, authenticated using (true);
create policy svc_villages_read on public.svc_villages for select to anon, authenticated using (true);
create policy svc_categories_read on public.svc_categories for select to anon, authenticated using (true);
create policy svc_services_read on public.svc_services for select to anon, authenticated using (true);
create policy svc_fair_prices_read on public.svc_fair_prices for select to anon, authenticated using (true);
create policy svc_offers_read on public.svc_offers for select to anon, authenticated
  using (is_active and (ends_at is null or ends_at > now()));

grant select on public.svc_governorates, public.svc_areas, public.svc_villages,
  public.svc_categories, public.svc_services, public.svc_fair_prices, public.svc_offers
  to anon, authenticated;

-- ---------- الملف الشخصي ----------
create policy svc_profiles_read on public.svc_profiles for select to authenticated
  using (user_id = auth.uid() or public.svc_is_admin());
grant select on public.svc_profiles to authenticated;

create policy svc_admins_read on public.svc_admins for select to authenticated
  using (user_id = auth.uid() or public.svc_is_admin());
grant select on public.svc_admins to authenticated;

-- ---------- المزوّدون (المالك أو الإدارة بس؛ الزائر من الـview) ----------
create policy svc_providers_read on public.svc_providers for select to authenticated
  using (user_id = auth.uid() or public.svc_is_admin());
create policy svc_provider_services_read on public.svc_provider_services for select to authenticated
  using (exists (select 1 from public.svc_providers p where p.id = provider_id
                  and (p.user_id = auth.uid() or public.svc_is_admin())));
create policy svc_provider_areas_read on public.svc_provider_areas for select to authenticated
  using (exists (select 1 from public.svc_providers p where p.id = provider_id
                  and (p.user_id = auth.uid() or public.svc_is_admin())));
create policy svc_provider_docs_read on public.svc_provider_docs for select to authenticated
  using (exists (select 1 from public.svc_providers p where p.id = provider_id
                  and (p.user_id = auth.uid() or public.svc_is_admin())));
create policy svc_provider_hours_read on public.svc_provider_hours for select to authenticated
  using (exists (select 1 from public.svc_providers p where p.id = provider_id
                  and (p.user_id = auth.uid() or public.svc_is_admin())));
create policy svc_provider_timeoff_read on public.svc_provider_timeoff for select to authenticated
  using (exists (select 1 from public.svc_providers p where p.id = provider_id
                  and (p.user_id = auth.uid() or public.svc_is_admin())));
grant select on public.svc_providers, public.svc_provider_services, public.svc_provider_areas,
  public.svc_provider_docs, public.svc_provider_hours, public.svc_provider_timeoff to authenticated;

-- ---------- الطلبات ومن حولها ----------
create or replace function public.svc_order_visible(p_order uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.svc_orders o
     where o.id = p_order
       and (o.resident_id = auth.uid()
            or public.svc_is_admin()
            or exists (select 1 from public.svc_providers p
                        where p.id = o.provider_id and p.user_id = auth.uid())
            or exists (select 1 from public.svc_order_targets t
                        join public.svc_providers p2 on p2.id = t.provider_id
                       where t.order_id = o.id and p2.user_id = auth.uid()))
  );
$$;

create policy svc_orders_read on public.svc_orders for select to authenticated
  using (resident_id = auth.uid() or public.svc_is_admin()
         or exists (select 1 from public.svc_providers p where p.id = provider_id and p.user_id = auth.uid())
         or exists (select 1 from public.svc_order_targets t join public.svc_providers p2 on p2.id = t.provider_id
                     where t.order_id = svc_orders.id and p2.user_id = auth.uid()));
create policy svc_order_targets_read on public.svc_order_targets for select to authenticated
  using (public.svc_order_visible(order_id));
create policy svc_quotes_read on public.svc_quotes for select to authenticated
  using (public.svc_order_visible(order_id));
create policy svc_quote_events_read on public.svc_quote_events for select to authenticated
  using (public.svc_order_visible(order_id));
create policy svc_messages_read on public.svc_messages for select to authenticated
  using (public.svc_order_visible(order_id));
create policy svc_escrow_read on public.svc_escrow_holds for select to authenticated
  using (resident_id = auth.uid() or public.svc_is_admin()
         or exists (select 1 from public.svc_providers p where p.id = provider_id and p.user_id = auth.uid()));
create policy svc_reviews_read on public.svc_reviews for select to authenticated
  using (resident_id = auth.uid() or public.svc_is_admin()
         or exists (select 1 from public.svc_providers p where p.id = provider_id and p.user_id = auth.uid()));
create policy svc_disputes_read on public.svc_disputes for select to authenticated
  using (public.svc_order_visible(order_id));

grant select on public.svc_orders, public.svc_order_targets, public.svc_quotes, public.svc_quote_events,
  public.svc_messages, public.svc_escrow_holds, public.svc_reviews, public.svc_disputes to authenticated;

-- ---------- الفلوس ----------
create policy svc_wallets_read on public.svc_wallets for select to authenticated
  using (user_id = auth.uid() or public.svc_is_admin());
create policy svc_ledger_read on public.svc_wallet_ledger for select to authenticated
  using (user_id = auth.uid() or public.svc_is_admin());
create policy svc_topups_read on public.svc_topup_requests for select to authenticated
  using (user_id = auth.uid() or public.svc_is_admin());
create policy svc_payouts_read on public.svc_payouts for select to authenticated
  using (user_id = auth.uid() or public.svc_is_admin());
create policy svc_commission_read on public.svc_commission_ledger for select to authenticated
  using (public.svc_is_admin()
         or exists (select 1 from public.svc_providers p where p.id = provider_id and p.user_id = auth.uid()));
create policy svc_discipline_read on public.svc_discipline_events for select to authenticated
  using (public.svc_is_admin()
         or exists (select 1 from public.svc_providers p where p.id = provider_id and p.user_id = auth.uid()));
create policy svc_referrals_read on public.svc_referrals for select to authenticated
  using (referrer_id = auth.uid() or invitee_id = auth.uid() or public.svc_is_admin());

grant select on public.svc_wallets, public.svc_wallet_ledger, public.svc_topup_requests,
  public.svc_payouts, public.svc_commission_ledger, public.svc_discipline_events, public.svc_referrals
  to authenticated;

-- ---------- الإعدادات والسجل ----------
create policy svc_settings_admin on public.svc_settings for select to authenticated
  using (public.svc_is_admin());
create policy svc_audit_admin on public.svc_audit for select to authenticated
  using (public.svc_is_admin());
grant select on public.svc_settings, public.svc_audit to authenticated;

-- ---------- الـviews العامة ----------
grant select on public.svc_public_providers, public.svc_public_reviews, public.svc_public_settings
  to anon, authenticated;

-- ---------- الدوال ----------
do $$
declare r record;
begin
  for r in select p.oid::regprocedure as sig, p.proname
             from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname like 'svc\_%'
  loop
    execute format('revoke all on function %s from public, anon, authenticated', r.sig);
    -- الدوال اللي الزائر محتاجها قبل الدخول
    if r.proname in ('svc_places','svc_catalog','svc_search_providers','svc_provider_detail',
                     'svc_fair_price','svc_wallet_ensure','svc_setting','svc_order_code') then
      execute format('grant execute on function %s to anon, authenticated', r.sig);
    else
      execute format('grant execute on function %s to authenticated', r.sig);
    end if;
  end loop;
end $$;
