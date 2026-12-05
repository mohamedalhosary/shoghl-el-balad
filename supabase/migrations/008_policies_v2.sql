-- =====================================================================
-- 008_policies_v2.sql — سياسات الجداول الجديدة + تنظيف الدوال القديمة + المنح
-- =====================================================================

-- دوال اتشالت بعد التعديلات (بديلها svc_request_withdrawal / svc_admin_withdrawal_action)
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

drop function if exists public.svc_request_payout(numeric, text);
drop function if exists public.svc_admin_payout_action(uuid, text, text);
drop function if exists public.svc_admin_payouts(text);

-- ---------- أرقام المحوّل ----------
alter table public.svc_payer_numbers enable row level security;
revoke all on public.svc_payer_numbers from anon, authenticated;
create policy svc_payer_numbers_read on public.svc_payer_numbers for select to authenticated
  using (user_id = auth.uid() or public.svc_is_admin());
grant select on public.svc_payer_numbers to authenticated;

-- ---------- الإشعارات ----------
alter table public.svc_notifications enable row level security;
revoke all on public.svc_notifications from anon, authenticated;
create policy svc_notifications_read on public.svc_notifications for select to authenticated
  using (user_id = auth.uid() or public.svc_is_admin());
grant select on public.svc_notifications to authenticated;

-- ---------- إعادة ضبط منح الدوال ----------
do $$
declare r record;
begin
  for r in select p.oid::regprocedure as sig, p.proname
             from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname like 'svc\_%'
  loop
    execute format('revoke all on function %s from public, anon, authenticated', r.sig);
    if r.proname in ('svc_places','svc_catalog','svc_search_providers','svc_provider_detail',
                     'svc_fair_price','svc_wallet_ensure','svc_setting','svc_order_code') then
      execute format('grant execute on function %s to anon, authenticated', r.sig);
    else
      execute format('grant execute on function %s to authenticated', r.sig);
    end if;
  end loop;
end $$;
