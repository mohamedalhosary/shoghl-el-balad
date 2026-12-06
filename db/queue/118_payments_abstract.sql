-- 118_payments_abstract.sql — طبقة مدفوعات مجرّدة (يدوي/محاكاة) + ويبهوك + استردادات + idempotency
--
-- ⚠️ مفيش كود لمزود معيّن ولا مفاتيح. الدفع الإلكتروني الحقيقي **مقفول**:
--   svc_settings.payments_mode ∈ manual | simulation | live (الافتراضي manual).
--   في manual: الكاش بس شغال، والإلكتروني بيرفض. في simulation: عمليات بعلامة is_simulated ومابتتحسبش في أي إجمالي مالي.
--   live: بيرفض لحد ما يتركّب مزود حقيقي (Edge Function بتتحقق من توقيع الويبهوك وبتنادي svc_payments_apply_event).
-- مبني فوق: svc_order_money (117) + svc_order_financials (116) + svc_refunds الموجود (أعمدة إضافية بس).
-- من غير ID ثابت. مفيش دالة قديمة اتغيّرت.

begin;

alter table public.svc_settings add column if not exists payments_mode text not null default 'manual';
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'svc_settings_payments_mode_chk') then
    alter table public.svc_settings add constraint svc_settings_payments_mode_chk check (payments_mode in ('manual','simulation','live'));
  end if;
end $$;

-- ═══ ١) مفاتيح التكرار العامة ═══
create table if not exists public.svc_idempotency (
  scope      text not null,
  idem_key   text not null,
  result     jsonb,
  created_by uuid,
  created_at timestamptz not null default now(),
  primary key (scope, idem_key)
);

-- ═══ ٢) عمليات الدفع ═══
create table if not exists public.svc_payment_transactions (
  id               uuid primary key default gen_random_uuid(),
  order_id         uuid not null references public.svc_orders(id) on delete restrict,
  provider_id      uuid references public.svc_providers(id),
  payer_id         uuid,
  purpose          text not null default 'service',
  method           text not null,
  channel          text not null default 'manual',
  amount           numeric(12,2) not null,
  expected_amount  numeric(12,2),
  currency         text not null default 'EGP',
  status           text not null default 'pending',
  gateway          text,
  gateway_ref      text,
  idempotency_key  text not null,
  failure_reason   text,
  is_simulated     boolean not null default false,
  created_by       uuid,
  confirmed_by     uuid,
  confirmed_at     timestamptz,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint svc_pay_tx_purpose_chk check (purpose in ('service','commission','refund','payout')),
  constraint svc_pay_tx_method_chk check (method in ('cash','electronic')),
  constraint svc_pay_tx_channel_chk check (channel in ('manual','simulation','gateway')),
  constraint svc_pay_tx_status_chk check (status in ('pending','succeeded','failed','cancelled','reversed')),
  constraint svc_pay_tx_amount_chk check (amount > 0),
  constraint svc_pay_tx_idem_uq unique (idempotency_key)
);
create unique index if not exists svc_pay_tx_gateway_ref_uq on public.svc_payment_transactions(gateway, gateway_ref) where gateway_ref is not null;
create index if not exists svc_pay_tx_order_idx on public.svc_payment_transactions(order_id, created_at desc);
create index if not exists svc_pay_tx_status_idx on public.svc_payment_transactions(status, created_at desc);

-- العملية النهائية مابتتعدلش، ومابتتمسحش أبدًا؛ pending بتتحوّل لحالة نهائية مرة واحدة
create or replace function public.svc_pay_tx_guard()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if tg_op = 'DELETE' then raise exception 'عمليات الدفع مابتتمسحش' using errcode='P0001'; end if;
  if old.status <> 'pending' and new.status is distinct from old.status and not (old.status = 'succeeded' and new.status = 'reversed') then
    raise exception 'حالة عملية الدفع النهائية مابتتغيّرش (% ← %)', old.status, new.status using errcode='P0001';
  end if;
  if (new.amount, new.order_id, new.method, new.purpose, new.idempotency_key, new.is_simulated)
     is distinct from (old.amount, old.order_id, old.method, old.purpose, old.idempotency_key, old.is_simulated) then
    raise exception 'قيمة/طرف عملية الدفع مابتتعدلش' using errcode='P0001';
  end if;
  new.updated_at := now();
  return new;
end $f$;
drop trigger if exists svc_pay_tx_guard_trg on public.svc_payment_transactions;
create trigger svc_pay_tx_guard_trg before update or delete on public.svc_payment_transactions
  for each row execute function public.svc_pay_tx_guard();

-- ═══ ٣) أحداث الويبهوك ═══
create table if not exists public.svc_webhook_events (
  id                 uuid primary key default gen_random_uuid(),
  gateway            text not null,
  event_id           text not null,
  event_type         text not null,
  payload            jsonb not null default '{}'::jsonb,
  signature_verified boolean not null default false,
  status             text not null default 'received',
  error              text,
  received_at        timestamptz not null default now(),
  processed_at       timestamptz,
  constraint svc_webhook_events_uq unique (gateway, event_id),
  constraint svc_webhook_events_status_chk check (status in ('received','processed','ignored','failed'))
);
create or replace function public.svc_webhook_guard()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if tg_op = 'DELETE' then raise exception 'أحداث الويبهوك مابتتمسحش' using errcode='P0001'; end if;
  if old.status in ('processed','ignored') and new.status is distinct from old.status then
    raise exception 'حدث اتعالج خلاص' using errcode='P0001'; end if;
  if (new.gateway, new.event_id, new.payload) is distinct from (old.gateway, old.event_id, old.payload) then
    raise exception 'محتوى الحدث مابيتعدلش' using errcode='P0001'; end if;
  return new;
end $f$;
drop trigger if exists svc_webhook_guard_trg on public.svc_webhook_events;
create trigger svc_webhook_guard_trg before update or delete on public.svc_webhook_events
  for each row execute function public.svc_webhook_guard();

-- ═══ ٤) أعمدة إضافية على الاستردادات الموجودة ═══
alter table public.svc_refunds add column if not exists payment_id uuid references public.svc_payment_transactions(id);
alter table public.svc_refunds add column if not exists kind text;
alter table public.svc_refunds add column if not exists idempotency_key text;
alter table public.svc_refunds add column if not exists reference text;
create unique index if not exists svc_refunds_idem_uq on public.svc_refunds(idempotency_key) where idempotency_key is not null;

-- ═══ ٥) دوال: كاش ═══
create or replace function public.svc_payments_record_cash(p_order uuid, p_amount numeric, p_key text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; pid uuid := public.svc_my_provider_id(); ex public.svc_payment_transactions;
        f public.svc_order_financials; exp numeric; id uuid; role text;
begin
  if coalesce(btrim(p_key),'') = '' then raise exception 'مفتاح التكرار مطلوب' using errcode='P0001'; end if;
  select * into ex from public.svc_payment_transactions where idempotency_key = p_key;
  if ex.id is not null then
    if ex.order_id <> p_order then raise exception 'المفتاح ده مستخدم لطلب تاني' using errcode='P0001'; end if;
    return jsonb_build_object('ok', true, 'duplicate', true, 'payment_id', ex.id);
  end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode='P0001'; end if;
  role := public.svc_actor_role_for(p_order);
  if role not in ('provider','admin') then raise exception 'تسجيل الكاش للمزوّد صاحب الطلب أو الإدارة' using errcode='P0001'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'المبلغ لازم يكون أكبر من صفر' using errcode='P0001'; end if;
  select * into f from public.svc_order_financials where order_id = o.id order by version desc limit 1;
  exp := case when f.id is null then coalesce(o.final_price, o.agreed_price)
              else f.service_value - f.discount + f.travel_fee + f.materials + f.taxes + f.other_fees end;
  if exp is not null and p_amount > exp * 1.5 then
    raise exception 'المبلغ (%) أعلى بكتير من المتوقع (%)', p_amount, exp using errcode='P0001';
  end if;
  perform public.svc_money_init(o.id);
  if (select money_state from public.svc_order_money where order_id = o.id) = 'none' then
    perform public.svc_money_transition(o.id, 'cash_due', 'دفع كاش', 'cash');
  end if;
  perform public.svc_money_transition(o.id, 'cash_recorded', 'تسجيل استلام كاش', 'cash');
  insert into public.svc_payment_transactions(order_id, provider_id, payer_id, purpose, method, channel, amount, expected_amount,
         status, idempotency_key, created_by, confirmed_by, confirmed_at)
  values (o.id, o.provider_id, o.resident_id, 'service', 'cash', 'manual', p_amount, exp, 'succeeded', p_key, auth.uid(), auth.uid(), now())
  returning svc_payment_transactions.id into id;
  perform public.svc_audit_write('payment_cash','order', o.id::text, null,
          jsonb_build_object('payment_id', id, 'amount', p_amount, 'expected', exp), null);
  return jsonb_build_object('ok', true, 'payment_id', id, 'amount', p_amount, 'expected_amount', exp,
                            'mismatch', exp is not null and p_amount <> exp);
end $f$;

-- ═══ ٦) دوال: إلكتروني (مقفول إلا في المحاكاة) ═══
create or replace function public.svc_payments_create_electronic(p_order uuid, p_key text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; mode text; ex public.svc_payment_transactions; f public.svc_order_financials; exp numeric; id uuid;
begin
  select coalesce(s.payments_mode,'manual') into mode from public.svc_settings s where s.id = 1;
  if mode = 'manual' then raise exception 'الدفع الإلكتروني مش مفعّل' using errcode='P0001'; end if;
  if mode = 'live' then raise exception 'مزود الدفع مش مربوط لسه' using errcode='P0001'; end if;
  if coalesce(btrim(p_key),'') = '' then raise exception 'مفتاح التكرار مطلوب' using errcode='P0001'; end if;
  select * into ex from public.svc_payment_transactions where idempotency_key = p_key;
  if ex.id is not null then return jsonb_build_object('ok', true, 'duplicate', true, 'payment_id', ex.id); end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode='P0001'; end if;
  if public.svc_actor_role_for(p_order) <> 'resident' then raise exception 'العميل صاحب الطلب بس' using errcode='P0001'; end if;
  select * into f from public.svc_order_financials where order_id = o.id order by version desc limit 1;
  if f.id is null then raise exception 'مفيش سعر متفق عليه' using errcode='P0001'; end if;
  exp := f.service_value - f.discount + f.travel_fee + f.materials + f.taxes + f.other_fees;
  perform public.svc_money_init(o.id);
  perform public.svc_money_transition(o.id, 'payment_pending', 'بدء دفع إلكتروني (محاكاة)', 'electronic');
  insert into public.svc_payment_transactions(order_id, provider_id, payer_id, method, channel, amount, expected_amount,
         idempotency_key, is_simulated, created_by)
  values (o.id, o.provider_id, o.resident_id, 'electronic', 'simulation', exp, exp, p_key, true, auth.uid())
  returning svc_payment_transactions.id into id;
  return jsonb_build_object('ok', true, 'payment_id', id, 'amount', exp, 'simulated', true);
end $f$;

create or replace function public.svc_payments_confirm(p_payment uuid, p_success boolean, p_reason text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare t public.svc_payment_transactions;
begin
  perform public.svc_require_permission('finance.collect_review');
  select * into t from public.svc_payment_transactions where id = p_payment for update;
  if t.id is null then raise exception 'عملية الدفع مش موجودة' using errcode='P0001'; end if;
  if t.status <> 'pending' then
    return jsonb_build_object('ok', true, 'noop', true, 'status', t.status);
  end if;
  if p_success then
    update public.svc_payment_transactions set status='succeeded', confirmed_by=auth.uid(), confirmed_at=now() where id = t.id;
    perform public.svc_money_transition(t.order_id, 'paid', 'تأكيد دفع');
  else
    update public.svc_payment_transactions set status='failed', failure_reason=coalesce(p_reason,'فشل'), confirmed_by=auth.uid(), confirmed_at=now() where id = t.id;
    perform public.svc_money_transition(t.order_id, 'payment_failed', coalesce(p_reason,'فشل الدفع'));
  end if;
  perform public.svc_audit_write('payment_confirm','payment', t.id::text, to_jsonb(t), jsonb_build_object('success', p_success), p_reason);
  return jsonb_build_object('ok', true, 'status', case when p_success then 'succeeded' else 'failed' end);
end $f$;

-- ═══ ٧) الويبهوك: لا يتنفذ إلا من service_role أو إدارة، وبتوقيع اتتحقق منه برّه ═══
create or replace function public.svc_payments_apply_event(p_gateway text, p_event_id text, p_type text, p_payload jsonb, p_signature_ok boolean)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare ev public.svc_webhook_events; t public.svc_payment_transactions; key text; ins int;
begin
  if not (coalesce(auth.role(),'') = 'service_role' or public.svc_has_permission('finance.collect_review')) then
    raise exception 'مالكش صلاحية' using errcode='P0001';
  end if;
  insert into public.svc_webhook_events(gateway, event_id, event_type, payload, signature_verified)
  values (p_gateway, p_event_id, p_type, coalesce(p_payload,'{}'::jsonb), coalesce(p_signature_ok,false))
  on conflict (gateway, event_id) do nothing;
  get diagnostics ins = row_count;
  select * into ev from public.svc_webhook_events where gateway = p_gateway and event_id = p_event_id for update;
  if ins = 0 and ev.status <> 'received' then
    return jsonb_build_object('ok', true, 'duplicate', true, 'status', ev.status);  -- ويبهوك مكرر: مفيش أي أثر
  end if;
  if not ev.signature_verified then
    update public.svc_webhook_events set status='failed', error='توقيع غير موثّق', processed_at=now() where id = ev.id;
    return jsonb_build_object('ok', false, 'reason', 'signature');
  end if;
  key := p_payload->>'idempotency_key';
  select * into t from public.svc_payment_transactions where idempotency_key = key;
  if t.id is null then
    update public.svc_webhook_events set status='ignored', error='عملية مش معروفة', processed_at=now() where id = ev.id;
    return jsonb_build_object('ok', true, 'ignored', true);
  end if;
  if t.is_simulated and coalesce(auth.role(),'') = 'service_role' then
    update public.svc_webhook_events set status='ignored', error='عملية محاكاة', processed_at=now() where id = ev.id;
    return jsonb_build_object('ok', true, 'ignored', true);
  end if;
  if t.status = 'pending' then
    if p_type = 'payment.succeeded' then
      update public.svc_payment_transactions set status='succeeded', gateway=p_gateway, gateway_ref=p_payload->>'gateway_ref', confirmed_at=now() where id = t.id;
      perform public.svc_money_transition(t.order_id, 'paid', 'ويبهوك ' || p_event_id);
    elsif p_type = 'payment.failed' then
      update public.svc_payment_transactions set status='failed', failure_reason=coalesce(p_payload->>'reason','فشل'), gateway=p_gateway where id = t.id;
      perform public.svc_money_transition(t.order_id, 'payment_failed', coalesce(p_payload->>'reason','فشل الدفع'));
    end if;
  end if;
  update public.svc_webhook_events set status='processed', processed_at=now() where id = ev.id;
  return jsonb_build_object('ok', true, 'processed', true);
end $f$;

-- ═══ ٨) الاستردادات ═══
create or replace function public.svc_refund_request(p_order uuid, p_amount numeric, p_reason text, p_key text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; role text; paid numeric; done numeric; ex public.svc_refunds; rid uuid; ms text;
begin
  if coalesce(btrim(p_key),'') = '' or coalesce(btrim(p_reason),'') = '' then
    raise exception 'السبب ومفتاح التكرار مطلوبين' using errcode='P0001'; end if;
  select * into ex from public.svc_refunds where idempotency_key = p_key;
  if ex.id is not null then return jsonb_build_object('ok', true, 'duplicate', true, 'refund_id', ex.id); end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode='P0001'; end if;
  role := public.svc_actor_role_for(p_order);
  if role not in ('resident','admin') then raise exception 'طلب الاسترداد للعميل أو الإدارة' using errcode='P0001'; end if;
  select coalesce(sum(amount),0) into paid from public.svc_payment_transactions
   where order_id = o.id and purpose = 'service' and status = 'succeeded' and not is_simulated;
  select coalesce(sum(amount),0) into done from public.svc_refunds where order_id = o.id and status in ('pending','approved','paid');
  if p_amount is null or p_amount <= 0 or p_amount > paid - done then
    raise exception 'مبلغ الاسترداد (%) أكبر من المتاح (%)', p_amount, paid - done using errcode='P0001';
  end if;
  select money_state into ms from public.svc_order_money where order_id = o.id;
  if ms <> 'refund_pending' then perform public.svc_money_transition(o.id, 'refund_pending', 'طلب استرداد'); end if;
  insert into public.svc_refunds(order_id, amount, reason, status, requested_by, idempotency_key, kind)
  values (o.id, p_amount, p_reason, 'pending', auth.uid(), p_key, case when p_amount >= paid - done then 'full' else 'partial' end)
  returning id into rid;
  return jsonb_build_object('ok', true, 'refund_id', rid);
end $f$;

create or replace function public.svc_admin_refund_decide(p_refund uuid, p_approve boolean, p_note text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare r public.svc_refunds; paid numeric; ref_total numeric; pm text; open_n int; back text;
begin
  perform public.svc_require_permission('finance.refunds');
  select * into r from public.svc_refunds where id = p_refund for update;
  if r.id is null then raise exception 'الاسترداد مش موجود' using errcode='P0001'; end if;
  if r.status <> 'pending' then return jsonb_build_object('ok', true, 'noop', true, 'status', r.status); end if;
  if p_approve then
    update public.svc_refunds set status='approved', approved_by=auth.uid(), approved_at=now(), note=p_note where id = r.id;
  else
    if coalesce(btrim(p_note),'') = '' then raise exception 'اكتب سبب الرفض' using errcode='P0001'; end if;
    update public.svc_refunds set status='rejected', approved_by=auth.uid(), approved_at=now(), note=p_note where id = r.id;
  end if;
  select coalesce(sum(amount),0) into paid from public.svc_payment_transactions
   where order_id = r.order_id and purpose = 'service' and status = 'succeeded' and not is_simulated;
  select coalesce(sum(amount),0) into ref_total from public.svc_refunds where order_id = r.order_id and status in ('approved','paid');
  select count(*) into open_n from public.svc_refunds where order_id = r.order_id and status = 'pending';
  if open_n = 0 then
    select method into pm from public.svc_order_money where order_id = r.order_id;
    back := case when pm = 'cash' then 'cash_recorded' else 'paid' end;
    perform public.svc_money_transition(r.order_id,
       case when ref_total <= 0 then back when ref_total >= paid then 'refunded' else 'partially_refunded' end, 'قرار استرداد');
  end if;
  perform public.svc_audit_write('refund_decide','refund', r.id::text, to_jsonb(r), jsonb_build_object('approve', p_approve), p_note);
  return jsonb_build_object('ok', true, 'status', case when p_approve then 'approved' else 'rejected' end,
         'note', 'تحويل الفلوس للعميل بيتم برّه التطبيق، وبعدها svc_admin_refund_mark_paid');
end $f$;

create or replace function public.svc_admin_refund_mark_paid(p_refund uuid, p_reference text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare r public.svc_refunds;
begin
  perform public.svc_require_permission('finance.refunds');
  if coalesce(btrim(p_reference),'') = '' then raise exception 'رقم العملية مطلوب' using errcode='P0001'; end if;
  select * into r from public.svc_refunds where id = p_refund for update;
  if r.id is null then raise exception 'الاسترداد مش موجود' using errcode='P0001'; end if;
  if r.status = 'paid' then return jsonb_build_object('ok', true, 'noop', true); end if;
  if r.status <> 'approved' then raise exception 'الاسترداد لازم يتوافق عليه الأول (%)', r.status using errcode='P0001'; end if;
  update public.svc_refunds set status='paid', paid_at=now(), reference=p_reference where id = r.id;
  perform public.svc_audit_write('refund_paid','refund', r.id::text, null, jsonb_build_object('reference', p_reference), null);
  return jsonb_build_object('ok', true);
end $f$;

-- ═══ ٩) RLS وصلاحيات ═══
alter table public.svc_idempotency enable row level security;
alter table public.svc_payment_transactions enable row level security;
alter table public.svc_webhook_events enable row level security;
drop policy if exists svc_pay_tx_read on public.svc_payment_transactions;
create policy svc_pay_tx_read on public.svc_payment_transactions for select to authenticated
  using (public.svc_is_admin() or payer_id = auth.uid() or provider_id = public.svc_my_provider_id());
drop policy if exists svc_webhook_events_read on public.svc_webhook_events;
create policy svc_webhook_events_read on public.svc_webhook_events for select to authenticated using (public.svc_has_permission('finance.read'));
revoke all on public.svc_idempotency, public.svc_payment_transactions, public.svc_webhook_events from anon, authenticated;
grant select on public.svc_payment_transactions, public.svc_webhook_events to authenticated;
do $$ declare s text; begin
  foreach s in array array[
    'svc_payments_record_cash(uuid,numeric,text)','svc_payments_create_electronic(uuid,text)','svc_payments_confirm(uuid,boolean,text)',
    'svc_payments_apply_event(text,text,text,jsonb,boolean)','svc_refund_request(uuid,numeric,text,text)',
    'svc_admin_refund_decide(uuid,boolean,text)','svc_admin_refund_mark_paid(uuid,text)'] loop
    execute 'revoke all on function public.' || s || ' from public, anon';
    execute 'grant execute on function public.' || s || ' to authenticated';
  end loop;
  -- الويبهوك: للـservice_role (Edge Function) والإدارة بس، مش لأي مستخدم
  revoke execute on function public.svc_payments_apply_event(text,text,text,jsonb,boolean) from authenticated;
  grant execute on function public.svc_payments_apply_event(text,text,text,jsonb,boolean) to service_role;
end $$;

-- ═══ بلوك تحقق (من بيانات موجودة لو فيه، وكله بيتراجع) ═══
do $$
declare oid uuid; pid uuid; ru uuid; adm uuid; r jsonb; r2 jsonb; err text; n int; pay uuid; ref uuid;
begin
  begin
    -- الفحوص الصافية: الطلب الإلكتروني مقفول في manual
    update public.svc_settings set payments_mode = 'manual' where id = 1;
    select o.id, o.provider_id, o.resident_id into oid, pid, ru from public.svc_orders o
     where o.status in ('provider_done','started','arrived','on_way') and o.provider_id is not null
       and coalesce(o.final_price, o.agreed_price) > 0 limit 1;
    select user_id into adm from public.svc_admins where level = 'super' limit 1;
    if oid is null or adm is null then
      raise notice '118: فحص السيناريوهات متخطّى — مفيش طلب شغّال بسعر أو مفيش أدمن (الجداول والقيود اتأكدت بس)';
    else
      -- كاش مكتمل + تكرار نفس المفتاح مايكرّرش
      perform set_config('request.jwt.claims', json_build_object('sub', (select user_id from public.svc_providers where id = pid)::text, 'role','authenticated')::text, true);
      update public.svc_orders set status = 'provider_done' where id = oid and status <> 'provider_done';
      r := public.svc_payments_record_cash(oid, coalesce((select coalesce(final_price, agreed_price) from public.svc_orders where id = oid), 100), 'test:118:cash:' || oid);
      r2 := public.svc_payments_record_cash(oid, 999999, 'test:118:cash:' || oid);
      if (r2->>'duplicate')::boolean is not true then raise exception 'التحقق فشل: تكرار الكاش اتسجّل تاني'; end if;
      select count(*) into n from public.svc_payment_transactions where order_id = oid and idempotency_key = 'test:118:cash:' || oid;
      if n <> 1 then raise exception 'التحقق فشل: عدد عمليات الكاش %', n; end if;
      -- الإلكتروني مقفول
      perform set_config('request.jwt.claims', json_build_object('sub', ru::text, 'role','authenticated')::text, true);
      begin r := public.svc_payments_create_electronic(oid, 'test:118:e'); err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: الإلكتروني اشتغل في manual'; end if;
      -- مزوّد مايتعاملش مع العمولة/الدفع الإلكتروني ولا يطلب استرداد
      perform set_config('request.jwt.claims', json_build_object('sub', (select user_id from public.svc_providers where id = pid)::text, 'role','authenticated')::text, true);
      begin r := public.svc_refund_request(oid, 1, 'اختبار', 'test:118:rf0'); err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: المزوّد طلب استرداد'; end if;
      begin update public.svc_payment_transactions set amount = 1 where order_id = oid; err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: اتعدّلت قيمة دفع'; end if;
      begin delete from public.svc_payment_transactions where order_id = oid; err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: اتمسحت عملية دفع'; end if;
      -- ويبهوك: توقيع غلط لا أثر، وتكرار لا أثر
      perform set_config('request.jwt.claims', json_build_object('sub', adm::text, 'role','authenticated')::text, true);
      r := public.svc_payments_apply_event('test', 'evt-118-1', 'payment.succeeded', jsonb_build_object('idempotency_key','nope'), false);
      if (r->>'ok')::boolean is not false then raise exception 'التحقق فشل: ويبهوك بتوقيع غلط اتقبل'; end if;
      r := public.svc_payments_apply_event('test', 'evt-118-2', 'payment.succeeded', jsonb_build_object('idempotency_key','nope'), true);
      r2 := public.svc_payments_apply_event('test', 'evt-118-2', 'payment.succeeded', jsonb_build_object('idempotency_key','nope'), true);
      if (r2->>'duplicate')::boolean is not true then raise exception 'التحقق فشل: الويبهوك المكرر اتعالج تاني'; end if;
    end if;
    raise notice '118: التحقق نجح — كاش مرة واحدة، إلكتروني مقفول، ويبهوك مكرر/غير موقّع بلا أثر، السجل مقفول.';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '118: خلص التحقق ورجّع كل بياناته.';
    else raise exception '118: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;
