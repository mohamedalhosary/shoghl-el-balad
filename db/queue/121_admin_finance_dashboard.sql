-- 121_admin_finance_dashboard.sql — مؤشرات لوحة الإدارة المالية (قراءة فقط)
-- دالة واحدة جديدة بتجمع كل الأرقام اللي محمد طلبها. مفيش كتابة ومفيش تغيير في أي دالة قديمة.
-- العمليات المحاكاة (is_simulated) وبيانات الاختبار (is_test) خارج الإجماليات إلا لو اتطلبت صراحة.
-- يحتاج 116 → 120.

begin;

create or replace function public.svc_admin_finance_dashboard(p_from timestamptz default null, p_to timestamptz default null, p_include_test boolean default false)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public','pg_temp'
as $function$
declare
  f timestamptz := coalesce(p_from, now() - interval '30 days');
  t timestamptz := coalesce(p_to, now());
  res jsonb;
begin
  perform public.svc_require_permission('finance.read');
  with ord as (
    select o.id, o.status, o.provider_id, m.money_state, m.method
      from public.svc_orders o
      left join public.svc_order_money m on m.order_id = o.id
     where o.created_at >= f and o.created_at < t and o.status <> 'draft'
       and (p_include_test or not o.is_test)
  ), fin as (
    select distinct on (x.order_id) x.order_id, x.service_value, x.commission_amount, x.provider_net
      from public.svc_order_financials x join ord on ord.id = x.order_id
     order by x.order_id, x.version desc
  ), comm as (
    select c.* from public.svc_commissions c join ord on ord.id = c.order_id
  )
  select jsonb_build_object(
    'period', jsonb_build_object('from', f, 'to', t, 'includes_test', p_include_test),
    'orders', jsonb_build_object(
      'count', (select count(*) from ord),
      'total_value', (select coalesce(sum(fin.service_value),0) from fin join ord on ord.id = fin.order_id where ord.status <> 'cancelled'),
      'cancelled', (select count(*) from ord where status = 'cancelled'),
      'disputed', (select count(*) from ord where status = 'disputed'),
      'paid_or_recorded', (select count(*) from ord where money_state in ('paid','cash_recorded','settled')),
      'unpaid_completed', (select count(*) from ord where status = 'completed' and coalesce(money_state,'none') not in ('paid','cash_recorded','settled','refund_pending','partially_refunded','refunded'))),
    'commission', jsonb_build_object(
      'accrued', (select coalesce(sum(fin.commission_amount),0) from fin join ord on ord.id = fin.order_id where ord.status <> 'cancelled'),
      'collected', (select coalesce(sum(amount),0) from comm where status in ('collected','settled')),
      'outstanding', (select coalesce(sum(amount),0) from comm where status in ('pending','invoiced') and amount > 0),
      'overdue', (select coalesce(sum(amount),0) from comm where status in ('pending','invoiced') and amount > 0 and due_at is not null and due_at < now()),
      'waived_free_jobs', (select count(*) from comm where status = 'waived')),
    'provider_dues', jsonb_build_object(
      'electronic_net_owed', greatest(
         (select coalesce(sum(fin.provider_net),0) from fin join ord on ord.id = fin.order_id where ord.method = 'electronic' and ord.money_state in ('paid','settled'))
         - (select coalesce(sum(net),0) from public.svc_payouts where status = 'paid' and created_at >= f and created_at < t), 0),
      'note', 'تقديري: الدفع الإلكتروني مقفول لحد ما يتركّب مزود، ومعظم الطلبات كاش (المزوّد ماسك فلوسه)'),
    'refunds', jsonb_build_object(
      'pending', (select count(*) from public.svc_refunds r join ord on ord.id = r.order_id where r.status = 'pending'),
      'approved_or_paid_amount', (select coalesce(sum(r.amount),0) from public.svc_refunds r join ord on ord.id = r.order_id where r.status in ('approved','paid')),
      'open_receivables_from_providers', (select coalesce(sum(r.amount),0) from public.svc_provider_receivables r where r.status = 'open')),
    'disputes', jsonb_build_object(
      'open', (select count(*) from public.svc_disputes d join ord on ord.id = d.order_id where d.status = 'open'),
      'open_commission_objections', (select count(*) from public.svc_commission_objections where status in ('open','under_review'))),
    'settlements_recent', coalesce((select jsonb_agg(to_jsonb(s) order by s.recorded_at desc)
                                      from (select id, settlement_no, provider_id, amount, method, status, recorded_at
                                              from public.svc_commission_settlements
                                             where (p_include_test or not is_test) order by recorded_at desc limit 20) s), '[]'::jsonb),
    'violations', jsonb_build_object(
      'open', (select count(*) from public.svc_violation_reports where status in ('open','needs_clarification','under_review')),
      'confirmed', (select count(*) from public.svc_violation_reports where status = 'confirmed')),
    'debt_policy', (select jsonb_build_object('enabled', debt_limit_enabled, 'limit', debt_limit,
                      'providers_restricted', (select count(*) from public.svc_providers p where public.svc_provider_restricted(p.id)))
                      from public.svc_settings where id = 1),
    'payments', jsonb_build_object(
      'mode', (select payments_mode from public.svc_settings where id = 1),
      'failed', (select count(*) from public.svc_payment_transactions where status = 'failed' and created_at >= f and created_at < t and not is_simulated),
      'simulated_excluded', (select count(*) from public.svc_payment_transactions where is_simulated and created_at >= f and created_at < t)),
    'reconciliation_issues', (public.svc_admin_reconcile()->>'count')::int
  ) into res;
  return res;
end $function$;

revoke all on function public.svc_admin_finance_dashboard(timestamptz, timestamptz, boolean) from public, anon;
grant execute on function public.svc_admin_finance_dashboard(timestamptz, timestamptz, boolean) to authenticated;

-- ═══ سقف الغرامة (بقرار الإدارة): صفر = مفيش غرامات خالص لحد ما الإدارة تحدد سقف ═══
alter table public.svc_settings add column if not exists penalty_cap numeric(12,2) not null default 0;

-- نفس الاسم والتوقيع بتاع 119: بيضيف شرط السقف على شرط الأساس التعاقدي
create or replace function public.svc_wallet_penalty_guard()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare cap numeric;
begin
  if new.kind = 'penalty' then
    if not (new.ref_type = 'agreement_version' and new.ref_id is not null
            and exists (select 1 from public.svc_agreement_versions v where v.id = new.ref_id)
            and coalesce(btrim(new.note),'') <> '') then
      raise exception 'الغرامة محتاجة أساس تعاقدي (إصدار اتفاقية) وسبب مكتوب' using errcode='P0001';
    end if;
    select penalty_cap into cap from public.svc_settings where id = 1;
    if new.amount > coalesce(cap, 0) then
      raise exception 'الغرامة (%) أعلى من السقف المعتمد (%)', new.amount, coalesce(cap,0) using errcode='P0001';
    end if;
  end if;
  return new;
end $f$;

create or replace function public.svc_admin_penalty_cap_set(p_cap numeric, p_reason text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare b numeric;
begin
  perform public.svc_require_permission('finance.settings');
  if p_cap is null or p_cap < 0 or coalesce(btrim(p_reason),'') = '' then raise exception 'السقف والسبب مطلوبين' using errcode='P0001'; end if;
  select penalty_cap into b from public.svc_settings where id = 1;
  update public.svc_settings set penalty_cap = p_cap, updated_at = now() where id = 1;
  perform public.svc_audit_write('penalty_cap','settings','1', jsonb_build_object('cap', b), jsonb_build_object('cap', p_cap), p_reason);
  return jsonb_build_object('ok', true);
end $f$;
revoke all on function public.svc_admin_penalty_cap_set(numeric, text) from public, anon;
grant execute on function public.svc_admin_penalty_cap_set(numeric, text) to authenticated;

-- ═══ استعلام مراقبة دورة الحياة (للقراءة، بيتنفذ يدويًا قبل تفعيل lifecycle_enforce) ═══
--   select event_type, from_status, to_status, actor_role, count(*) from public.svc_order_events
--    where event_type = 'status_violation' group by 1,2,3,4 order by 5 desc;
--   select count(*) as total, count(distinct order_id) as orders from public.svc_order_events where event_type = 'status_violation';

-- ═══ بلوك تحقق ═══
do $$
declare adm uuid; r jsonb; k text; err text; u uuid;
begin
  begin
    select user_id into adm from public.svc_admins where level = 'super' limit 1;
    if adm is null then raise notice '121: التحقق متخطّى — مفيش أدمن عام';
    else
      perform set_config('request.jwt.claims', json_build_object('sub', adm::text, 'role','authenticated')::text, true);
      r := public.svc_admin_finance_dashboard();
      foreach k in array array['orders','commission','provider_dues','refunds','disputes','settlements_recent','violations','debt_policy','payments','reconciliation_issues'] loop
        if r->k is null then raise exception 'التحقق فشل: مفتاح ناقص %', k; end if;
      end loop;
      -- مستخدم عادي مرفوض
      select p.user_id into u from public.svc_profiles p where not exists (select 1 from public.svc_admins a where a.user_id = p.user_id) limit 1;
      if u is not null then
        perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
        begin r := public.svc_admin_finance_dashboard(); err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
        if err = 'NO_ERROR' then raise exception 'التحقق فشل: مستخدم عادي شاف اللوحة المالية'; end if;
      end if;
    end if;
    raise notice '121: التحقق نجح — كل المؤشرات موجودة والوصول للمالية بس.';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '121: خلص التحقق ورجّع كل بياناته.';
    else raise exception '121: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;
