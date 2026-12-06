-- 113_wallet.sql — المحفظة وبوابة الدفع: القاعدة كاملة، **مقفولة** بعلم واحد.
--
-- الفكرة: الجداول والدوال جاهزة، وكلها بترمي «المحفظة مش مفعّلة» طول ما
-- `svc_settings.wallet_enabled = false` (القيمة الافتراضية). مفيش أي حاجة بتتفعّل لوحدها،
-- ومفيش أي حركة فلوس ممكنة قبل ما العلم يتفتح بقرار.
--
-- **مفيش أي عمود أو دالة قديمة اتغيّرت.** كل الدوال هنا جديدة، وكلها SECURITY DEFINER.
-- **كل تغيير في الرصيد بيمر من `svc_wallet_apply` بس** — بترانزاكشن وقفل على صف المحفظة،
-- وبترفض أي رصيد سالب، وبتستخدم مفتاح تكرار يمنع الحركة المزدوجة.
--
-- حدود محمد (٦ ديسمبر): شحن ١٠٠ بلا سقف · سحب ١٠٠ وطلب واحد كل أسبوع ·
-- عمولة ١٠٪ من المتفق عليه بلا سقف · أول ٣ شغلانات مجانًا (شغالة بالفعل في 108).
--
-- المحفظة لكل مستخدم في الجدول (user_id)، لكن دوال المستخدم بتقبل **المزوّدين بس** دلوقتي.
-- لو محمد قرر يفتحها للعملاء كمان، الشرط بيتشال من `svc_wallet_guard_user` بس.

begin;

-- ═══ ٠) العلم ═══
alter table public.svc_settings add column if not exists wallet_enabled boolean not null default false;

create or replace function public.svc_wallet_enabled()
returns boolean
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
  select coalesce((select s.wallet_enabled from public.svc_settings s where s.id = 1), false);
$function$;

create or replace function public.svc_wallet_guard()
returns void
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  if not public.svc_wallet_enabled() then
    raise exception 'المحفظة مش مفعّلة' using errcode = 'P0001';
  end if;
end $function$;

-- للدوال اللي بيستخدمها المزوّد/المستخدم
create or replace function public.svc_wallet_guard_user()
returns void
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  perform public.svc_wallet_guard();
  if public.svc_my_provider_id() is null then
    raise exception 'المحفظة للمزوّدين بس دلوقتي' using errcode = 'P0001';
  end if;
end $function$;

-- ═══ ١) الجداول ═══
create table if not exists public.svc_wallets (
  user_id    uuid primary key references public.svc_profiles(user_id) on delete cascade,
  balance    numeric(12,2) not null default 0,
  currency   text not null default 'EGP',
  is_frozen  boolean not null default false,
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  constraint svc_wallets_balance_chk check (balance >= 0)
);

create table if not exists public.svc_wallet_txns (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null references public.svc_wallets(user_id) on delete cascade,
  kind            text not null,
  direction       text not null,
  amount          numeric(12,2) not null,
  balance_after   numeric(12,2) not null,
  status          text not null default 'posted',
  ref_type        text,
  ref_id          uuid,
  idempotency_key text not null,
  note            text,
  created_by      uuid,
  created_at      timestamptz not null default now(),
  constraint svc_wallet_txns_kind_chk check (kind in ('deposit','commission','withdrawal','refund','penalty','adjust')),
  constraint svc_wallet_txns_dir_chk check (direction in ('credit','debit')),
  constraint svc_wallet_txns_amount_chk check (amount > 0),
  constraint svc_wallet_txns_status_chk check (status in ('posted','reversed')),
  constraint svc_wallet_txns_idem_uq unique (idempotency_key)
);

create table if not exists public.svc_wallet_deposits (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.svc_profiles(user_id) on delete cascade,
  amount        numeric(12,2) not null,
  method        text not null,
  reference     text not null,
  proof_path    text not null,
  status        text not null default 'pending',
  reject_reason text,
  reviewed_by   uuid,
  reviewed_at   timestamptz,
  created_at    timestamptz not null default now(),
  constraint svc_wallet_deposits_amount_chk check (amount >= 100),
  constraint svc_wallet_deposits_method_chk check (method in ('vodafone_cash','instapay','bank_transfer')),
  constraint svc_wallet_deposits_status_chk check (status in ('pending','approved','rejected')),
  constraint svc_wallet_deposits_ref_uq unique (method, reference)
);

create table if not exists public.svc_wallet_withdrawals (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.svc_profiles(user_id) on delete cascade,
  amount        numeric(12,2) not null,
  method        text not null,
  note          text,
  status        text not null default 'pending',
  reject_reason text,
  reviewed_by   uuid,
  reviewed_at   timestamptz,
  created_at    timestamptz not null default now(),
  constraint svc_wallet_withdrawals_amount_chk check (amount >= 100),
  constraint svc_wallet_withdrawals_method_chk check (method in ('vodafone_cash','instapay','bank_transfer')),
  constraint svc_wallet_withdrawals_status_chk check (status in ('pending','approved','rejected','paid'))
);

create index if not exists svc_wallet_txns_user_idx      on public.svc_wallet_txns(user_id, created_at desc);
create index if not exists svc_wallet_txns_ref_idx       on public.svc_wallet_txns(ref_type, ref_id);
create index if not exists svc_wallet_deposits_status_idx on public.svc_wallet_deposits(status, created_at desc);
create index if not exists svc_wallet_deposits_user_idx   on public.svc_wallet_deposits(user_id, created_at desc);
create index if not exists svc_wallet_withdrawals_status_idx on public.svc_wallet_withdrawals(status, created_at desc);
create index if not exists svc_wallet_withdrawals_user_idx   on public.svc_wallet_withdrawals(user_id, created_at desc);

-- قراءة بس، وصاحب المحفظة أو الأدمن
alter table public.svc_wallets enable row level security;
alter table public.svc_wallet_txns enable row level security;
alter table public.svc_wallet_deposits enable row level security;
alter table public.svc_wallet_withdrawals enable row level security;

drop policy if exists svc_wallets_read on public.svc_wallets;
create policy svc_wallets_read on public.svc_wallets
  for select to authenticated using (user_id = auth.uid() or public.svc_is_admin());

drop policy if exists svc_wallet_txns_read on public.svc_wallet_txns;
create policy svc_wallet_txns_read on public.svc_wallet_txns
  for select to authenticated using (user_id = auth.uid() or public.svc_is_admin());

drop policy if exists svc_wallet_deposits_read on public.svc_wallet_deposits;
create policy svc_wallet_deposits_read on public.svc_wallet_deposits
  for select to authenticated using (user_id = auth.uid() or public.svc_is_admin());

drop policy if exists svc_wallet_withdrawals_read on public.svc_wallet_withdrawals;
create policy svc_wallet_withdrawals_read on public.svc_wallet_withdrawals
  for select to authenticated using (user_id = auth.uid() or public.svc_is_admin());

grant select on public.svc_wallets to authenticated;
grant select on public.svc_wallet_txns to authenticated;
grant select on public.svc_wallet_deposits to authenticated;
grant select on public.svc_wallet_withdrawals to authenticated;

-- ═══ ٢) نواة الرصيد: المكان الوحيد اللي بيغيّر الرصيد ═══
create or replace function public.svc_wallet_apply(
  p_user uuid, p_kind text, p_direction text, p_amount numeric, p_idem text,
  p_ref_type text default null, p_ref_id uuid default null, p_note text default null)
returns numeric
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare w public.svc_wallets; bal numeric;
begin
  if p_user is null then raise exception 'مستخدم غير محدد' using errcode = 'P0001'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'المبلغ لازم يكون أكبر من صفر' using errcode = 'P0001'; end if;
  if p_direction not in ('credit','debit') then raise exception 'اتجاه غير معروف' using errcode = 'P0001'; end if;
  if coalesce(btrim(p_idem), '') = '' then raise exception 'مفتاح التكرار مطلوب' using errcode = 'P0001'; end if;

  insert into public.svc_wallets(user_id) values (p_user) on conflict (user_id) do nothing;
  select * into w from public.svc_wallets where user_id = p_user for update;
  if w.user_id is null then raise exception 'المحفظة مش موجودة' using errcode = 'P0001'; end if;

  -- حركة بنفس المفتاح اتعملت قبل كده؟ مفيش أي تغيير
  if exists (select 1 from public.svc_wallet_txns where idempotency_key = p_idem) then
    return w.balance;
  end if;

  if w.is_frozen then raise exception 'المحفظة متجمدة' using errcode = 'P0001'; end if;

  bal := case when p_direction = 'credit' then w.balance + p_amount else w.balance - p_amount end;
  if bal < 0 then raise exception 'الرصيد مش كافي — اشحن الأول' using errcode = 'P0001'; end if;

  update public.svc_wallets set balance = bal, updated_at = now() where user_id = p_user;

  insert into public.svc_wallet_txns(user_id, kind, direction, amount, balance_after, ref_type, ref_id, idempotency_key, note, created_by)
  values (p_user, p_kind, p_direction, p_amount, bal, p_ref_type, p_ref_id, p_idem, p_note, auth.uid());

  return bal;
end $function$;

revoke all on function public.svc_wallet_apply(uuid, text, text, numeric, text, text, uuid, text) from public;
revoke all on function public.svc_wallet_apply(uuid, text, text, numeric, text, text, uuid, text) from authenticated;

-- ═══ ٣) دوال المستخدم ═══
create or replace function public.svc_wallet_my()
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare uid uuid := auth.uid(); w public.svc_wallets;
begin
  perform public.svc_wallet_guard_user();
  select * into w from public.svc_wallets where user_id = uid;
  return jsonb_build_object(
    'enabled', true,
    'balance', coalesce(w.balance, 0),
    'currency', coalesce(w.currency, 'EGP'),
    'is_frozen', coalesce(w.is_frozen, false),
    'pending_deposits', (select count(*) from public.svc_wallet_deposits where user_id = uid and status = 'pending'),
    'pending_withdrawals', (select count(*) from public.svc_wallet_withdrawals where user_id = uid and status = 'pending'),
    'recent', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', t.id, 'kind', t.kind, 'direction', t.direction, 'amount', t.amount,
               'balance_after', t.balance_after, 'note', t.note, 'created_at', t.created_at)
             order by t.created_at desc)
        from (select * from public.svc_wallet_txns where user_id = uid order by created_at desc limit 20) t), '[]'::jsonb)
  );
end $function$;

create or replace function public.svc_wallet_request_deposit(
  p_amount numeric, p_method text, p_reference text, p_proof_path text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare uid uuid := auth.uid(); d public.svc_wallet_deposits;
begin
  perform public.svc_wallet_guard_user();
  if p_amount is null or p_amount < 100 then
    raise exception 'أقل مبلغ للشحن ١٠٠ جنيه' using errcode = 'P0001';
  end if;
  if p_method is null or p_method not in ('vodafone_cash','instapay','bank_transfer') then
    raise exception 'وسيلة دفع غير معروفة' using errcode = 'P0001';
  end if;
  if coalesce(btrim(p_reference), '') = '' then raise exception 'رقم العملية مطلوب' using errcode = 'P0001'; end if;
  if coalesce(btrim(p_proof_path), '') = '' then raise exception 'صورة الإيصال مطلوبة' using errcode = 'P0001'; end if;

  begin
    insert into public.svc_wallet_deposits(user_id, amount, method, reference, proof_path)
    values (uid, p_amount, p_method, btrim(p_reference), p_proof_path)
    returning * into d;
  exception when unique_violation then
    raise exception 'رقم العملية ده مستخدم قبل كده' using errcode = 'P0001';
  end;

  return jsonb_build_object('ok', true, 'deposit_id', d.id, 'status', d.status, 'amount', d.amount);
end $function$;

create or replace function public.svc_wallet_request_withdrawal(p_amount numeric, p_method text, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare uid uuid := auth.uid(); w public.svc_wallets; wd public.svc_wallet_withdrawals; last_at timestamptz;
begin
  perform public.svc_wallet_guard_user();
  if p_amount is null or p_amount < 100 then
    raise exception 'أقل مبلغ للسحب ١٠٠ جنيه' using errcode = 'P0001';
  end if;
  if p_method is null or p_method not in ('vodafone_cash','instapay','bank_transfer') then
    raise exception 'وسيلة استلام غير معروفة' using errcode = 'P0001';
  end if;

  select * into w from public.svc_wallets where user_id = uid;
  if coalesce(w.balance, 0) < p_amount then
    raise exception 'الرصيد مش كافي — رصيدك % جنيه', coalesce(w.balance, 0) using errcode = 'P0001';
  end if;
  if coalesce(w.is_frozen, false) then raise exception 'المحفظة متجمدة' using errcode = 'P0001'; end if;

  -- طلب سحب واحد كل أسبوع
  select max(created_at) into last_at
    from public.svc_wallet_withdrawals
   where user_id = uid and status in ('pending','approved','paid');
  if last_at is not null and last_at > now() - interval '7 days' then
    raise exception 'مسموح بطلب سحب واحد كل أسبوع — آخر طلب كان %', to_char(last_at, 'YYYY-MM-DD')
      using errcode = 'P0001';
  end if;

  insert into public.svc_wallet_withdrawals(user_id, amount, method, note)
  values (uid, p_amount, p_method, p_note)
  returning * into wd;

  return jsonb_build_object('ok', true, 'withdrawal_id', wd.id, 'status', wd.status, 'amount', wd.amount);
end $function$;

-- ═══ ٤) دوال الإدارة ═══
create or replace function public.svc_admin_wallet_deposits(p_status text default 'pending')
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  perform public.svc_wallet_guard();
  perform public.svc_require_permission('finance.collect_review');
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', d.id, 'user_id', d.user_id, 'full_name', pr.full_name, 'phone', pr.phone,
             'amount', d.amount, 'method', d.method, 'reference', d.reference,
             'proof_path', d.proof_path, 'status', d.status, 'created_at', d.created_at,
             'reviewed_by', d.reviewed_by, 'reviewed_at', d.reviewed_at, 'reject_reason', d.reject_reason)
           order by d.created_at desc)
      from public.svc_wallet_deposits d
      left join public.svc_profiles pr on pr.user_id = d.user_id
     where p_status is null or d.status = p_status), '[]'::jsonb);
end $function$;

create or replace function public.svc_admin_approve_deposit(p_id uuid, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare d public.svc_wallet_deposits; bal numeric;
begin
  perform public.svc_wallet_guard();
  perform public.svc_require_permission('finance.collect_review');
  select * into d from public.svc_wallet_deposits where id = p_id for update;
  if d.id is null then raise exception 'طلب الشحن مش موجود' using errcode = 'P0001'; end if;
  if d.status <> 'pending' then raise exception 'الطلب ده اتراجع قبل كده (%)', d.status using errcode = 'P0001'; end if;

  update public.svc_wallet_deposits
     set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
   where id = d.id;

  bal := public.svc_wallet_apply(d.user_id, 'deposit', 'credit', d.amount,
           'dep:' || d.id::text, 'deposit', d.id, coalesce(p_note, 'اعتماد شحن'));

  return jsonb_build_object('ok', true, 'deposit_id', d.id, 'balance', bal);
end $function$;

create or replace function public.svc_admin_reject_deposit(p_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare d public.svc_wallet_deposits;
begin
  perform public.svc_wallet_guard();
  perform public.svc_require_permission('finance.collect_review');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'سبب الرفض مطلوب' using errcode = 'P0001'; end if;
  select * into d from public.svc_wallet_deposits where id = p_id for update;
  if d.id is null then raise exception 'طلب الشحن مش موجود' using errcode = 'P0001'; end if;
  if d.status <> 'pending' then raise exception 'الطلب ده اتراجع قبل كده (%)', d.status using errcode = 'P0001'; end if;
  update public.svc_wallet_deposits
     set status = 'rejected', reject_reason = btrim(p_reason), reviewed_by = auth.uid(), reviewed_at = now()
   where id = d.id;
  return jsonb_build_object('ok', true, 'deposit_id', d.id, 'status', 'rejected');
end $function$;

create or replace function public.svc_admin_withdrawals(p_status text default 'pending')
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  perform public.svc_wallet_guard();
  perform public.svc_require_permission('finance.payouts');
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', w.id, 'user_id', w.user_id, 'full_name', pr.full_name, 'phone', pr.phone,
             'amount', w.amount, 'method', w.method, 'note', w.note, 'status', w.status,
             'created_at', w.created_at, 'reviewed_by', w.reviewed_by, 'reviewed_at', w.reviewed_at,
             'balance', (select balance from public.svc_wallets where user_id = w.user_id))
           order by w.created_at desc)
      from public.svc_wallet_withdrawals w
      left join public.svc_profiles pr on pr.user_id = w.user_id
     where p_status is null or w.status = p_status), '[]'::jsonb);
end $function$;

create or replace function public.svc_admin_approve_withdrawal(p_id uuid, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare w public.svc_wallet_withdrawals; bal numeric;
begin
  perform public.svc_wallet_guard();
  perform public.svc_require_permission('finance.payouts');
  select * into w from public.svc_wallet_withdrawals where id = p_id for update;
  if w.id is null then raise exception 'طلب السحب مش موجود' using errcode = 'P0001'; end if;
  if w.status <> 'pending' then raise exception 'الطلب ده اتراجع قبل كده (%)', w.status using errcode = 'P0001'; end if;

  -- الخصم الأول: لو الرصيد مش كافي بيفشل والطلب يفضل pending
  bal := public.svc_wallet_apply(w.user_id, 'withdrawal', 'debit', w.amount,
           'wd:' || w.id::text, 'withdrawal', w.id, coalesce(p_note, 'سحب معتمد'));

  update public.svc_wallet_withdrawals
     set status = 'paid', reviewed_by = auth.uid(), reviewed_at = now()
   where id = w.id;

  return jsonb_build_object('ok', true, 'withdrawal_id', w.id, 'balance', bal);
end $function$;

create or replace function public.svc_admin_reject_withdrawal(p_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare w public.svc_wallet_withdrawals;
begin
  perform public.svc_wallet_guard();
  perform public.svc_require_permission('finance.payouts');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'سبب الرفض مطلوب' using errcode = 'P0001'; end if;
  select * into w from public.svc_wallet_withdrawals where id = p_id for update;
  if w.id is null then raise exception 'طلب السحب مش موجود' using errcode = 'P0001'; end if;
  if w.status <> 'pending' then raise exception 'الطلب ده اتراجع قبل كده (%)', w.status using errcode = 'P0001'; end if;
  update public.svc_wallet_withdrawals
     set status = 'rejected', reject_reason = btrim(p_reason), reviewed_by = auth.uid(), reviewed_at = now()
   where id = w.id;
  return jsonb_build_object('ok', true, 'withdrawal_id', w.id, 'status', 'rejected');
end $function$;

-- ═══ ٥) خصم العمولة من المحفظة (لما الدفع على المحادثة يرجع) ═══
create or replace function public.svc_wallet_charge_commission(p_order uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare o public.svc_orders; jid uuid; c public.svc_commissions; u uuid; bal numeric;
begin
  perform public.svc_wallet_guard();
  -- 113: تحريك فلوس من محفظة مزوّد — للمالية بس، ومش مفتوحة لأي مستخدم
  perform public.svc_require_permission('finance.collect_review');
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  select id into jid from public.svc_jobs where order_id = o.id;
  select * into c from public.svc_commissions where job_id = jid;
  if c.id is null then raise exception 'مفيش عمولة مسجلة على الطلب ده' using errcode = 'P0001'; end if;
  if c.status = 'waived' or coalesce(c.amount, 0) = 0 then
    return jsonb_build_object('ok', true, 'charged', false, 'reason', 'الشغلانة دي مجانية');
  end if;
  if c.status in ('collected', 'settled', 'partially_settled') then
    return jsonb_build_object('ok', true, 'charged', false, 'reason', 'العمولة محصّلة بالفعل');
  end if;

  select p.user_id into u from public.svc_providers p where p.id = c.provider_id;
  if u is null then raise exception 'مفيش حساب للمزوّد' using errcode = 'P0001'; end if;

  bal := public.svc_wallet_apply(u, 'commission', 'debit', c.amount,
           'comm:' || o.id::text, 'order', o.id, 'عمولة الطلب');

  update public.svc_commissions set status = 'collected' where id = c.id;

  return jsonb_build_object('ok', true, 'charged', true, 'amount', c.amount, 'balance', bal);
end $function$;

-- ═══ ٦) الصلاحيات ═══
grant execute on function public.svc_wallet_enabled() to authenticated;
grant execute on function public.svc_wallet_my() to authenticated;
grant execute on function public.svc_wallet_request_deposit(numeric, text, text, text) to authenticated;
grant execute on function public.svc_wallet_request_withdrawal(numeric, text, text) to authenticated;
grant execute on function public.svc_admin_wallet_deposits(text) to authenticated;
grant execute on function public.svc_admin_approve_deposit(uuid, text) to authenticated;
grant execute on function public.svc_admin_reject_deposit(uuid, text) to authenticated;
grant execute on function public.svc_admin_withdrawals(text) to authenticated;
grant execute on function public.svc_admin_approve_withdrawal(uuid, text) to authenticated;
grant execute on function public.svc_admin_reject_withdrawal(uuid, text) to authenticated;

revoke all on function public.svc_wallet_guard() from public;
revoke all on function public.svc_wallet_guard_user() from public;
revoke all on function public.svc_wallet_charge_commission(uuid) from public;
revoke all on function public.svc_wallet_charge_commission(uuid) from authenticated;

-- ═══ بلوك تحقق: كله في ترانزاكشن وبيرجع زي ما كان ═══
do $$
declare
  u uuid := '11111111-1111-1111-1111-111111111101';
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  sid uuid; vid uuid; p1 uuid; u1 uuid;
  minamt numeric; rate numeric; price numeric;
  r jsonb; err text; bal numeric; need int; i int;
  did uuid; did2 uuid; wid uuid;
  o jsonb; oid uuid; q jsonb; qa uuid; jid uuid; camt numeric;
begin
  begin
    update public.svc_settings set max_orders_per_day = 100 where id = 1;
    select coalesce(min_order_amount,150) into minamt from public.svc_settings where id = 1;
    rate := public.svc_commission_rate();
    select sv.id into sid from public.svc_services sv
      join public.svc_categories c on c.id = sv.category_id
     where sv.is_active and c.status = 'active' order by sv.name_ar limit 1;
    select v.id into vid from public.svc_villages v
      join public.svc_areas a on a.id = v.area_id
     where v.is_active and a.is_open order by v.name_ar limit 1;
    select p.id, p.user_id into p1, u1 from public.svc_providers p
     where p.verification_status = 'approved' and p.user_id is not null
     order by p.is_test, p.created_at limit 1;
    if sid is null or vid is null or p1 is null then
      raise notice '113: التحقق متخطّى — ناقص خدمة/قرية مفتوحة/مزوّد';
      raise exception using errcode = 'P0001', message = '__OK__';
    end if;

    -- ١. العلم مقفول = كل حاجة مرفوضة
    if public.svc_wallet_enabled() then raise exception 'التحقق فشل: العلم مفتوح من الأول'; end if;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_wallet_my();
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%المحفظة مش مفعّلة%' then raise exception 'التحقق فشل: المحفظة مقفولة والقراءة اشتغلت (%)', err; end if;
    begin
      r := public.svc_wallet_request_deposit(500, 'vodafone_cash', 'REF-113-OFF', 'p.jpg');
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%المحفظة مش مفعّلة%' then raise exception 'التحقق فشل: شحن والمحفظة مقفولة (%)', err; end if;

    -- ٢. نفتح العلم (جوّه الترانزاكشن بس)
    update public.svc_settings set wallet_enabled = true where id = 1;

    -- ٣. العميل ممنوع دلوقتي
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_wallet_my();
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%للمزوّدين بس%' then raise exception 'التحقق فشل: عميل فتح محفظة (%)', err; end if;

    -- ٤. شحن أقل من ١٠٠ مرفوض
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_wallet_request_deposit(99, 'vodafone_cash', 'REF-113-SMALL', 'p.jpg');
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%أقل مبلغ للشحن%' then raise exception 'التحقق فشل: شحن ٩٩ مرّ (%)', err; end if;

    -- ٥. شحن ٥٠٠ → اعتماد → الرصيد ٥٠٠
    r := public.svc_wallet_request_deposit(500, 'vodafone_cash', 'REF-113-A', 'proof/113a.jpg');
    did := (r->>'deposit_id')::uuid;
    begin
      r := public.svc_wallet_request_deposit(500, 'vodafone_cash', 'REF-113-A', 'proof/113a.jpg');
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%مستخدم قبل كده%' then raise exception 'التحقق فشل: نفس رقم العملية اتقبل (%)', err; end if;

    perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
    r := public.svc_admin_approve_deposit(did, 'اعتماد تحقق 113');
    bal := (r->>'balance')::numeric;
    if bal <> 500 then raise exception 'التحقق فشل: الرصيد بعد الاعتماد % مش ٥٠٠', bal; end if;
    begin
      r := public.svc_admin_approve_deposit(did);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%قبل كده%' then raise exception 'التحقق فشل: اعتماد مرتين مرّ (%)', err; end if;

    -- ٦. شحن مرفوض مبيغيّرش الرصيد
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    r := public.svc_wallet_request_deposit(300, 'instapay', 'REF-113-B', 'proof/113b.jpg');
    did2 := (r->>'deposit_id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
    r := public.svc_admin_reject_deposit(did2, 'الإيصال مش واضح');
    if (select balance from public.svc_wallets where user_id = u1) <> 500 then
      raise exception 'التحقق فشل: رفض الشحن غيّر الرصيد';
    end if;

    -- ٧. سحب أقل من ١٠٠ مرفوض
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_wallet_request_withdrawal(50, 'instapay', null);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%أقل مبلغ للسحب%' then raise exception 'التحقق فشل: سحب ٥٠ مرّ (%)', err; end if;

    -- ٨. سحب ٢٠٠ → اعتماد → الرصيد ٣٠٠
    r := public.svc_wallet_request_withdrawal(200, 'instapay', 'سحب تجربة 113');
    wid := (r->>'withdrawal_id')::uuid;
    begin
      r := public.svc_wallet_request_withdrawal(100, 'instapay', null);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%واحد كل أسبوع%' then raise exception 'التحقق فشل: سحبين في نفس الأسبوع (%)', err; end if;

    perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
    r := public.svc_admin_approve_withdrawal(wid, 'تحويل تجربة');
    bal := (r->>'balance')::numeric;
    if bal <> 300 then raise exception 'التحقق فشل: الرصيد بعد السحب % مش ٣٠٠', bal; end if;
    begin
      r := public.svc_admin_approve_withdrawal(wid);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%قبل كده%' then raise exception 'التحقق فشل: اعتماد سحب مرتين مرّ (%)', err; end if;

    -- ٩. مفيش رصيد سالب
    begin
      perform public.svc_wallet_apply(u1, 'adjust', 'debit', 99999, 'test:113:overdraft', null, null, 'محاولة سحب أكبر من الرصيد');
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%الرصيد مش كافي%' then raise exception 'التحقق فشل: سحب أكبر من الرصيد مرّ (%)', err; end if;

    -- ١٠. خصم العمولة: نكمّل الشريحة المجانية الأول
    need := greatest(0, 3 - (select count(*) from public.svc_commissions where provider_id = p1));
    for i in 1..need loop
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      o := public.svc_create_order(sid, 'تحقق 113: شريحة ' || i, vid, null, null, null, null, array[p1]);
      oid := (o->>'id')::uuid;
      perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
      q := public.svc_submit_quote(oid, minamt + 100);
      qa := (q->>'id')::uuid;
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      r := public.svc_accept_quote(qa);
      select id into jid from public.svc_jobs where order_id = oid;
      perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
      perform public.svc_job_set_status(jid, 'in_progress');
      perform public.svc_job_set_status(jid, 'provider_done');
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      r := public.svc_confirm_completion(oid);
    end loop;

    -- ١١. شغلانة مدفوعة → خصم العمولة من المحفظة مرة واحدة بس
    price := 1000;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 113: عمولة مدفوعة', vid, null, null, null, null, array[p1]);
    oid := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid, price);
    qa := (q->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);
    select id into jid from public.svc_jobs where order_id = oid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    perform public.svc_job_set_status(jid, 'in_progress');
    perform public.svc_job_set_status(jid, 'provider_done');
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_confirm_completion(oid);
    select amount into camt from public.svc_commissions where job_id = jid;
    if camt <> round(price * rate, 2) then raise exception 'التحقق فشل: العمولة % مش %', camt, round(price * rate, 2); end if;

    perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
    r := public.svc_wallet_charge_commission(oid);
    if (r->>'charged')::boolean is not true then raise exception 'التحقق فشل: العمولة ماتخصمتش (%)', r::text; end if;
    bal := (r->>'balance')::numeric;
    if bal <> 300 - camt then raise exception 'التحقق فشل: الرصيد بعد خصم العمولة % مش %', bal, 300 - camt; end if;
    if (select status from public.svc_commissions where job_id = jid) <> 'collected' then
      raise exception 'التحقق فشل: حالة العمولة ماتغيّرتش لـcollected';
    end if;
    r := public.svc_wallet_charge_commission(oid);
    if (r->>'charged')::boolean is not false then raise exception 'التحقق فشل: العمولة اتخصمت مرتين!'; end if;
    if (select balance from public.svc_wallets where user_id = u1) <> 300 - camt then
      raise exception 'التحقق فشل: الرصيد اتغيّر في المحاولة التانية';
    end if;

    -- ١٢. العلم يتقفل تاني → مفيش أي حركة
    update public.svc_settings set wallet_enabled = false where id = 1;
    begin
      r := public.svc_wallet_charge_commission(oid);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%المحفظة مش مفعّلة%' then raise exception 'التحقق فشل: قفل العلم مامنعش الحركة (%)', err; end if;

    raise notice '113: التحقق نجح — العلم بيمنع كل حاجة، الحدود مضبوطة، الرصيد مابينزلش تحت الصفر، والعمولة بتتخصم مرة واحدة.';
    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm = '__OK__' then
      raise notice '113: خلص التحقق ورجّع كل بياناته (مفيش أي صف اتسجل).';
    else
      raise exception '113: التحقق فشل — %', sqlerrm;
    end if;
  end;
end $$;

commit;
