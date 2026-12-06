-- 114_chat_unlock.sql — قفل المحادثة: أول معاملتين مجانًا، وبعدها لازم دفع الـ١٠٪
--
-- قرار محمد (٦ ديسمبر): «المحادثة مفتوحة في أول معاملتين بس، وبعد كده تتقفل إلا لما
-- يدفع الـ١٠٪». ومحمد قرر إن القفل **مفعّل من الإطلاق**.
--
-- ⚠️ العلم مقفول افتراضيًا عشان نسخ التجربة متتقفلش. وقت الإطلاق الفعلي:
--     update public.svc_settings set chat_unlock_enabled = true, wallet_enabled = true where id = 1;
--     (الاتنين مع بعض — القفل بيدفع من المحفظة، فلو المحفظة مقفولة القفل مابيشتغلش)
--
-- اللي بيعمله:
--   ١. عمود `svc_settings.chat_unlock_enabled` (افتراضي false).
--   ٢. `svc_chat_access(p_order)` → {allowed, free_used, free_left, unlocked, amount_due, reason}.
--      العدّ على الطلبات **المكتملة** بس للمزوّد (الملغية والمنتهية مش بتتعد). أول ٢ مسموح.
--      `amount_due` = ١٠٪ من السعر المتفق عليه لآخر صفقة مكتملة، بلا سقف.
--   ٣. `svc_chat_unlock_pay(p_order)` — بتخصم من المحفظة عن طريق `svc_wallet_apply`، للمزوّد صاحب الطلب بس.
--   ٤. تريجر على `svc_messages` بيمنع رسايل **المزوّد** على طلب مقفول.
--      رسايل العميل مسموحة دايمًا، ورسائل النظام (`kind='system'`) والأدمن مش بتتقفل.
--   ٥. لو العلم مفتوح والمحفظة مقفولة → القفل بيفتح لوحده (fail-open) عشان غلط إعداد
--      مايقفلش الكلام بين الناس. السبب بيظهر في `reason`.
--
-- مفيش أي دالة قديمة اتغيّرت ولا توقيع اتغيّر. التريجر هو نقطة الفرض الوحيدة.

begin;

-- ═══ ١) العلم ═══
alter table public.svc_settings add column if not exists chat_unlock_enabled boolean not null default false;

-- ═══ ٢) حالة فتح المحادثة ═══
create or replace function public.svc_chat_access(p_order uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  o public.svc_orders;
  pid uuid := public.svc_my_provider_id();
  v_flag boolean := coalesce((select s.chat_unlock_enabled from public.svc_settings s where s.id = 1), false);
  v_wallet boolean := public.svc_wallet_enabled();
  eff boolean;
  used int;
  prev_price numeric;
  due numeric := 0;
  unl boolean := false;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if not (o.resident_id = auth.uid() or (pid is not null and o.provider_id = pid) or public.svc_is_admin()) then
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;

  -- العدّ: طلبات مكتملة للمزوّد من غير الطلب الحالي (الملغي/المنتهي مش بيتعد)
  used := (select count(*)
             from public.svc_orders x
            where x.provider_id = o.provider_id
              and x.status = 'completed'
              and x.id <> o.id);

  select x.agreed_price into prev_price
    from public.svc_orders x
   where x.provider_id = o.provider_id
     and x.status = 'completed'
     and x.id <> o.id
   order by x.updated_at desc
   limit 1;
  due := round(greatest(coalesce(prev_price, 0), 0) * public.svc_commission_rate(), 2);

  unl := exists (select 1 from public.svc_wallet_txns t
                  where t.idempotency_key = 'chat:' || o.id::text and t.status = 'posted');

  -- القفل فعّال بس لو العلم مفتوح والمحفظة مفتوحة (fail-open لو المحفظة مقفولة)
  eff := v_flag and v_wallet;

  if not eff then
    return jsonb_build_object(
      'enabled', false, 'unlocked', true, 'free_used', used, 'free_limit', 2,
      'completed_count', used, 'commission_due', 0, 'reason', 'flag_off',
      'allowed', true, 'amount_due', 0, 'free_left', greatest(0, 2 - used));
  end if;

  if unl then
    return jsonb_build_object(
      'enabled', true, 'unlocked', true, 'free_used', used, 'free_limit', 2,
      'completed_count', used, 'commission_due', 0, 'reason', 'unlocked_paid',
      'allowed', true, 'amount_due', 0, 'free_left', greatest(0, 2 - used));
  end if;

  if used < 2 then
    return jsonb_build_object(
      'enabled', true, 'unlocked', true, 'free_used', used, 'free_limit', 2,
      'completed_count', used, 'commission_due', 0, 'reason', 'within_free',
      'allowed', true, 'amount_due', 0, 'free_left', greatest(0, 2 - used));
  end if;

  return jsonb_build_object(
    'enabled', true, 'unlocked', false, 'free_used', used, 'free_limit', 2,
    'completed_count', used, 'commission_due', due, 'reason', 'locked',
    'allowed', false, 'amount_due', due, 'free_left', 0);
end $function$;

-- ═══ ٣) الدفع لفتح المحادثة ═══
create or replace function public.svc_chat_unlock_pay(p_order uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  o public.svc_orders;
  pid uuid := public.svc_my_provider_id();
  v_on boolean := coalesce((select s.chat_unlock_enabled from public.svc_settings s where s.id = 1), false);
  a jsonb;
  due numeric;
  u uuid;
  bal numeric;
begin
  if not v_on then raise exception 'قفل المحادثة مش مفعّل' using errcode = 'P0001'; end if;
  perform public.svc_wallet_guard();

  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if pid is null or o.provider_id is distinct from pid then
    raise exception 'المزوّد صاحب الطلب بس اللي يدفع' using errcode = 'P0001';
  end if;

  a := public.svc_chat_access(p_order);
  if (a->>'allowed')::boolean is true then
    raise exception 'المحادثة مفتوحة بالفعل — مفيش حاجة تتدفع' using errcode = 'P0001';
  end if;
  due := coalesce((a->>'commission_due')::numeric, 0);
  if due <= 0 then raise exception 'مفيش مبلغ مستحق' using errcode = 'P0001'; end if;

  select p.user_id into u from public.svc_providers p where p.id = pid;
  if u is null then raise exception 'مفيش حساب للمزوّد' using errcode = 'P0001'; end if;

  bal := public.svc_wallet_apply(u, 'commission', 'debit', due,
           'chat:' || o.id::text, 'order', o.id, 'فتح محادثة');

  return jsonb_build_object('ok', true, 'paid', true, 'amount', due, 'balance', bal);
end $function$;

-- ═══ ٤) الفرض: أي رسالة على طلب مقفول مرفوضة ═══
create or replace function public.svc_chat_lock_guard()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  a jsonb;
  v_flag boolean := coalesce((select s.chat_unlock_enabled from public.svc_settings s where s.id = 1), false);
begin
  if new.order_id is null then return new; end if;
  if coalesce(new.kind, '') = 'system' then return new; end if;
  if not v_flag then return new; end if;
  if public.svc_is_admin() then return new; end if;
  -- القفل على المزوّد بس. العميل ميتقفلش أبدًا — هو مدفعش حاجة ومش ذنبه.
  if coalesce(new.sender_role, '') <> 'provider' then return new; end if;

  a := public.svc_chat_access(new.order_id);
  if (a->>'unlocked')::boolean is not true then
    raise exception 'المحادثة مقفولة عليك — لازم عمولة آخر صفقة تتدفع الأول (المستحق: % جنيه)',
      coalesce(a->>'commission_due', '0') using errcode = 'P0001';
  end if;
  return new;
end $function$;

drop trigger if exists svc_chat_lock_trg on public.svc_messages;
create trigger svc_chat_lock_trg
  before insert on public.svc_messages
  for each row execute function public.svc_chat_lock_guard();

-- ═══ ٥) الصلاحيات ═══
grant execute on function public.svc_chat_access(uuid) to authenticated;
grant execute on function public.svc_chat_unlock_pay(uuid) to authenticated;
revoke all on function public.svc_chat_access(uuid) from public;
revoke all on function public.svc_chat_unlock_pay(uuid) from public;
revoke all on function public.svc_chat_lock_guard() from public;

-- ═══ بلوك تحقق ═══
do $$
declare
  u uuid := '11111111-1111-1111-1111-111111111101';
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  sid uuid; vid uuid; p1 uuid; u1 uuid;
  minamt numeric; rate numeric; price numeric;
  r jsonb; err text; a jsonb; bal numeric;
  oidA uuid; oidB uuid; oidC uuid; oidD uuid;
  o jsonb; q jsonb; qa uuid; jid uuid;
  used int; due numeric;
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
       -- مزوّد جديد فعلاً: صفر معاملات مكتملة (الفحص بيعتمد على ده)
       and not exists (select 1 from public.svc_orders x where x.provider_id = p.id and x.status = 'completed')
     order by p.is_test desc, p.created_at limit 1;
    if sid is null or vid is null or p1 is null then
      raise notice '114: التحقق متخطّى — ناقص خدمة/قرية مفتوحة/مزوّد جديد (صفر معاملات مكتملة)';
      raise exception using errcode = 'P0001', message = '__OK__';
    end if;

    -- ٠. العلم مقفول: مفيش قفل خالص
    if coalesce((select chat_unlock_enabled from public.svc_settings where id = 1), false) then
      raise exception 'التحقق فشل: العلم مفتوح من الأول';
    end if;

    -- ١. طلب أول: مسموح
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 114: A', vid, null, null, null, null, array[p1]);
    oidA := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oidA, 1000);
    qa := (q->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    a := public.svc_chat_access(oidA);
    if (a->>'allowed')::boolean is not true then
      raise exception 'التحقق فشل: العلم مقفول والطلب الأول اتقفل (%)', a::text;
    end if;

    -- ٢. نفتح العلم والمحفظة **عمدًا جوه الترانزاكشن ده** عشان نختبر القفل (enabled=true بعدها
    --    متوقع). كله بيتراجع في آخر البلوك، والقيمة الافتراضية في الجدول تفضل false.
    update public.svc_settings set chat_unlock_enabled = true, wallet_enabled = true where id = 1;
    a := public.svc_chat_access(oidA);
    if (a->>'allowed')::boolean is not true or (a->>'free_used')::int <> 0
       or (a->>'enabled')::boolean is not true or a->>'reason' <> 'within_free' then
      raise exception 'التحقق فشل: المزوّد الجديد مش مسموح (%)', a::text;
    end if;

    -- ٣. نكمّل الطلب الأول والتاني
    select id into jid from public.svc_jobs where order_id = oidA;
    perform public.svc_job_set_status(jid, 'in_progress');
    perform public.svc_job_set_status(jid, 'provider_done');
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_confirm_completion(oidA);

    o := public.svc_create_order(sid, 'تحقق 114: B', vid, null, null, null, null, array[p1]);
    oidB := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oidB, 1000);
    qa := (q->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    a := public.svc_chat_access(oidB);
    if (a->>'allowed')::boolean is not true or (a->>'free_used')::int <> 1 then
      raise exception 'التحقق فشل: المعاملة التانية مش مسموحة (%)', a::text;
    end if;
    select id into jid from public.svc_jobs where order_id = oidB;
    perform public.svc_job_set_status(jid, 'in_progress');
    perform public.svc_job_set_status(jid, 'provider_done');
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_confirm_completion(oidB);

    -- ٤. التالتة: مقفولة والمستحق ١٠٪ من اللي قبلها
    o := public.svc_create_order(sid, 'تحقق 114: C', vid, null, null, null, null, array[p1]);
    oidC := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oidC, 2000);
    qa := (q->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    a := public.svc_chat_access(oidC);
    if (a->>'allowed')::boolean is not false then
      raise exception 'التحقق فشل: المعاملة التالتة اتفتحت (%)', a::text;
    end if;
    used := (a->>'free_used')::int;
    due := (a->>'amount_due')::numeric;
    if used <> 2 then raise exception 'التحقق فشل: free_used = % مش ٢', used; end if;
    if due <> round(1000 * rate, 2) then
      raise exception 'التحقق فشل: المستحق % مش %', due, round(1000 * rate, 2);
    end if;

    -- ٥. طلب ملغي مايتعدش
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 114: D ملغي', vid, null, null, null, null, array[p1]);
    oidD := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oidD, 1500);
    qa := (q->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);
    r := public.svc_cancel_order(oidD, 'إلغاء تحقق 114');
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    a := public.svc_chat_access(oidC);
    if (a->>'free_used')::int <> 2 then
      raise exception 'التحقق فشل: الطلب الملغي اتعد (%)', a::text;
    end if;

    -- ٦. رسالة المزوّد على الطلب المقفول مرفوضة، ورسالة العميل مسموحة
    begin
      r := public.svc_send_message(oidC, 'رسالة مزوّد قبل الدفع');
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'التحقق فشل: رسالة مزوّد عدّت على طلب مقفول!'; end if;
    if err not like '%مقفولة%' then raise exception 'التحقق فشل: رسالة الرفض مختلفة: %', err; end if;

    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_send_message(oidC, 'رسالة عميل والطلب مقفول');
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err <> 'NO_ERROR' then raise exception 'التحقق فشل: رسالة العميل اتقفلت — %', err; end if;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);

    -- ٧. رصيد صفر → الدفع مرفوض
    begin
      r := public.svc_chat_unlock_pay(oidC);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%الرصيد مش كافي%' then raise exception 'التحقق فشل: دفع من رصيد صفر (%)', err; end if;

    -- ٨. نشحن الرصيد وبعدها ندفع
    perform public.svc_wallet_apply(u1, 'adjust', 'credit', 1000, 'test:114:credit', null, null, 'شحن تحقق 114');
    r := public.svc_chat_unlock_pay(oidC);
    if (r->>'paid')::boolean is not true then raise exception 'التحقق فشل: الدفع ماشتغلش (%)', r::text; end if;
    bal := (r->>'balance')::numeric;
    if bal <> 1000 - due then raise exception 'التحقق فشل: الرصيد بعد الدفع % مش %', bal, 1000 - due; end if;

    a := public.svc_chat_access(oidC);
    if (a->>'allowed')::boolean is not true or (a->>'unlocked')::boolean is not true then
      raise exception 'التحقق فشل: بعد الدفع لسه مقفول (%)', a::text;
    end if;

    -- ٩. دفع تاني مرفوض
    begin
      r := public.svc_chat_unlock_pay(oidC);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%مفتوحة بالفعل%' then raise exception 'التحقق فشل: دفع متكرر (%)', err; end if;

    -- ١٠. الرسالة بقت مسموحة
    r := public.svc_send_message(oidC, 'رسالة بعد الدفع');
    if (r->>'id') is null then raise exception 'التحقق فشل: الرسالة بعد الدفع ماتسجلتش'; end if;

    raise notice '114: التحقق نجح — قفل بعد معاملتين، المستحق ١٠٪ من اللي قبلها، الملغي مش بيتعد، والدفع مرة واحدة.';
    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm = '__OK__' then
      raise notice '114: خلص التحقق ورجّع كل بياناته (مفيش أي صف اتسجل).';
    else
      raise exception '114: التحقق فشل — %', sqlerrm;
    end if;
  end;
end $$;

commit;
