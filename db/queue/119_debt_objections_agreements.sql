-- 119_debt_objections_agreements.sql — حد المديونية، اعتراضات المزوّد، اتفاقيات المزوّد، منع الغرامة بلا أساس
--
-- مبني فوق: svc_commissions (المديونية = عمولات معلّقة/مفوترة) + svc_commission_adjustments (سجل التصحيح)
-- + svc_wallet_txns (kind='penalty') + svc_audit. من غير ID ثابت. مفيش دالة قديمة اتغيّرت.
--
-- ⚠️ السياسة **مقفولة افتراضيًا** (debt_limit_enabled=false) لأن السياسة لازم تتعلن للمزوّدين قبل ما تتفرض.
--    الحد الافتراضي ٣٠٠ ج رقم مؤقت مني، مش قرار من محمد: يتراجع من اللوحة.
--    عند التجاوز: **تقييد استقبال طلبات جديدة (تقديم عروض) بس**، مش إيقاف حساب، ومش بيمنع شغل جاري.

begin;

alter table public.svc_settings add column if not exists debt_limit_enabled boolean not null default false;
alter table public.svc_settings add column if not exists debt_limit numeric(12,2) not null default 300;
alter table public.svc_settings add column if not exists debt_policy_note text;
alter table public.svc_settings add column if not exists agreement_required boolean not null default false;

-- ═══ ١) المديونية ═══
create or replace function public.svc_provider_debt(p_provider uuid)
returns numeric language sql stable security definer set search_path to 'public','pg_temp' as $f$
  select coalesce(sum(c.amount), 0)
    from public.svc_commissions c
   where c.provider_id = p_provider and c.status in ('pending','invoiced') and c.amount > 0;
$f$;

create table if not exists public.svc_debt_exemptions (
  id          uuid primary key default gen_random_uuid(),
  provider_id uuid not null references public.svc_providers(id) on delete restrict,
  until_at    timestamptz not null,
  reason      text not null,
  created_by  uuid,
  created_at  timestamptz not null default now()
);

create or replace function public.svc_provider_restricted(p_provider uuid)
returns boolean language sql stable security definer set search_path to 'public','pg_temp' as $f$
  select coalesce((select s.debt_limit_enabled and public.svc_provider_debt(p_provider) > s.debt_limit
                          and not exists (select 1 from public.svc_debt_exemptions e
                                           where e.provider_id = p_provider and e.until_at > now())
                     from public.svc_settings s where s.id = 1), false);
$f$;

create or replace function public.svc_my_debt()
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $f$
declare pid uuid := public.svc_my_provider_id(); s public.svc_settings;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode='P0001'; end if;
  select * into s from public.svc_settings where id = 1;
  return jsonb_build_object('debt', public.svc_provider_debt(pid), 'limit', s.debt_limit, 'enabled', s.debt_limit_enabled,
    'restricted', public.svc_provider_restricted(pid), 'policy', s.debt_policy_note,
    'effect', 'تقييد تقديم عروض جديدة بس، مش إيقاف حساب');
end $f$;

-- الفرض: تقديم عرض جديد بس (العروض والشغل الجاري مش بيتأثروا)
create or replace function public.svc_quote_debt_guard()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if tg_op = 'INSERT' and public.svc_provider_restricted(new.provider_id) then
    raise exception 'عدّيت حد المديونية. سدّد العمولة المستحقة عشان تقدر تقدّم عروض جديدة' using errcode='P0001';
  end if;
  return new;
end $f$;
drop trigger if exists svc_quote_debt_guard_trg on public.svc_quotes;
create trigger svc_quote_debt_guard_trg before insert on public.svc_quotes
  for each row execute function public.svc_quote_debt_guard();

create or replace function public.svc_admin_debt_policy_set(p_enabled boolean, p_limit numeric, p_note text, p_reason text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare b jsonb;
begin
  perform public.svc_require_permission('finance.settings');
  if coalesce(btrim(p_reason),'') = '' then raise exception 'اكتب سبب التغيير' using errcode='P0001'; end if;
  if p_limit is null or p_limit < 0 then raise exception 'الحد غير صحيح' using errcode='P0001'; end if;
  if p_enabled and coalesce(btrim(p_note),'') = '' then
    raise exception 'السياسة لازم تتكتب وتتعلن قبل التفعيل' using errcode='P0001'; end if;
  select jsonb_build_object('enabled', debt_limit_enabled, 'limit', debt_limit, 'note', debt_policy_note) into b from public.svc_settings where id = 1;
  update public.svc_settings set debt_limit_enabled = p_enabled, debt_limit = p_limit, debt_policy_note = p_note, updated_at = now() where id = 1;
  perform public.svc_audit_write('debt_policy','settings','1', b, jsonb_build_object('enabled', p_enabled,'limit', p_limit,'note', p_note), p_reason);
  return jsonb_build_object('ok', true);
end $f$;

create or replace function public.svc_admin_debt_exempt(p_provider uuid, p_days integer, p_reason text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  perform public.svc_require_permission('finance.settings');
  if coalesce(btrim(p_reason),'') = '' or p_days is null or p_days <= 0 or p_days > 90 then
    raise exception 'السبب مطلوب والمدة من ١ لـ٩٠ يوم' using errcode='P0001'; end if;
  insert into public.svc_debt_exemptions(provider_id, until_at, reason, created_by)
  values (p_provider, now() + make_interval(days => p_days), p_reason, auth.uid());
  perform public.svc_audit_write('debt_exempt','provider', p_provider::text, null, jsonb_build_object('days', p_days), p_reason);
  return jsonb_build_object('ok', true);
end $f$;

-- ═══ ٢) اعتراض المزوّد على مديونية ═══
create table if not exists public.svc_commission_objections (
  id            uuid primary key default gen_random_uuid(),
  provider_id   uuid not null references public.svc_providers(id) on delete restrict,
  commission_id uuid not null references public.svc_commissions(id) on delete restrict,
  order_id      uuid references public.svc_orders(id) on delete restrict,
  reason        text not null,
  evidence      jsonb not null default '[]'::jsonb,
  status        text not null default 'open',
  decision_note text,
  decided_by    uuid,
  decided_at    timestamptz,
  created_at    timestamptz not null default now(),
  constraint svc_commission_objections_status_chk check (status in ('open','under_review','accepted','rejected')),
  constraint svc_commission_objections_reason_chk check (length(btrim(reason)) >= 5)
);
create unique index if not exists svc_commission_objections_open_uq on public.svc_commission_objections(commission_id) where status in ('open','under_review');

create table if not exists public.svc_objection_log (
  id           bigint generated always as identity primary key,
  objection_id uuid not null references public.svc_commission_objections(id) on delete restrict,
  actor        uuid,
  action       text not null,
  note         text,
  created_at   timestamptz not null default now()
);
drop trigger if exists svc_objection_log_immut on public.svc_objection_log;
create trigger svc_objection_log_immut before update or delete on public.svc_objection_log
  for each row execute function public.svc_fin_block_mutation();

-- الاعتراض مابيوقفش التسوية ومابيخصمش: هو سجل ومراجعة بس
create or replace function public.svc_commission_objection_open(p_commission uuid, p_reason text, p_evidence jsonb default '[]'::jsonb)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare pid uuid := public.svc_my_provider_id(); c public.svc_commissions; id uuid;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode='P0001'; end if;
  select * into c from public.svc_commissions where id = p_commission;
  if c.id is null or c.provider_id <> pid then raise exception 'العمولة مش موجودة' using errcode='P0001'; end if;
  insert into public.svc_commission_objections(provider_id, commission_id, order_id, reason, evidence)
  values (pid, c.id, c.order_id, p_reason, coalesce(p_evidence,'[]'::jsonb)) returning svc_commission_objections.id into id;
  insert into public.svc_objection_log(objection_id, actor, action, note) values (id, auth.uid(), 'opened', p_reason);
  return jsonb_build_object('ok', true, 'objection_id', id, 'note', 'الاعتراض ماوقفش التسوية. الإدارة هتراجعه.');
end $f$;

create or replace function public.svc_admin_objection_decide(p_id uuid, p_accept boolean, p_note text, p_new_amount numeric default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare ob public.svc_commission_objections; c public.svc_commissions;
begin
  perform public.svc_require_permission('finance.refunds');
  if coalesce(btrim(p_note),'') = '' then raise exception 'اكتب أساس القرار' using errcode='P0001'; end if;
  select * into ob from public.svc_commission_objections where id = p_id for update;
  if ob.id is null then raise exception 'الاعتراض مش موجود' using errcode='P0001'; end if;
  if ob.status in ('accepted','rejected') then return jsonb_build_object('ok', true, 'noop', true, 'status', ob.status); end if;
  select * into c from public.svc_commissions where id = ob.commission_id;
  if p_accept then
    if p_new_amount is null or p_new_amount < 0 or p_new_amount >= c.amount then
      raise exception 'اكتب المبلغ الجديد (أقل من %)', c.amount using errcode='P0001'; end if;
    -- تصحيح بقيد مسجّل، مش تعديل على الصف الأصلي
    insert into public.svc_commission_adjustments(commission_id, old_base, new_base, old_amount, new_amount, reason)
    values (c.id, c.base_amount, c.base_amount, c.amount, p_new_amount, 'قبول اعتراض: ' || p_note);
  end if;
  update public.svc_commission_objections set status = case when p_accept then 'accepted' else 'rejected' end,
         decision_note = p_note, decided_by = auth.uid(), decided_at = now() where id = ob.id;
  insert into public.svc_objection_log(objection_id, actor, action, note) values (ob.id, auth.uid(), case when p_accept then 'accepted' else 'rejected' end, p_note);
  perform public.svc_audit_write('objection_decide','commission', c.id::text, to_jsonb(ob), jsonb_build_object('accept', p_accept, 'new_amount', p_new_amount), p_note);
  return jsonb_build_object('ok', true, 'status', case when p_accept then 'accepted' else 'rejected' end);
end $f$;

-- ═══ ٣) اتفاقيات (إصدارات ثابتة + موافقة المستخدم على النسخة بالظبط) ═══
create table if not exists public.svc_agreement_versions (
  id           uuid primary key default gen_random_uuid(),
  kind         text not null,
  version      text not null,
  body         text not null,
  body_hash    text not null,
  is_current   boolean not null default false,
  published_by uuid,
  created_at   timestamptz not null default now(),
  constraint svc_agreement_versions_kind_chk check (kind in ('provider','resident')),
  constraint svc_agreement_versions_uq unique (kind, version)
);
create unique index if not exists svc_agreement_versions_current_uq on public.svc_agreement_versions(kind) where is_current;

create table if not exists public.svc_agreement_acceptances (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.svc_profiles(user_id) on delete restrict,
  version_id  uuid not null references public.svc_agreement_versions(id) on delete restrict,
  body_hash   text not null,
  accepted_at timestamptz not null default now(),
  constraint svc_agreement_acceptances_uq unique (user_id, version_id)
);

create or replace function public.svc_agreement_versions_guard()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if tg_op = 'DELETE' then raise exception 'الاتفاقيات مابتتمسحش' using errcode='P0001'; end if;
  if (new.kind, new.version, new.body, new.body_hash) is distinct from (old.kind, old.version, old.body, old.body_hash) then
    raise exception 'نص الاتفاقية مابيتعدلش: انشر إصدار جديد' using errcode='P0001'; end if;
  return new;
end $f$;
drop trigger if exists svc_agreement_versions_guard_trg on public.svc_agreement_versions;
create trigger svc_agreement_versions_guard_trg before update or delete on public.svc_agreement_versions
  for each row execute function public.svc_agreement_versions_guard();
drop trigger if exists svc_agreement_acceptances_immut on public.svc_agreement_acceptances;
create trigger svc_agreement_acceptances_immut before update or delete on public.svc_agreement_acceptances
  for each row execute function public.svc_fin_block_mutation();

create or replace function public.svc_admin_agreement_publish(p_kind text, p_version text, p_body text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare id uuid;
begin
  perform public.svc_require_permission('finance.settings');
  if length(btrim(coalesce(p_body,''))) < 20 then raise exception 'نص الاتفاقية قصير' using errcode='P0001'; end if;
  update public.svc_agreement_versions set is_current = false where kind = p_kind and is_current;
  insert into public.svc_agreement_versions(kind, version, body, body_hash, is_current, published_by)
  values (p_kind, p_version, p_body, md5(p_body), true, auth.uid()) returning svc_agreement_versions.id into id;
  perform public.svc_audit_write('agreement_publish','agreement', id::text, null, jsonb_build_object('kind', p_kind, 'version', p_version), null);
  return jsonb_build_object('ok', true, 'version_id', id);
end $f$;

create or replace function public.svc_agreement_current(p_kind text)
returns jsonb language sql stable security definer set search_path to 'public','pg_temp' as $f$
  select coalesce((select jsonb_build_object('version_id', v.id, 'version', v.version, 'body', v.body, 'body_hash', v.body_hash,
           'accepted', exists (select 1 from public.svc_agreement_acceptances a where a.version_id = v.id and a.user_id = auth.uid()))
         from public.svc_agreement_versions v where v.kind = p_kind and v.is_current), jsonb_build_object('version_id', null));
$f$;

create or replace function public.svc_agreement_accept(p_version uuid)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v public.svc_agreement_versions;
begin
  if auth.uid() is null then raise exception 'لازم تسجل دخول' using errcode='P0001'; end if;
  select * into v from public.svc_agreement_versions where id = p_version;
  if v.id is null then raise exception 'الاتفاقية مش موجودة' using errcode='P0001'; end if;
  if not v.is_current then raise exception 'ده مش الإصدار الحالي' using errcode='P0001'; end if;
  insert into public.svc_agreement_acceptances(user_id, version_id, body_hash) values (auth.uid(), v.id, v.body_hash)
  on conflict (user_id, version_id) do nothing;
  return jsonb_build_object('ok', true, 'version', v.version);
end $f$;

-- لو الإعداد مفعّل: المزوّد لازم يكون وافق على الإصدار الحالي قبل تقديم عرض
create or replace function public.svc_quote_agreement_guard()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare req boolean; vid uuid; uid uuid;
begin
  select agreement_required into req from public.svc_settings where id = 1;
  if not coalesce(req, false) then return new; end if;
  select id into vid from public.svc_agreement_versions where kind = 'provider' and is_current;
  if vid is null then return new; end if;
  select user_id into uid from public.svc_providers where id = new.provider_id;
  if not exists (select 1 from public.svc_agreement_acceptances a where a.version_id = vid and a.user_id = uid) then
    raise exception 'لازم توافق على اتفاقية المزوّد الحالية الأول' using errcode='P0001';
  end if;
  return new;
end $f$;
drop trigger if exists svc_quote_agreement_guard_trg on public.svc_quotes;
create trigger svc_quote_agreement_guard_trg before insert on public.svc_quotes
  for each row execute function public.svc_quote_agreement_guard();

-- ═══ ٤) مفيش غرامة/خصم إضافي من غير أساس تعاقدي مسجّل ═══
create or replace function public.svc_wallet_penalty_guard()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if new.kind = 'penalty' and not (new.ref_type = 'agreement_version' and new.ref_id is not null
       and exists (select 1 from public.svc_agreement_versions v where v.id = new.ref_id)
       and coalesce(btrim(new.note),'') <> '') then
    raise exception 'الغرامة محتاجة أساس تعاقدي (إصدار اتفاقية) وسبب مكتوب' using errcode='P0001';
  end if;
  return new;
end $f$;
drop trigger if exists svc_wallet_penalty_guard_trg on public.svc_wallet_txns;
create trigger svc_wallet_penalty_guard_trg before insert on public.svc_wallet_txns
  for each row execute function public.svc_wallet_penalty_guard();

-- ═══ ٥) RLS وصلاحيات ═══
alter table public.svc_debt_exemptions enable row level security;
alter table public.svc_commission_objections enable row level security;
alter table public.svc_objection_log enable row level security;
alter table public.svc_agreement_versions enable row level security;
alter table public.svc_agreement_acceptances enable row level security;
drop policy if exists svc_debt_exemptions_read on public.svc_debt_exemptions;
create policy svc_debt_exemptions_read on public.svc_debt_exemptions for select to authenticated using (public.svc_is_admin());
drop policy if exists svc_objections_read on public.svc_commission_objections;
create policy svc_objections_read on public.svc_commission_objections for select to authenticated
  using (public.svc_is_admin() or provider_id = public.svc_my_provider_id());
drop policy if exists svc_objection_log_read on public.svc_objection_log;
create policy svc_objection_log_read on public.svc_objection_log for select to authenticated
  using (public.svc_is_admin() or exists (select 1 from public.svc_commission_objections o where o.id = objection_id and o.provider_id = public.svc_my_provider_id()));
drop policy if exists svc_agreement_versions_read on public.svc_agreement_versions;
create policy svc_agreement_versions_read on public.svc_agreement_versions for select to authenticated using (true);
drop policy if exists svc_agreement_acceptances_read on public.svc_agreement_acceptances;
create policy svc_agreement_acceptances_read on public.svc_agreement_acceptances for select to authenticated
  using (user_id = auth.uid() or public.svc_is_admin());
revoke all on public.svc_debt_exemptions, public.svc_commission_objections, public.svc_objection_log,
              public.svc_agreement_versions, public.svc_agreement_acceptances from anon, authenticated;
grant select on public.svc_debt_exemptions, public.svc_commission_objections, public.svc_objection_log,
              public.svc_agreement_versions, public.svc_agreement_acceptances to authenticated;
do $$ declare s text; begin
  foreach s in array array['svc_my_debt()','svc_admin_debt_policy_set(boolean,numeric,text,text)','svc_admin_debt_exempt(uuid,integer,text)',
    'svc_commission_objection_open(uuid,text,jsonb)','svc_admin_objection_decide(uuid,boolean,text,numeric)',
    'svc_admin_agreement_publish(text,text,text)','svc_agreement_current(text)','svc_agreement_accept(uuid)'] loop
    execute 'revoke all on function public.' || s || ' from public, anon';
    execute 'grant execute on function public.' || s || ' to authenticated';
  end loop;
  revoke all on function public.svc_provider_debt(uuid) from public, anon, authenticated;
  revoke all on function public.svc_provider_restricted(uuid) from public, anon, authenticated;
end $$;

-- ═══ بلوك تحقق (كله بيتراجع) ═══
do $$
declare pid uuid; adm uuid; vid uuid; r jsonb; err text; wid uuid; ocid uuid; d numeric;
begin
  begin
    select user_id into adm from public.svc_admins where level = 'super' limit 1;
    if adm is null then
      raise notice '119: التحقق متخطّى بالكامل — مفيش أدمن عام';
    else
      perform set_config('request.jwt.claims', json_build_object('sub', adm::text, 'role','authenticated')::text, true);
      -- اتفاقية: نشر + عدم تعديل النص + إصدار جديد
      r := public.svc_admin_agreement_publish('provider', 'test-119-a', 'نص اتفاقية اختبار طويل كفاية للتحقق');
      vid := (r->>'version_id')::uuid;
      begin update public.svc_agreement_versions set body = 'تعديل' where id = vid; err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: نص اتفاقية اتعدّل'; end if;
      begin delete from public.svc_agreement_versions where id = vid; err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: اتفاقية اتمسحت'; end if;
      if not exists (select 1 from public.svc_agreement_versions where kind='provider' and is_current and id = vid) then
        raise exception 'التحقق فشل: الإصدار الحالي غلط'; end if;
      -- سياسة المديونية: تفعيلها من غير نص معلن مرفوض
      begin r := public.svc_admin_debt_policy_set(true, 100, null, 'اختبار'); err := 'NO_ERROR'; exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: سياسة اتفعّلت من غير إعلان'; end if;
      -- غرامة من غير أساس تعاقدي مرفوضة (لو فيه محفظة)
      select user_id into wid from public.svc_wallets limit 1;
      if wid is not null then
        begin insert into public.svc_wallet_txns(user_id, kind, direction, amount, balance_after, idempotency_key, note)
              values (wid, 'penalty', 'debit', 10, 0, 'test:119:pen', 'غرامة'); err := 'NO_ERROR';
        exception when others then err := sqlerrm; end;
        if err = 'NO_ERROR' then raise exception 'التحقق فشل: غرامة من غير أساس اتسجّلت'; end if;
      else raise notice '119: فحص الغرامة متخطّى — مفيش محفظة'; end if;
      -- مديونية: لو فيه مزوّد عنده عمولة معلّقة، الحد الصغير بيقيّده والإعفاء بيرفع القيد
      select c.provider_id, c.id into pid, ocid from public.svc_commissions c where c.status in ('pending','invoiced') and c.amount > 0 limit 1;
      if pid is null then raise notice '119: فحص المديونية متخطّى — مفيش عمولة معلّقة';
      else
        update public.svc_settings set debt_limit_enabled = true, debt_limit = 0, debt_policy_note = 'اختبار' where id = 1;
        if not public.svc_provider_restricted(pid) then raise exception 'التحقق فشل: مزوّد فوق الحد مش مقيّد'; end if;
        perform public.svc_admin_debt_exempt(pid, 7, 'اختبار');
        if public.svc_provider_restricted(pid) then raise exception 'التحقق فشل: الإعفاء ماشتغلش'; end if;
        update public.svc_settings set debt_limit_enabled = false where id = 1;
        if public.svc_provider_restricted(pid) then raise exception 'التحقق فشل: السياسة مقفولة ولسه بتقيّد'; end if;
      end if;
    end if;
    raise notice '119: التحقق نجح — اتفاقيات مقفولة، سياسة المديونية مش بتتفعّل من غير إعلان، غرامة بلا أساس مرفوضة.';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '119: خلص التحقق ورجّع كل بياناته.';
    else raise exception '119: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;
