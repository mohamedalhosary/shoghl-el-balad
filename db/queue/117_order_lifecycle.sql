-- 117_order_lifecycle.sql — دورة الحياة المالية + الانتقالات المسموحة لكل دور (على مستوى الداتابيز)
--
-- بدل ما نغيّر svc_orders.status (التطبيق والداشبورد معتمدين على قيمها): طبقتين فوقها.
--   أ) حالة الفلوس `svc_order_money.money_state` — ماتتغيّرش إلا من svc_money_transition وبالمصفوفة.
--      المزوّد ماينفعش يوصّل الطلب لـ paid / settled / refunded بتغيير حالته.
--   ب) مصفوفة انتقالات حالة الطلب نفسها (svc_order_status_rules) بتتطبّق بتريجر في وضعين:
--      مراقبة (الافتراضي: يسجّل المخالفة في svc_order_events ومايمنعش) أو فرض
--      (`svc_settings.lifecycle_enforce = true`). السبب: ماقدرش أثبت إن كل مسار قديم ملتزم بالمصفوفة
--      من غير تجربة على الحي، فمنعمل فرض بعد ما نراجع سجل المخالفات.
--   ج) `svc_lifecycle_state(order)` بترجّع الحالة بالمسميات الـ١٣ اللي محمد كتبها.
-- من غير أي ID ثابت. من غير تغيير توقيع دالة موجودة.

begin;

alter table public.svc_settings add column if not exists lifecycle_enforce boolean not null default false;

-- ═══ ١) حالة الفلوس ═══
create table if not exists public.svc_order_money (
  order_id     uuid primary key references public.svc_orders(id) on delete restrict,
  money_state  text not null default 'none',
  method       text,
  updated_by   uuid,
  updated_at   timestamptz not null default now(),
  created_at   timestamptz not null default now(),
  constraint svc_order_money_state_chk check (money_state in
    ('none','payment_pending','payment_failed','paid','cash_due','cash_recorded','settled',
     'refund_pending','partially_refunded','refunded')),
  constraint svc_order_money_method_chk check (method is null or method in ('cash','electronic'))
);

create table if not exists public.svc_money_rules (
  from_state text not null,
  to_state   text not null,
  actor_role text not null,
  primary key (from_state, to_state, actor_role),
  constraint svc_money_rules_role_chk check (actor_role in ('resident','provider','admin','system'))
);

insert into public.svc_money_rules(from_state, to_state, actor_role) values
  ('none','payment_pending','resident'), ('none','payment_pending','system'),
  ('none','cash_due','resident'), ('none','cash_due','provider'), ('none','cash_due','system'),
  ('none','cash_due','admin'),
  ('payment_pending','paid','admin'), ('payment_pending','paid','system'),
  ('payment_pending','payment_failed','admin'), ('payment_pending','payment_failed','system'),
  ('payment_failed','payment_pending','resident'), ('payment_failed','payment_pending','system'),
  ('cash_due','cash_recorded','provider'), ('cash_due','cash_recorded','admin'),
  ('cash_recorded','settled','admin'), ('cash_recorded','settled','system'),
  ('paid','settled','admin'), ('paid','settled','system'),
  ('paid','refund_pending','resident'), ('paid','refund_pending','admin'),
  ('cash_recorded','refund_pending','resident'), ('cash_recorded','refund_pending','admin'),
  ('settled','refund_pending','admin'),
  ('partially_refunded','refund_pending','resident'), ('partially_refunded','refund_pending','admin'),
  ('refund_pending','partially_refunded','admin'), ('refund_pending','refunded','admin'),
  ('refund_pending','paid','admin'), ('refund_pending','cash_recorded','admin')
on conflict do nothing;

create or replace function public.svc_money_transition_ok(p_from text, p_to text, p_role text)
returns boolean language sql stable security definer set search_path to 'public','pg_temp' as $f$
  select exists (select 1 from public.svc_money_rules r
                  where r.from_state = p_from and r.to_state = p_to and r.actor_role = p_role);
$f$;

-- مفيش كتابة مباشرة على حالة الفلوس
create or replace function public.svc_order_money_guard()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if tg_op = 'DELETE' then raise exception 'حالة الفلوس مابتتمسحش' using errcode='P0001'; end if;
  if tg_op = 'UPDATE' and new.money_state is distinct from old.money_state
     and coalesce(current_setting('app.money_ok', true), '') <> 'on' then
    raise exception 'حالة الفلوس بتتغيّر من svc_money_transition بس' using errcode='P0001';
  end if;
  return new;
end $f$;
drop trigger if exists svc_order_money_guard_trg on public.svc_order_money;
create trigger svc_order_money_guard_trg before update or delete on public.svc_order_money
  for each row execute function public.svc_order_money_guard();

-- دور المتصل على الطلب
create or replace function public.svc_actor_role_for(p_order uuid)
returns text language plpgsql stable security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id();
begin
  if uid is null then return 'system'; end if;
  select * into o from public.svc_orders where id = p_order;
  if public.svc_is_admin() then return 'admin'; end if;
  if o.resident_id = uid then return 'resident'; end if;
  if pid is not null and o.provider_id = pid then return 'provider'; end if;
  return 'none';
end $f$;

create or replace function public.svc_money_init(p_order uuid)
returns void language sql security definer set search_path to 'public','pg_temp' as $f$
  insert into public.svc_order_money(order_id) values (p_order) on conflict (order_id) do nothing;
$f$;
revoke all on function public.svc_money_init(uuid) from public, anon, authenticated;

create or replace function public.svc_money_transition(p_order uuid, p_to text, p_note text default null, p_method text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; m public.svc_order_money; role text;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode='P0001'; end if;
  role := public.svc_actor_role_for(p_order);
  if role = 'none' then raise exception 'مالكش صلاحية على الطلب' using errcode='P0001'; end if;
  perform public.svc_money_init(p_order);
  select * into m from public.svc_order_money where order_id = p_order for update;
  if m.money_state = p_to then
    return jsonb_build_object('ok', true, 'noop', true, 'money_state', m.money_state);  -- idempotent
  end if;
  if not public.svc_money_transition_ok(m.money_state, p_to, role) then
    raise exception 'انتقال مالي غير مسموح: % ← % للدور %', m.money_state, p_to, role using errcode='P0001';
  end if;
  -- الاكتمال المالي مش بيحصل لمجرد إن المزوّد غيّر الحالة: لازم العميل يكون أكد الإتمام
  if p_to = 'settled' and o.status <> 'completed' then
    raise exception 'التسوية مش ممكنة قبل ما العميل يأكد إتمام الطلب (الحالة: %)', o.status using errcode='P0001';
  end if;
  if p_to = 'cash_recorded' and o.status not in ('provider_done','completed') then
    raise exception 'تسجيل الكاش بعد ما المزوّد يعلّم «خلصت» بس (الحالة: %)', o.status using errcode='P0001';
  end if;
  if p_to in ('paid','settled','refunded','partially_refunded') and role in ('provider','resident') then
    raise exception 'الانتقال ده للنظام أو الإدارة بس' using errcode='P0001';
  end if;
  perform set_config('app.money_ok', 'on', true);
  update public.svc_order_money set money_state = p_to, method = coalesce(p_method, method),
         updated_by = auth.uid(), updated_at = now() where order_id = p_order;
  perform set_config('app.money_ok', 'off', true);
  insert into public.svc_order_events(order_id, event_type, actor_id, actor_role, from_status, to_status, payload)
  values (p_order, 'money_state', auth.uid(), role, m.money_state, p_to, jsonb_build_object('note', p_note));
  return jsonb_build_object('ok', true, 'from', m.money_state, 'money_state', p_to, 'by_role', role);
end $f$;

-- ═══ ٢) مصفوفة انتقالات حالة الطلب ═══
create table if not exists public.svc_order_status_rules (
  from_status text not null,
  to_status   text not null,
  actor_role  text not null,
  primary key (from_status, to_status, actor_role),
  constraint svc_order_status_rules_role_chk check (actor_role in ('resident','provider','admin','system'))
);

insert into public.svc_order_status_rules(from_status, to_status, actor_role) values
  ('draft','sent','resident'), ('draft','cancelled','resident'),
  ('sent','quoted','provider'), ('sent','quoted','system'),
  ('sent','agreed','resident'), ('sent','agreed','provider'), ('sent','agreed','system'),
  ('quoted','agreed','resident'), ('quoted','agreed','provider'), ('quoted','agreed','system'),
  ('sent','expired','system'), ('quoted','expired','system'),
  ('agreed','on_way','provider'), ('agreed','arrived','provider'), ('agreed','started','provider'),
  ('on_way','arrived','provider'), ('on_way','started','provider'), ('arrived','started','provider'),
  ('agreed','provider_done','provider'), ('on_way','provider_done','provider'),
  ('arrived','provider_done','provider'), ('started','provider_done','provider'),
  ('agreed','completed','resident'), ('on_way','completed','resident'), ('arrived','completed','resident'),
  ('started','completed','resident'), ('provider_done','completed','resident'),
  ('provider_done','completed','system'),
  ('sent','cancelled','resident'), ('quoted','cancelled','resident'), ('agreed','cancelled','resident'),
  ('on_way','cancelled','resident'), ('arrived','cancelled','resident'),
  ('agreed','cancelled','provider'), ('on_way','cancelled','provider'), ('arrived','cancelled','provider'),
  ('started','disputed','resident'), ('provider_done','disputed','resident'), ('completed','disputed','resident'),
  ('started','disputed','provider'), ('provider_done','disputed','provider'),
  ('disputed','completed','admin'), ('disputed','cancelled','admin')
on conflict do nothing;

create or replace function public.svc_order_status_ok(p_from text, p_to text, p_role text)
returns boolean language sql stable security definer set search_path to 'public','pg_temp' as $f$
  select p_from = p_to
      or p_role = 'admin'
      or exists (select 1 from public.svc_order_status_rules r
                  where r.from_status = p_from and r.to_status = p_to and r.actor_role = p_role);
$f$;

create or replace function public.svc_order_status_guard()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare role text; enforce boolean;
begin
  if new.status is not distinct from old.status then return new; end if;
  role := public.svc_actor_role_for(new.id);
  if public.svc_order_status_ok(old.status, new.status, role) then return new; end if;
  enforce := coalesce((select s.lifecycle_enforce from public.svc_settings s where s.id = 1), false);
  insert into public.svc_order_events(order_id, event_type, actor_id, actor_role, from_status, to_status, payload)
  values (new.id, 'status_violation', auth.uid(), role, old.status, new.status, jsonb_build_object('enforced', enforce));
  if enforce then
    raise exception 'انتقال غير مسموح للدور %: % ← %', role, old.status, new.status using errcode='P0001';
  end if;
  return new;
end $f$;
drop trigger if exists svc_order_status_guard_trg on public.svc_orders;
create trigger svc_order_status_guard_trg before update of status on public.svc_orders
  for each row execute function public.svc_order_status_guard();

-- أول ما الطلب يتفق عليه، بنفتح له صف حالة فلوس
create or replace function public.svc_orders_money_init_trg()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if new.status = 'agreed' then
    begin perform public.svc_money_init(new.id);
    exception when others then raise warning 'svc_money_init فشل: %', sqlerrm; end;
  end if;
  return new;
end $f$;
drop trigger if exists svc_orders_money_init_aiu on public.svc_orders;
create trigger svc_orders_money_init_aiu after insert or update of status on public.svc_orders
  for each row execute function public.svc_orders_money_init_trg();

-- ═══ ٣) الحالة بمسميات محمد (١٣ حالة) ═══
create or replace function public.svc_lifecycle_state(p_order uuid)
returns text language plpgsql stable security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; ms text;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then return null; end if;
  if not (o.resident_id = auth.uid() or o.provider_id = public.svc_my_provider_id() or public.svc_is_admin()) then
    raise exception 'مالكش صلاحية' using errcode='P0001';
  end if;
  select money_state into ms from public.svc_order_money where order_id = o.id;
  return case
    when ms in ('refund_pending','partially_refunded','refunded','payment_failed','settled') then ms
    when o.status = 'cancelled' then 'cancelled'
    when o.status = 'disputed' then 'disputed'
    when ms = 'payment_pending' then 'payment_pending'
    when o.status = 'completed' then 'completed'
    when o.status in ('started','provider_done') then 'in_progress'
    when o.status in ('on_way','arrived') then 'confirmed'
    when o.status = 'agreed' then 'accepted'
    else 'created' end;
end $f$;

-- ═══ ٣.٥) تصحيح تريجر 116: فشل تسجيل الإصدار المالي بيمنع العملية (مفيش تجاوز بصمت) ═══
-- نفس الاسم ونفس التوقيع. قرار المراجعة: السجل المالي لازم يتسجّل أو الطلب مايتغيّرش سعره.
create or replace function public.svc_orders_fin_trg()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if coalesce(new.final_price, new.agreed_price) is not null
     and (tg_op = 'INSERT' or new.agreed_price is distinct from old.agreed_price or new.final_price is distinct from old.final_price) then
    perform public.svc_fin_record(new.id, case when tg_op='INSERT' or old.agreed_price is null then 'اتفاق على السعر'
                                               else 'تعديل السعر بموافقة العميل' end);
  end if;
  return new;
end $f$;

-- ═══ ٤) RLS وصلاحيات ═══
alter table public.svc_order_money enable row level security;
alter table public.svc_money_rules enable row level security;
alter table public.svc_order_status_rules enable row level security;
drop policy if exists svc_order_money_read on public.svc_order_money;
create policy svc_order_money_read on public.svc_order_money for select to authenticated
  using (public.svc_is_admin() or exists (select 1 from public.svc_orders o where o.id = order_id
         and (o.resident_id = auth.uid() or o.provider_id = public.svc_my_provider_id())));
drop policy if exists svc_money_rules_read on public.svc_money_rules;
create policy svc_money_rules_read on public.svc_money_rules for select to authenticated using (true);
drop policy if exists svc_order_status_rules_read on public.svc_order_status_rules;
create policy svc_order_status_rules_read on public.svc_order_status_rules for select to authenticated using (true);
revoke all on public.svc_order_money, public.svc_money_rules, public.svc_order_status_rules from anon, authenticated;
grant select on public.svc_order_money, public.svc_money_rules, public.svc_order_status_rules to authenticated;
revoke all on function public.svc_money_transition(uuid,text,text,text) from public;
grant execute on function public.svc_money_transition(uuid,text,text,text) to authenticated;
revoke all on function public.svc_lifecycle_state(uuid) from public;
grant execute on function public.svc_lifecycle_state(uuid) to authenticated;

-- ═══ بلوك تحقق (كله بيتراجع) ═══
do $$
declare oid uuid; adm uuid; r jsonb; err text; st text;
begin
  begin
    -- المصفوفة الصافية
    if public.svc_money_transition_ok('none','paid','provider') then raise exception 'التحقق فشل: المزوّد وصّل لـ paid'; end if;
    if public.svc_money_transition_ok('cash_recorded','settled','provider') then raise exception 'التحقق فشل: المزوّد سوّى'; end if;
    if public.svc_money_transition_ok('paid','refunded','resident') then raise exception 'التحقق فشل: العميل ردّ لنفسه'; end if;
    if not public.svc_money_transition_ok('cash_due','cash_recorded','provider') then raise exception 'التحقق فشل: المزوّد مايسجّلش كاش'; end if;
    if not public.svc_money_transition_ok('refund_pending','refunded','admin') then raise exception 'التحقق فشل: الإدارة ماتردّش'; end if;
    if public.svc_order_status_ok('started','completed','provider') then raise exception 'التحقق فشل: المزوّد كمّل الطلب بنفسه'; end if;
    if not public.svc_order_status_ok('started','completed','resident') then raise exception 'التحقق فشل: العميل مايأكدش'; end if;
    if public.svc_order_status_ok('agreed','on_way','resident') then raise exception 'التحقق فشل: العميل حرّك المزوّد'; end if;
    if public.svc_order_status_ok('completed','agreed','resident') then raise exception 'التحقق فشل: رجوع لورا'; end if;
    -- على بيانات موجودة (لو فيه)
    select o.id into oid from public.svc_orders o where o.status in ('provider_done','agreed','started','on_way','arrived') limit 1;
    select user_id into adm from public.svc_admins where level = 'super' limit 1;
    if oid is null or adm is null then
      raise notice '117: فحص الطلب الحي متخطّى (مفيش طلب شغّال أو أدمن) — فحص المصفوفة الصافية نجح';
    else
      perform set_config('request.jwt.claims', json_build_object('sub', adm::text, 'role','authenticated')::text, true);
      perform public.svc_money_init(oid);
      -- تحديث مباشر مرفوض
      begin update public.svc_order_money set money_state = 'settled' where order_id = oid; err := 'NO_ERROR';
      exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: حالة الفلوس اتغيّرت بتحديث مباشر!'; end if;
      -- تسوية قبل تأكيد العميل مرفوضة حتى للأدمن
      update public.svc_order_money set money_state = money_state where order_id = oid;
      begin r := public.svc_money_transition(oid, 'settled'); err := 'NO_ERROR';
      exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: تسوية من غير مرور بالمصفوفة'; end if;
      -- تكرار نفس الانتقال idempotent
      r := public.svc_money_transition(oid, 'payment_pending');
      r := public.svc_money_transition(oid, 'payment_pending');
      if (r->>'noop')::boolean is not true then raise exception 'التحقق فشل: تكرار الانتقال مش noop'; end if;
      st := public.svc_lifecycle_state(oid);
      if st <> 'payment_pending' then raise exception 'التحقق فشل: الحالة المعروضة % بدل payment_pending', st; end if;
    end if;
    raise notice '117: التحقق نجح — المصفوفات تمنع انتقالات المزوّد والعميل غير المسموحة.';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '117: خلص التحقق ورجّع كل بياناته.';
    else raise exception '117: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;
