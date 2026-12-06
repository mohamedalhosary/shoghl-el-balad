-- 120_refund_reversal_violations_reconcile.sql
--   أ) عكس العمولة عند الاسترداد (قاعدة الإدارة) + مستحقات على المزوّد بدل رصيد سالب
--   ب) مخالفات بمراجعة بشرية وإجراءات متدرجة (مفيش أي أثر مالي تلقائي ولا إيقاف تلقائي)
--   ج) دالة المطابقة (Reconciliation)
--   د) منع حذف السجلات المالية الموجودة
--
-- ▶ لتفعيل فرض مصفوفة انتقالات الطلب (بعد مراجعة سجل المخالفات) — أمر واحد، من غير ملف جديد:
--      update public.svc_settings set lifecycle_enforce = true where id = 1;
--   ولمعرفة المخالفات المسجلة قبل التفعيل:
--      select from_status, to_status, actor_role, count(*) from public.svc_order_events
--       where event_type = 'status_violation' group by 1,2,3 order by 4 desc;
--
-- يحتاج 116 و117 و118 و119 منفّذين. من غير ID ثابت.

begin;

-- ═══ أ) مستحقات على المزوّد (بدل رصيد سالب) ═══
create table if not exists public.svc_provider_receivables (
  id          uuid primary key default gen_random_uuid(),
  provider_id uuid not null references public.svc_providers(id) on delete restrict,
  order_id    uuid references public.svc_orders(id) on delete restrict,
  refund_id   uuid references public.svc_refunds(id) on delete restrict,
  amount      numeric(12,2) not null,
  status      text not null default 'open',
  reason      text not null,
  created_at  timestamptz not null default now(),
  settled_at  timestamptz,
  settled_by  uuid,
  constraint svc_provider_receivables_amount_chk check (amount > 0),
  constraint svc_provider_receivables_status_chk check (status in ('open','settled','waived'))
);
create unique index if not exists svc_provider_receivables_refund_uq on public.svc_provider_receivables(refund_id) where refund_id is not null;

create or replace function public.svc_receivables_guard()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if tg_op = 'DELETE' then raise exception 'المستحقات مابتتمسحش' using errcode='P0001'; end if;
  if (new.provider_id, new.order_id, new.refund_id, new.amount, new.reason) is distinct from
     (old.provider_id, old.order_id, old.refund_id, old.amount, old.reason) then
    raise exception 'قيمة المستحق مابتتعدلش' using errcode='P0001'; end if;
  if old.status <> 'open' and new.status is distinct from old.status then
    raise exception 'المستحق اتقفل خلاص' using errcode='P0001'; end if;
  return new;
end $f$;
drop trigger if exists svc_receivables_guard_trg on public.svc_provider_receivables;
create trigger svc_receivables_guard_trg before update or delete on public.svc_provider_receivables
  for each row execute function public.svc_receivables_guard();

-- المديونية = عمولات معلّقة + مستحقات مفتوحة (نفس الاسم والتوقيع، بتضيف بند)
create or replace function public.svc_provider_debt(p_provider uuid)
returns numeric language sql stable security definer set search_path to 'public','pg_temp' as $f$
  select coalesce((select sum(c.amount) from public.svc_commissions c
                    where c.provider_id = p_provider and c.status in ('pending','invoiced') and c.amount > 0), 0)
       + coalesce((select sum(r.amount) from public.svc_provider_receivables r
                    where r.provider_id = p_provider and r.status = 'open'), 0);
$f$;

create or replace function public.svc_admin_receivable_settle(p_id uuid, p_waive boolean, p_note text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare r public.svc_provider_receivables;
begin
  perform public.svc_require_permission('finance.refunds');
  if coalesce(btrim(p_note),'') = '' then raise exception 'اكتب السبب' using errcode='P0001'; end if;
  select * into r from public.svc_provider_receivables where id = p_id for update;
  if r.id is null then raise exception 'المستحق مش موجود' using errcode='P0001'; end if;
  if r.status <> 'open' then return jsonb_build_object('ok', true, 'noop', true, 'status', r.status); end if;
  update public.svc_provider_receivables set status = case when p_waive then 'waived' else 'settled' end,
         settled_at = now(), settled_by = auth.uid() where id = r.id;
  perform public.svc_audit_write('receivable_close','receivable', r.id::text, to_jsonb(r), jsonb_build_object('waive', p_waive), p_note);
  return jsonb_build_object('ok', true);
end $f$;

-- عكس العمولة: بيشتغل لما الاسترداد يتوافق عليه. حركة عكسية مسجّلة، مفيش تعديل على صف العمولة الأصلي.
create or replace function public.svc_refund_commission_trg()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare c public.svc_commissions; paid numeric; refd numeric; remaining numeric; cur numeric;
        new_base numeric; new_amt numeric; diff numeric; reason text; puser uuid; clawback numeric;
begin
  if not (new.status = 'approved' and old.status is distinct from 'approved') then return new; end if;
  select * into c from public.svc_commissions where order_id = new.order_id order by created_at desc limit 1;
  select coalesce(sum(amount),0) into paid from public.svc_payment_transactions
   where order_id = new.order_id and purpose = 'service' and status = 'succeeded' and not is_simulated;
  select coalesce(sum(amount),0) into refd from public.svc_refunds where order_id = new.order_id and status in ('approved','paid');
  if paid <= 0 then return new; end if;
  remaining := greatest(paid - refd, 0);
  clawback := new.amount;
  if c.id is not null and c.status <> 'waived' and c.amount > 0 then
    select coalesce((select a.new_amount from public.svc_commission_adjustments a where a.commission_id = c.id
                      order by a.created_at desc limit 1), c.amount) into cur;
    new_base := public.svc_money_round(c.base_amount * remaining / paid);
    new_amt := public.svc_money_round(new_base * c.rate);
    if new_amt < cur then
      reason := case when remaining = 0 then 'refund_full' else 'refund_partial' end;
      insert into public.svc_commission_adjustments(commission_id, old_base, new_base, old_amount, new_amount, reason)
      values (c.id, c.base_amount, new_base, cur, new_amt, reason || ' (استرداد ' || new.id || ')');
      diff := cur - new_amt;
      -- لو العمولة اتحصّلت فعلًا، الفرق بيرجع لمحفظة المزوّد بمفتاح فريد (مرة واحدة)
      if c.status in ('collected','settled','partially_settled') then
        select user_id into puser from public.svc_providers where id = c.provider_id;
        if puser is not null then
          begin
            perform public.svc_wallet_apply(puser, 'refund', 'credit', diff, 'refcomm:' || new.id::text, 'refund', new.id, 'عكس عمولة: ' || reason);
          exception when others then
            raise exception 'عكس العمولة فشل: %', sqlerrm using errcode='P0001';
          end;
        end if;
      end if;
      clawback := new.amount - diff;
    end if;
    -- المزوّد ماخدش عمولة على الجزء المسترد، فالمسترد ناقص عكس العمولة هو اللي بيتسجّل عليه
  end if;
  if clawback > 0 and new.order_id is not null then
    insert into public.svc_provider_receivables(provider_id, order_id, refund_id, amount, reason)
    select o.provider_id, o.id, new.id, clawback, 'استرداد للعميل على الطلب ' || o.code
      from public.svc_orders o where o.id = new.order_id and o.provider_id is not null
    on conflict (refund_id) where refund_id is not null do nothing;
  end if;
  return new;
end $f$;
drop trigger if exists svc_refund_commission_aiu on public.svc_refunds;
create trigger svc_refund_commission_aiu after update of status on public.svc_refunds
  for each row execute function public.svc_refund_commission_trg();

-- ═══ ب) المخالفات: مراجعة بشرية، إجراءات متدرجة ═══
create table if not exists public.svc_violation_reports (
  id           uuid primary key default gen_random_uuid(),
  order_id     uuid references public.svc_orders(id) on delete restrict,
  subject_provider uuid references public.svc_providers(id) on delete restrict,
  subject_user uuid,
  reported_by  uuid,
  source       text not null default 'admin',
  kind         text not null default 'other',
  evidence     jsonb not null default '[]'::jsonb,
  status       text not null default 'open',
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  constraint svc_violation_reports_source_chk check (source in ('system_flag','user_report','admin')),
  constraint svc_violation_reports_kind_chk check (kind in ('contact_exchange','off_platform_payment','price_manipulation','other')),
  constraint svc_violation_reports_status_chk check (status in ('open','needs_clarification','under_review','confirmed','dismissed'))
);

create table if not exists public.svc_violation_actions (
  id         uuid primary key default gen_random_uuid(),
  report_id  uuid not null references public.svc_violation_reports(id) on delete restrict,
  step       text not null,
  reason     text not null,
  decided_by uuid not null,
  until_at   timestamptz,
  created_at timestamptz not null default now(),
  constraint svc_violation_actions_step_chk check (step in
    ('notice','clarification_request','financial_review','temporary_restriction','suspension','termination','dismissed')),
  constraint svc_violation_actions_reason_chk check (length(btrim(reason)) >= 5)
);
drop trigger if exists svc_violation_actions_immut on public.svc_violation_actions;
create trigger svc_violation_actions_immut before update or delete on public.svc_violation_actions
  for each row execute function public.svc_fin_block_mutation();

create table if not exists public.svc_provider_restrictions (
  id          uuid primary key default gen_random_uuid(),
  provider_id uuid not null references public.svc_providers(id) on delete restrict,
  report_id   uuid references public.svc_violation_reports(id) on delete restrict,
  until_at    timestamptz not null,
  reason      text not null,
  created_by  uuid not null,
  created_at  timestamptz not null default now()
);

-- التقييد المؤقت بيدخل في نفس فحص «استقبال طلبات جديدة» (نفس الاسم والتوقيع بتاع 119)
create or replace function public.svc_provider_restricted(p_provider uuid)
returns boolean language sql stable security definer set search_path to 'public','pg_temp' as $f$
  select coalesce((select s.debt_limit_enabled and public.svc_provider_debt(p_provider) > s.debt_limit
                          and not exists (select 1 from public.svc_debt_exemptions e
                                           where e.provider_id = p_provider and e.until_at > now())
                     from public.svc_settings s where s.id = 1), false)
      or exists (select 1 from public.svc_provider_restrictions r where r.provider_id = p_provider and r.until_at > now());
$f$;

create or replace function public.svc_admin_violation_open(p_order uuid, p_provider uuid, p_kind text, p_evidence jsonb, p_source text default 'admin')
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare id uuid;
begin
  perform public.svc_require_permission('moderation.reports');
  insert into public.svc_violation_reports(order_id, subject_provider, reported_by, source, kind, evidence)
  values (p_order, p_provider, auth.uid(), coalesce(p_source,'admin'), coalesce(p_kind,'other'), coalesce(p_evidence,'[]'::jsonb))
  returning svc_violation_reports.id into id;
  return jsonb_build_object('ok', true, 'report_id', id, 'note', 'بلاغ للمراجعة البشرية. مفيش أي إجراء مالي أو إيقاف بيحصل تلقائيًا.');
end $f$;

-- الترتيب: notice → clarification_request → financial_review → temporary_restriction → suspension → termination
-- كل خطوة محتاجة اللي قبلها، وسبب مكتوب، ومراجع بشري (الإجراءات الشديدة بعد تأكيد المخالفة).
create or replace function public.svc_admin_violation_step(p_report uuid, p_step text, p_reason text, p_days integer default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare r public.svc_violation_reports; ord text[] := array['notice','clarification_request','financial_review','temporary_restriction','suspension','termination'];
        idx int; prev text; has_prev boolean;
begin
  perform public.svc_require_permission('moderation.reports');
  if auth.uid() is null then raise exception 'لازم مراجع بشري' using errcode='P0001'; end if;
  if length(btrim(coalesce(p_reason,''))) < 5 then raise exception 'اكتب سبب القرار' using errcode='P0001'; end if;
  select * into r from public.svc_violation_reports where id = p_report for update;
  if r.id is null then raise exception 'البلاغ مش موجود' using errcode='P0001'; end if;
  if r.status = 'dismissed' then raise exception 'البلاغ اتقفل' using errcode='P0001'; end if;
  if p_step = 'dismissed' then
    insert into public.svc_violation_actions(report_id, step, reason, decided_by) values (r.id, 'dismissed', p_reason, auth.uid());
    update public.svc_violation_reports set status = 'dismissed', updated_at = now() where id = r.id;
    return jsonb_build_object('ok', true, 'status', 'dismissed');
  end if;
  idx := array_position(ord, p_step);
  if idx is null then raise exception 'إجراء غير معروف' using errcode='P0001'; end if;
  if idx > 1 then
    prev := ord[idx-1];
    select exists (select 1 from public.svc_violation_actions a where a.report_id = r.id and a.step = prev) into has_prev;
    if not has_prev then raise exception 'لازم تعدّي على خطوة % الأول', prev using errcode='P0001'; end if;
  end if;
  if idx >= 4 and r.status <> 'confirmed' then
    raise exception 'الإجراء ده بعد تأكيد المخالفة بعد المراجعة بس' using errcode='P0001'; end if;
  if idx >= 4 and r.subject_provider is null then raise exception 'مفيش مزوّد محدد في البلاغ' using errcode='P0001'; end if;
  insert into public.svc_violation_actions(report_id, step, reason, decided_by, until_at)
  values (r.id, p_step, p_reason, auth.uid(), case when p_days is not null then now() + make_interval(days => p_days) end);
  update public.svc_violation_reports set updated_at = now(),
         status = case when p_step = 'clarification_request' then 'needs_clarification'
                       when p_step = 'financial_review' then 'under_review' else status end where id = r.id;
  if p_step = 'temporary_restriction' then
    if p_days is null or p_days < 1 or p_days > 30 then raise exception 'مدة التقييد من ١ لـ٣٠ يوم' using errcode='P0001'; end if;
    insert into public.svc_provider_restrictions(provider_id, report_id, until_at, reason, created_by)
    values (r.subject_provider, r.id, now() + make_interval(days => p_days), p_reason, auth.uid());
  elsif p_step = 'suspension' then
    update public.svc_providers set verification_status = 'suspended', updated_at = now() where id = r.subject_provider;
  end if;
  perform public.svc_audit_write('violation_step','violation', r.id::text, null, jsonb_build_object('step', p_step), p_reason);
  return jsonb_build_object('ok', true, 'step', p_step,
    'note', case when p_step = 'termination' then 'الإنهاء بيتسجل هنا؛ التنفيذ بالمراجعة اليدوية من شاشة المزوّدين' else 'اتسجل' end);
end $f$;

create or replace function public.svc_admin_violation_confirm(p_report uuid, p_note text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  perform public.svc_require_permission('moderation.reports');
  if length(btrim(coalesce(p_note,''))) < 5 then raise exception 'اكتب أساس التأكيد' using errcode='P0001'; end if;
  if not exists (select 1 from public.svc_violation_actions where report_id = p_report and step = 'financial_review') then
    raise exception 'لازم تعدّي على المراجعة المالية قبل التأكيد' using errcode='P0001'; end if;
  update public.svc_violation_reports set status = 'confirmed', updated_at = now() where id = p_report and status <> 'dismissed';
  perform public.svc_audit_write('violation_confirm','violation', p_report::text, null, null, p_note);
  return jsonb_build_object('ok', true);
end $f$;

-- ═══ ج) المطابقة ═══
create or replace function public.svc_admin_reconcile()
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $f$
declare res jsonb := '[]'::jsonb; x jsonb;
begin
  perform public.svc_require_permission('finance.read');
  -- ١) طلبات مكتملة بسعر من غير عقد مالي
  select coalesce(jsonb_agg(jsonb_build_object('check','completed_without_financials','order_id',o.id)), '[]') into x
    from public.svc_orders o
   where o.status = 'completed' and coalesce(o.final_price, o.agreed_price) is not null
     and not exists (select 1 from public.svc_order_financials f where f.order_id = o.id);
  res := res || x;
  -- ٢) عمولة الدفتر ≠ عمولة العقد المالي (بعد آخر تصحيح مسجّل، ومن غير المسوّاة مجانًا)
  select coalesce(jsonb_agg(jsonb_build_object('check','commission_mismatch','order_id',c.order_id,'ledger',eff.amt,'financials',f.commission_amount)), '[]') into x
    from public.svc_commissions c
    join lateral (select * from public.svc_order_financials f2 where f2.order_id = c.order_id order by version desc limit 1) f on true
    join lateral (select coalesce((select a.new_amount from public.svc_commission_adjustments a where a.commission_id = c.id order by a.created_at desc limit 1), c.amount) as amt) eff on true
   where c.status <> 'waived' and eff.amt <> f.commission_amount
     and not exists (select 1 from public.svc_commission_adjustments a where a.commission_id = c.id);
  res := res || x;
  -- ٣) مسوّى مالياً من غير دفعة ناجحة حقيقية
  select coalesce(jsonb_agg(jsonb_build_object('check','settled_without_payment','order_id',m.order_id)), '[]') into x
    from public.svc_order_money m
   where m.money_state in ('settled','paid','cash_recorded')
     and not exists (select 1 from public.svc_payment_transactions p where p.order_id = m.order_id and p.status = 'succeeded' and not p.is_simulated);
  res := res || x;
  -- ٤) رصيد المحفظة ≠ مجموع حركاتها
  select coalesce(jsonb_agg(jsonb_build_object('check','wallet_balance_mismatch','user_id',w.user_id,'balance',w.balance,'ledger',t.s)), '[]') into x
    from public.svc_wallets w
    join lateral (select coalesce(sum(case when direction='credit' then amount else -amount end),0) as s
                    from public.svc_wallet_txns where user_id = w.user_id and status = 'posted') t on true
   where w.balance <> t.s;
  res := res || x;
  -- ٥) استردادات أكبر من المدفوع
  select coalesce(jsonb_agg(jsonb_build_object('check','refund_exceeds_paid','order_id',r.order_id,'refunded',r.s,'paid',p.s)), '[]') into x
    from (select order_id, sum(amount) s from public.svc_refunds where status in ('approved','paid') group by order_id) r
    join lateral (select coalesce(sum(amount),0) s from public.svc_payment_transactions
                   where order_id = r.order_id and purpose='service' and status='succeeded' and not is_simulated) p on true
   where r.s > p.s;
  res := res || x;
  -- ٦) كاش مسجّل بمبلغ مختلف عن المتوقع
  select coalesce(jsonb_agg(jsonb_build_object('check','cash_amount_mismatch','order_id',p.order_id,'amount',p.amount,'expected',p.expected_amount)), '[]') into x
    from public.svc_payment_transactions p where p.method='cash' and p.status='succeeded' and p.expected_amount is not null and p.amount <> p.expected_amount;
  res := res || x;
  return jsonb_build_object('ok', true, 'issues', res, 'count', jsonb_array_length(res));
end $f$;

-- ═══ د) منع حذف السجلات المالية الموجودة ═══
-- حذف بس (التحديث لسه لازم لدورات الحالة). للتنضيف في بيئة الاختبار: set local app.fin_test_cleanup = 'on'.
create or replace function public.svc_fin_block_delete()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if coalesce(current_setting('app.fin_test_cleanup', true), '') = 'on' then return old; end if;
  raise exception 'حذف السجلات المالية ممنوع (%). التصحيح بقيد عكسي.', tg_table_name using errcode='P0001';
end $f$;
do $$ declare t text; begin
  foreach t in array array['svc_commissions','svc_collections','svc_transactions','svc_commission_adjustments','svc_receipts',
                           'svc_wallet_txns','svc_refunds','svc_payouts','svc_commission_settlements'] loop
    if to_regclass('public.' || t) is not null then
      execute format('drop trigger if exists svc_fin_nodelete_trg on public.%I', t);
      execute format('create trigger svc_fin_nodelete_trg before delete on public.%I for each row execute function public.svc_fin_block_delete()', t);
      execute format('revoke delete, truncate on public.%I from anon, authenticated', t);
    end if;
  end loop;
end $$;

-- ═══ RLS وصلاحيات ═══
alter table public.svc_provider_receivables enable row level security;
alter table public.svc_violation_reports enable row level security;
alter table public.svc_violation_actions enable row level security;
alter table public.svc_provider_restrictions enable row level security;
drop policy if exists svc_receivables_read on public.svc_provider_receivables;
create policy svc_receivables_read on public.svc_provider_receivables for select to authenticated
  using (public.svc_is_admin() or provider_id = public.svc_my_provider_id());
drop policy if exists svc_violation_reports_read on public.svc_violation_reports;
create policy svc_violation_reports_read on public.svc_violation_reports for select to authenticated using (public.svc_has_permission('moderation.reports'));
drop policy if exists svc_violation_actions_read on public.svc_violation_actions;
create policy svc_violation_actions_read on public.svc_violation_actions for select to authenticated using (public.svc_has_permission('moderation.reports'));
drop policy if exists svc_provider_restrictions_read on public.svc_provider_restrictions;
create policy svc_provider_restrictions_read on public.svc_provider_restrictions for select to authenticated
  using (public.svc_is_admin() or provider_id = public.svc_my_provider_id());
revoke all on public.svc_provider_receivables, public.svc_violation_reports, public.svc_violation_actions, public.svc_provider_restrictions from anon, authenticated;
grant select on public.svc_provider_receivables, public.svc_violation_reports, public.svc_violation_actions, public.svc_provider_restrictions to authenticated;
do $$ declare s text; begin
  foreach s in array array['svc_admin_receivable_settle(uuid,boolean,text)','svc_admin_violation_open(uuid,uuid,text,jsonb,text)',
    'svc_admin_violation_step(uuid,text,text,integer)','svc_admin_violation_confirm(uuid,text)','svc_admin_reconcile()'] loop
    execute 'revoke all on function public.' || s || ' from public, anon';
    execute 'grant execute on function public.' || s || ' to authenticated';
  end loop;
  revoke all on function public.svc_provider_debt(uuid) from public, anon, authenticated;
  revoke all on function public.svc_provider_restricted(uuid) from public, anon, authenticated;
end $$;

-- ═══ بلوك تحقق (كله بيتراجع) ═══
do $$
declare adm uuid; r jsonb; err text; rep uuid; pid uuid; n int;
begin
  begin
    select user_id into adm from public.svc_admins where level = 'super' limit 1;
    if adm is null then raise notice '120: التحقق متخطّى — مفيش أدمن عام';
    else
      perform set_config('request.jwt.claims', json_build_object('sub', adm::text, 'role','authenticated')::text, true);
      -- المطابقة بتشتغل وبترجّع شكل ثابت
      r := public.svc_admin_reconcile();
      if (r->>'ok')::boolean is not true or r->'issues' is null then raise exception 'التحقق فشل: شكل المطابقة'; end if;
      raise notice '120: المطابقة رجّعت % مشكلة على الداتا الحالية (للعلم)', r->>'count';
      -- منع الحذف
      select id into rep from public.svc_commissions limit 1;
      if rep is not null then
        begin delete from public.svc_commissions where id = rep; err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
        if err = 'NO_ERROR' then raise exception 'التحقق فشل: اتمسحت عمولة!'; end if;
      end if;
      -- المخالفات: الإجراءات متدرجة وبعد التأكيد
      select id into pid from public.svc_providers limit 1;
      if pid is null then raise notice '120: فحص المخالفات متخطّى — مفيش مزوّد';
      else
        r := public.svc_admin_violation_open(null, pid, 'contact_exchange', '[]'::jsonb);
        rep := (r->>'report_id')::uuid;
        begin r := public.svc_admin_violation_step(rep, 'suspension', 'سبب اختبار'); err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
        if err = 'NO_ERROR' then raise exception 'التحقق فشل: إيقاف من غير تدرّج'; end if;
        begin r := public.svc_admin_violation_step(rep, 'temporary_restriction', 'سبب اختبار', 3); err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
        if err = 'NO_ERROR' then raise exception 'التحقق فشل: تقييد من غير خطوات سابقة'; end if;
        perform public.svc_admin_violation_step(rep, 'notice', 'تنبيه اختبار');
        perform public.svc_admin_violation_step(rep, 'clarification_request', 'طلب توضيح اختبار');
        perform public.svc_admin_violation_step(rep, 'financial_review', 'مراجعة مالية اختبار');
        begin r := public.svc_admin_violation_step(rep, 'temporary_restriction', 'سبب اختبار', 3); err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
        if err = 'NO_ERROR' then raise exception 'التحقق فشل: تقييد قبل تأكيد المراجعة'; end if;
        perform public.svc_admin_violation_confirm(rep, 'تأكيد اختبار');
        perform public.svc_admin_violation_step(rep, 'temporary_restriction', 'تقييد اختبار', 3);
        if not public.svc_provider_restricted(pid) then raise exception 'التحقق فشل: التقييد مابيظهرش'; end if;
        begin update public.svc_violation_actions set reason = 'x' where report_id = rep; err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
        if err = 'NO_ERROR' then raise exception 'التحقق فشل: اتعدّل سجل قرار'; end if;
        -- مفيش أي حركة مالية اتعملت بسبب المخالفة
        select count(*) into n from public.svc_wallet_txns where idempotency_key like 'viol%';
        if n <> 0 then raise exception 'التحقق فشل: حركة مالية من مخالفة'; end if;
      end if;
    end if;
    raise notice '120: التحقق نجح.';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '120: خلص التحقق ورجّع كل بياناته.';
    else raise exception '120: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;
