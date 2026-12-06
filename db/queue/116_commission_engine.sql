-- 116_commission_engine.sql — محرك العمولة: قواعد بإصدارات، تقريب موحّد، وعاء قابل للإعداد،
-- لقطة قواعد لكل طلب، سجل مالي لا يتعدّل.
--
-- مبني فوق الموجود: svc_commissions / svc_commission_adjustments / svc_settings / svc_audit
-- (مفيش جدول موازي لدفتر العمولة النهائي؛ ده سجل «العقد المالي للطلب» والمطابقة بيقارنه بـsvc_commissions).
-- مفيش دالة قديمة اتغيّرت. كله إضافة. مفيش اعتماد على IDs ثابتة.
--
-- ⚠️ قرارات مش اتحسمت من محمد (الافتراضي محافظ ومخزّن كإعداد، الإدارة تغيّره من غير كود):
--   رسوم الانتقال/المواد/الضرائب/رسوم الدفع: افتراضيًا **مش داخلة** في وعاء العمولة، كل بند لوحده.
--   مين يتحمل رسوم الدفع: افتراضيًا 'platform'.

begin;

-- ═══ ١) أدوات مشتركة ═══
create or replace function public.svc_money_round(p numeric)
returns numeric language sql immutable set search_path to 'public','pg_temp' as $f$
  -- التقريب الموحّد في النظام كله: خانتين عشريتين، نص لفوق (round بتاع numeric).
  select round(coalesce(p, 0), 2);
$f$;

create or replace function public.svc_fin_block_mutation()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  raise exception 'السجل المالي مقفول: مفيش تعديل ولا حذف (%). التصحيح بقيد عكسي مسجّل.', tg_table_name
    using errcode = 'P0001';
end $f$;

-- ═══ ٢) قواعد العمولة (بإصدارات) ═══
create table if not exists public.svc_commission_rules (
  id             uuid primary key default gen_random_uuid(),
  version        integer not null unique,
  name           text not null default 'القاعدة الأساسية',
  rate           numeric(6,4) not null,
  include_travel_fee    boolean not null default false,
  include_materials     boolean not null default false,
  include_taxes         boolean not null default false,
  include_payment_fees  boolean not null default false,
  discounts_reduce_base boolean not null default true,
  payment_fee_bearer    text not null default 'platform',
  is_active      boolean not null default false,
  effective_from timestamptz not null default now(),
  effective_to   timestamptz,
  reason         text,
  created_by     uuid,
  created_at     timestamptz not null default now(),
  constraint svc_commission_rules_rate_chk check (rate >= 0 and rate <= 0.5),
  constraint svc_commission_rules_bearer_chk check (payment_fee_bearer in ('platform','provider','customer'))
);
create unique index if not exists svc_commission_rules_one_active on public.svc_commission_rules ((true)) where is_active;

create or replace function public.svc_commission_rules_guard()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if tg_op = 'DELETE' then raise exception 'قواعد العمولة مابتتمسحش' using errcode='P0001'; end if;
  -- الاستثناء الوحيد: إيقاف قاعدة (is_active/effective_to). أي قيمة تانية = إصدار جديد.
  if (new.rate, new.include_travel_fee, new.include_materials, new.include_taxes, new.include_payment_fees,
      new.discounts_reduce_base, new.payment_fee_bearer, new.version)
     is distinct from
     (old.rate, old.include_travel_fee, old.include_materials, old.include_taxes, old.include_payment_fees,
      old.discounts_reduce_base, old.payment_fee_bearer, old.version) then
    raise exception 'قاعدة العمولة مابتتعدلش: اعمل إصدار جديد' using errcode='P0001';
  end if;
  return new;
end $f$;
drop trigger if exists svc_commission_rules_guard_trg on public.svc_commission_rules;
create trigger svc_commission_rules_guard_trg before update or delete on public.svc_commission_rules
  for each row execute function public.svc_commission_rules_guard();

-- الإصدار الأول = ١٠٪ (قرار محمد). بيتزرع بس لو مفيش ولا قاعدة.
insert into public.svc_commission_rules(version, name, rate, is_active, reason)
select 1, 'القاعدة الأساسية ١٠٪', 0.10, true, 'قرار محمد ٦ ديسمبر: ١٠٪ من السعر المتفق عليه'
 where not exists (select 1 from public.svc_commission_rules);

-- ═══ ٣) بنود الطلب (انتقال/مواد/ضرائب/رسوم دفع/خصم) — كل بند لوحده، بتراكم ═══
create table if not exists public.svc_order_charges (
  id         uuid primary key default gen_random_uuid(),
  order_id   uuid not null references public.svc_orders(id) on delete restrict,
  kind       text not null,
  amount     numeric(12,2) not null,
  note       text,
  created_by uuid,
  created_at timestamptz not null default now(),
  constraint svc_order_charges_kind_chk check (kind in ('discount','travel_fee','materials','taxes','payment_fee','other_fee')),
  constraint svc_order_charges_amount_chk check (amount >= 0)
);
create index if not exists svc_order_charges_order_idx on public.svc_order_charges(order_id, kind, created_at desc);

-- ═══ ٤) العقد المالي للطلب: إصدار جديد لكل تغيير، مفيش تعديل ═══
create table if not exists public.svc_order_financials (
  id               uuid primary key default gen_random_uuid(),
  order_id         uuid not null references public.svc_orders(id) on delete restrict,
  version          integer not null,
  service_value    numeric(12,2) not null,      -- قيمة الخدمة الأصلية
  discount         numeric(12,2) not null default 0,
  travel_fee       numeric(12,2) not null default 0,
  materials        numeric(12,2) not null default 0,
  taxes            numeric(12,2) not null default 0,
  payment_fee      numeric(12,2) not null default 0,   -- منفصلة تمامًا عن العمولة
  other_fees       numeric(12,2) not null default 0,
  commission_base  numeric(12,2) not null,      -- الوعاء الخاضع للعمولة
  commission_rate  numeric(6,4) not null,
  commission_amount numeric(12,2) not null,
  provider_net     numeric(12,2) not null,      -- صافي مستحق المزوّد
  rule_id          uuid not null references public.svc_commission_rules(id),
  rules_snapshot   jsonb not null,              -- نسخة القواعد وقت الحساب
  reason           text not null,
  created_by       uuid,
  created_at       timestamptz not null default now(),
  constraint svc_order_financials_uq unique (order_id, version),
  constraint svc_order_financials_nonneg_chk check (service_value >= 0 and commission_amount >= 0 and commission_base >= 0)
);
create index if not exists svc_order_financials_order_idx on public.svc_order_financials(order_id, version desc);

drop trigger if exists svc_order_financials_immut on public.svc_order_financials;
create trigger svc_order_financials_immut before update or delete on public.svc_order_financials
  for each row execute function public.svc_fin_block_mutation();
drop trigger if exists svc_order_charges_immut on public.svc_order_charges;
create trigger svc_order_charges_immut before update or delete on public.svc_order_charges
  for each row execute function public.svc_fin_block_mutation();

-- ═══ ٥) الحساب (دالة صافية، من غير كتابة) ═══
create or replace function public.svc_commission_calc(
  p_service numeric, p_discount numeric default 0, p_travel numeric default 0, p_materials numeric default 0,
  p_taxes numeric default 0, p_payment_fee numeric default 0, p_other numeric default 0, p_rule uuid default null)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $f$
declare r public.svc_commission_rules; base numeric; comm numeric; net numeric; disc numeric;
begin
  if p_rule is null then select * into r from public.svc_commission_rules where is_active limit 1;
  else select * into r from public.svc_commission_rules where id = p_rule; end if;
  if r.id is null then raise exception 'مفيش قاعدة عمولة فعّالة' using errcode='P0001'; end if;
  disc := least(greatest(coalesce(p_discount,0),0), greatest(coalesce(p_service,0),0));
  base := greatest(coalesce(p_service,0),0)
          - case when r.discounts_reduce_base then disc else 0 end
          + case when r.include_travel_fee   then greatest(coalesce(p_travel,0),0) else 0 end
          + case when r.include_materials    then greatest(coalesce(p_materials,0),0) else 0 end
          + case when r.include_taxes        then greatest(coalesce(p_taxes,0),0) else 0 end
          + case when r.include_payment_fees then greatest(coalesce(p_payment_fee,0),0) else 0 end;
  base := public.svc_money_round(base);
  comm := public.svc_money_round(base * r.rate);
  net  := public.svc_money_round(greatest(coalesce(p_service,0),0) - disc + greatest(coalesce(p_travel,0),0)
          + greatest(coalesce(p_materials,0),0) - comm
          - case when r.payment_fee_bearer = 'provider' then greatest(coalesce(p_payment_fee,0),0) else 0 end);
  return jsonb_build_object('rule_id', r.id, 'rate', r.rate, 'service_value', public.svc_money_round(p_service),
    'discount', disc, 'commission_base', base, 'commission_amount', comm, 'provider_net', net);
end $f$;

-- ═══ ٦) تسجيل إصدار مالي للطلب (داخلية — مش للمستخدمين) ═══
create or replace function public.svc_fin_record(p_order uuid, p_reason text)
returns uuid language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; last public.svc_order_financials; r public.svc_commission_rules;
        disc numeric; trv numeric; mat numeric; tx numeric; pf numeric; oth numeric; c jsonb; svc numeric; nid uuid;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode='P0001'; end if;
  svc := coalesce(o.final_price, o.agreed_price);
  if svc is null then return null; end if;
  select * into last from public.svc_order_financials where order_id = o.id order by version desc limit 1;
  -- القاعدة المطبّقة تتثبّت وقت أول إصدار؛ تغيير السعر بعدها بيستخدم نفس القاعدة (لقطة وقت الإنشاء)
  if last.id is not null then select * into r from public.svc_commission_rules where id = last.rule_id;
  else select * into r from public.svc_commission_rules where is_active limit 1; end if;
  if r.id is null then return null; end if;
  select coalesce(sum(amount) filter (where kind='discount'),0), coalesce(sum(amount) filter (where kind='travel_fee'),0),
         coalesce(sum(amount) filter (where kind='materials'),0), coalesce(sum(amount) filter (where kind='taxes'),0),
         coalesce(sum(amount) filter (where kind='payment_fee'),0), coalesce(sum(amount) filter (where kind='other_fee'),0)
    into disc, trv, mat, tx, pf, oth
    from (select distinct on (kind) kind, amount from public.svc_order_charges where order_id = o.id order by kind, created_at desc) x;
  c := public.svc_commission_calc(svc, disc, trv, mat, tx, pf, oth, r.id);
  if last.id is not null and last.service_value = (c->>'service_value')::numeric and last.discount = (c->>'discount')::numeric
     and last.travel_fee = trv and last.materials = mat and last.taxes = tx and last.payment_fee = pf and last.other_fees = oth then
    return last.id;  -- مفيش تغيير فعلي: مفيش إصدار جديد (idempotent)
  end if;
  insert into public.svc_order_financials(order_id, version, service_value, discount, travel_fee, materials, taxes, payment_fee,
         other_fees, commission_base, commission_rate, commission_amount, provider_net, rule_id, rules_snapshot, reason, created_by)
  values (o.id, coalesce(last.version,0)+1, (c->>'service_value')::numeric, (c->>'discount')::numeric, trv, mat, tx, pf, oth,
          (c->>'commission_base')::numeric, r.rate, (c->>'commission_amount')::numeric, (c->>'provider_net')::numeric,
          r.id, to_jsonb(r), coalesce(p_reason,'حساب'), auth.uid())
  returning id into nid;
  perform public.svc_audit_write('fin_record','order',o.id::text, case when last.id is null then null else to_jsonb(last) end,
          (select to_jsonb(x) from public.svc_order_financials x where x.id = nid), p_reason);
  return nid;
end $f$;
revoke all on function public.svc_fin_record(uuid, text) from public, anon, authenticated;

-- تريجر: أي تغيير في السعر المتفق عليه/النهائي بيسجّل إصدار. لو فشل، الطلب نفسه مايتكسرش.
create or replace function public.svc_orders_fin_trg()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if coalesce(new.final_price, new.agreed_price) is not null
     and (tg_op = 'INSERT' or new.agreed_price is distinct from old.agreed_price or new.final_price is distinct from old.final_price) then
    begin
      perform public.svc_fin_record(new.id, case when tg_op='INSERT' or old.agreed_price is null then 'اتفاق على السعر'
                                                 else 'تعديل السعر بموافقة العميل' end);
    exception when others then
      raise warning 'svc_fin_record فشل للطلب %: %', new.id, sqlerrm;
    end;
  end if;
  return new;
end $f$;
drop trigger if exists svc_orders_fin_aiu on public.svc_orders;
create trigger svc_orders_fin_aiu after insert or update of agreed_price, final_price on public.svc_orders
  for each row execute function public.svc_orders_fin_trg();

-- ═══ ٧) دوال الإدارة ═══
create or replace function public.svc_admin_commission_rule_publish(
  p_rate numeric, p_include_travel boolean default false, p_include_materials boolean default false,
  p_include_taxes boolean default false, p_include_payment_fees boolean default false,
  p_payment_fee_bearer text default 'platform', p_reason text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v int; nid uuid;
begin
  perform public.svc_require_permission('finance.settings');
  if coalesce(btrim(p_reason),'') = '' then raise exception 'اكتب سبب التغيير' using errcode='P0001'; end if;
  select coalesce(max(version),0)+1 into v from public.svc_commission_rules;
  update public.svc_commission_rules set is_active = false, effective_to = now() where is_active;
  insert into public.svc_commission_rules(version, rate, include_travel_fee, include_materials, include_taxes,
         include_payment_fees, payment_fee_bearer, is_active, reason, created_by, name)
  values (v, p_rate, p_include_travel, p_include_materials, p_include_taxes, p_include_payment_fees,
          coalesce(p_payment_fee_bearer,'platform'), true, p_reason, auth.uid(), 'إصدار ' || v)
  returning id into nid;
  perform public.svc_audit_write('commission_rule_publish','commission_rule',nid::text,null,
          (select to_jsonb(x) from public.svc_commission_rules x where x.id = nid), p_reason);
  return jsonb_build_object('ok', true, 'rule_id', nid, 'version', v, 'note', 'الطلبات القديمة بتفضل على قواعدها (لقطة)');
end $f$;

create or replace function public.svc_admin_order_charge_set(p_order uuid, p_kind text, p_amount numeric, p_note text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare fid uuid;
begin
  perform public.svc_require_permission('orders.manage');
  insert into public.svc_order_charges(order_id, kind, amount, note, created_by) values (p_order, p_kind, p_amount, p_note, auth.uid());
  fid := public.svc_fin_record(p_order, 'تعديل بند ' || p_kind);
  return jsonb_build_object('ok', true, 'financial_id', fid);
end $f$;

create or replace function public.svc_order_financials_get(p_order uuid)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; pid uuid := public.svc_my_provider_id();
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode='P0001'; end if;
  if not (o.resident_id = auth.uid() or (pid is not null and o.provider_id = pid) or public.svc_is_admin()) then
    raise exception 'مالكش صلاحية' using errcode='P0001';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object('version',version,'service_value',service_value,'discount',discount,
           'commission_base',commission_base,'commission_rate',commission_rate,'commission_amount',commission_amount,
           'provider_net',provider_net,'payment_fee',payment_fee,'reason',reason,'created_at',created_at) order by version)
           from public.svc_order_financials where order_id = o.id), '[]'::jsonb);
end $f$;

-- ═══ ٨) RLS + صلاحيات: قراءة بس، كل الكتابة من دوال ═══
alter table public.svc_commission_rules enable row level security;
alter table public.svc_order_charges enable row level security;
alter table public.svc_order_financials enable row level security;
drop policy if exists svc_commission_rules_read on public.svc_commission_rules;
create policy svc_commission_rules_read on public.svc_commission_rules for select to authenticated using (public.svc_is_admin());
drop policy if exists svc_order_charges_read on public.svc_order_charges;
create policy svc_order_charges_read on public.svc_order_charges for select to authenticated
  using (public.svc_is_admin() or exists (select 1 from public.svc_orders o where o.id = order_id
         and (o.resident_id = auth.uid() or o.provider_id = public.svc_my_provider_id())));
drop policy if exists svc_order_financials_read on public.svc_order_financials;
create policy svc_order_financials_read on public.svc_order_financials for select to authenticated
  using (public.svc_is_admin() or exists (select 1 from public.svc_orders o where o.id = order_id
         and (o.resident_id = auth.uid() or o.provider_id = public.svc_my_provider_id())));
revoke all on public.svc_commission_rules, public.svc_order_charges, public.svc_order_financials from anon, authenticated;
grant select on public.svc_commission_rules, public.svc_order_charges, public.svc_order_financials to authenticated;
revoke all on function public.svc_commission_calc(numeric,numeric,numeric,numeric,numeric,numeric,numeric,uuid) from public;
grant execute on function public.svc_commission_calc(numeric,numeric,numeric,numeric,numeric,numeric,numeric,uuid) to authenticated;
revoke all on function public.svc_admin_commission_rule_publish(numeric,boolean,boolean,boolean,boolean,text,text) from public;
grant execute on function public.svc_admin_commission_rule_publish(numeric,boolean,boolean,boolean,boolean,text,text) to authenticated;
revoke all on function public.svc_admin_order_charge_set(uuid,text,numeric,text) from public;
grant execute on function public.svc_admin_order_charge_set(uuid,text,numeric,text) to authenticated;
revoke all on function public.svc_order_financials_get(uuid) from public;
grant execute on function public.svc_order_financials_get(uuid) to authenticated;

-- ═══ بلوك تحقق (من غير أي بيانات موجودة؛ كله بيتراجع) ═══
do $$
declare c jsonb; rid uuid; ra uuid; err text; n int;
begin
  begin
    -- تقريب موحّد
    if public.svc_money_round(30.505) <> 30.51 or public.svc_money_round(30.504) <> 30.50 then
      raise exception 'التحقق فشل: التقريب'; end if;
    -- ١٠٪ من ٣٠٥ = ٣٠.٥٠، والصافي ٢٧٤.٥٠
    c := public.svc_commission_calc(305);
    if (c->>'commission_amount')::numeric <> 30.50 or (c->>'provider_net')::numeric <> 274.50 then
      raise exception 'التحقق فشل: ١٠٪ من ٣٠٥ (%)', c::text; end if;
    -- كسور: ١٠٪ من ٣٣.٣٣ = ٣.٣٣
    c := public.svc_commission_calc(33.33);
    if (c->>'commission_amount')::numeric <> 3.33 then raise exception 'التحقق فشل: كسور (%)', c::text; end if;
    -- الخصم بيقلل الوعاء، ورسوم الانتقال خارج الوعاء افتراضيًا
    c := public.svc_commission_calc(1000, 100, 50, 0, 0, 0);
    if (c->>'commission_base')::numeric <> 900 or (c->>'commission_amount')::numeric <> 90 then
      raise exception 'التحقق فشل: خصم/انتقال (%)', c::text; end if;
    -- قاعدة جديدة بتدخّل الانتقال في الوعاء: بند منفصل وقابل للتغيير
    insert into public.svc_commission_rules(version, rate, include_travel_fee, is_active, name)
      values ((select max(version)+1 from public.svc_commission_rules), 0.10, true, false, 'اختبار') returning id into rid;
    c := public.svc_commission_calc(1000, 100, 50, 0, 0, 0, 0, rid);
    if (c->>'commission_base')::numeric <> 950 then raise exception 'التحقق فشل: انتقال داخل الوعاء (%)', c::text; end if;
    -- القاعدة مابتتعدلش، ومابتتمسحش
    begin update public.svc_commission_rules set rate = 0.2 where id = rid; err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'التحقق فشل: اتعدّلت نسبة قاعدة!'; end if;
    begin delete from public.svc_commission_rules where id = rid; err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'التحقق فشل: اتمسحت قاعدة!'; end if;
    -- قاعدة فعّالة واحدة بس
    select count(*) into n from public.svc_commission_rules where is_active;
    if n <> 1 then raise exception 'التحقق فشل: القواعد الفعّالة = %', n; end if;
    -- العقد المالي: لو فيه طلب بسعر، نجرّب إصدار + عدم تكرار + منع التعديل
    select o.id into rid from public.svc_orders o where coalesce(o.final_price, o.agreed_price) is not null limit 1;
    if rid is null then
      raise notice '116: فحص إصدارات الطلب متخطّى — مفيش طلب بسعر (الفحص الصافي نجح)';
    else
      ra := public.svc_fin_record(rid, 'اختبار');
      if ra is distinct from public.svc_fin_record(rid, 'اختبار تاني') then raise exception 'التحقق فشل: تكرار إصدار من غير تغيير'; end if;
      begin update public.svc_order_financials set commission_amount = 0 where id = ra; err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: اتعدّل سجل مالي!'; end if;
      begin delete from public.svc_order_financials where id = ra; err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: اتمسح سجل مالي!'; end if;
    end if;
    raise notice '116: التحقق نجح — تقريب موحّد، وعاء قابل للإعداد، القواعد والسجل مقفولين.';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '116: خلص التحقق ورجّع كل بياناته.';
    else raise exception '116: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;
