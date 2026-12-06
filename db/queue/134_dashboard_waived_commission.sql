-- 134_dashboard_waived_commission.sql
--   اللوحة كانت بتفصل عدد الشغلانات المعفاة (waived_free_jobs) بس، من غير مبلغ.
--   و«accrued» كان بيجمع عمولة العقد المالي للكل — بما فيهم المعفاة — فمحمد ماكانش شايف بكام بيسامح.
--
--   التعديل: نفس الدالة، نفس التوقيع، نفس كل المفاتيح القديمة + ٣ مفاتيح جديدة جوه commission:
--     waived_orders        عدد الطلبات اللي عليها عمولة معفاة
--     waived_amount        قيمة العمولة المعفاة (من العقد المالي، مش من دفتر العمولة)
--     accrued_net_of_waived  المستحق الفعلي بعد استبعاد المعفاة (= accrued − waived_amount)
--
--   ملاحظة على العقد المالي: بيفضل مسجّل 20 ج (القيمة المحسوبة) حتى لو العمولة اتعملت waived —
--   العقد بيحكي «كام كانت العمولة»، والدفتر بيحكي «كام اتحصّل». ده مقصود ومش هيتغيّر.
--
-- النتيجة جدول في آخر الملف.

begin;

create temp table if not exists _r134 (ord int, item text, result text, detail text);
delete from _r134;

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
      'waived_free_jobs', (select count(*) from comm where status = 'waived'),
      'waived_orders', (select count(distinct ord.id) from ord join comm on comm.order_id = ord.id
                         where comm.status = 'waived' and ord.status <> 'cancelled'),
      'waived_amount', (select coalesce(sum(fin.commission_amount),0) from fin join ord on ord.id = fin.order_id
                         where ord.status <> 'cancelled'
                           and exists (select 1 from comm where comm.order_id = ord.id and comm.status = 'waived')),
      'accrued_net_of_waived', (select coalesce(sum(fin.commission_amount),0) from fin join ord on ord.id = fin.order_id
                                 where ord.status <> 'cancelled'
                                   and not exists (select 1 from comm where comm.order_id = ord.id and comm.status = 'waived'))),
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

-- ═══ تحقق ═══
do $$
declare adm uuid; r jsonb; k text; v_err text; n_c numeric; n_net numeric; n_w numeric;
begin
  begin
    select user_id into adm from public.svc_admins where level='super' limit 1;
    if adm is null then raise exception 'مفيش أدمن عام'; end if;
    perform set_config('request.jwt.claims', json_build_object('sub', adm::text,'role','authenticated')::text, true);
    r := public.svc_admin_finance_dashboard();
    foreach k in array array['orders','commission','provider_dues','refunds','disputes','settlements_recent','violations','debt_policy','payments','reconciliation_issues'] loop
      if r->k is null then raise exception 'مفتاح ناقص: %', k; end if;
    end loop;
    foreach k in array array['accrued','collected','outstanding','overdue','waived_free_jobs','waived_orders','waived_amount','accrued_net_of_waived'] loop
      if not ((r->'commission') ? k) then raise exception 'مفتاح ناقص في commission: %', k; end if;
    end loop;
    n_c := (r->'commission'->>'accrued')::numeric;
    n_net := (r->'commission'->>'accrued_net_of_waived')::numeric;
    n_w := (r->'commission'->>'waived_amount')::numeric;
    if n_c <> n_net + n_w then
      raise exception 'المعادلة مش مظبوطة: accrued % ≠ net % + waived %', n_c, n_net, n_w;
    end if;
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then v_err := sqlerrm; end if;
  end;

  if v_err is null then
    insert into _r134 values (10,'تحقق','PASS',
      'كل المفاتيح القديمة موجودة + الجديدة · accrued ' || n_c || ' = net ' || n_net || ' + معفاة ' || n_w);
  else
    insert into _r134 values (10,'تحقق','FAIL', v_err);
  end if;
end $$;

commit;

select item as "البند", result as "النتيجة", detail as "التفصيل" from _r134 order by ord;
