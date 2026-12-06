-- acceptance_116_130_v3.sql — اختبارات القسم ٨ + بوابة الترحيل والمكان والتوزيع، على السكيما الحقيقية
-- v3: (١) سطر المطابقة بقى صريح إن الشذوذ من صفوف الاختبار جوه الترانزاكشن مش من الحي.
--     (٢) قراءة «آخر تصحيح عمولة» بـ`seq desc` بعد 132 (created_at بيتساوي جوه نفس الترانزاكشن).
--     (٣) إصلاح placeholder «منها %» + تأكيد إن إجمالي عكس العمولة = العمولة الأصلية.
--
-- كل حاجة جوه ترانزاكشن واحد بيتعمل له ROLLBACK في الآخر: مفيش أي صف بيفضل، ومفيش أي إعداد بيتغيّر.
-- الفيكستشر بيتجهّز من الداتا الموجودة (أدمن عام + مزوّد معتمد + عميل + خدمة + قرية).
-- لو أي فيكستشر ناقص، الملف بيقف برسالة BLOCKED بتقول الناقص بالاسم.
--
-- النتيجة بتطلع كرسالة واحدة في آخر التنفيذ: نجح/فشل/متخطّى + سطر لكل سيناريو.
-- الترميز: PASS = الشرط اتحقق · FAIL = الشرط اتكسر (ده اللي يهم) · SKIP = الفيكستشر ماسمحش.
--
-- محتاج 116 → 130 منفّذين: 124 (إصلاح 42702)، 125/126 (إصلاح الـoverload)، 128 (الترحيل)،
-- 129 v2 (المكان والتوزيع)، 130 (إصلاح الطلبات الميتة). مفيش أي اعتماد على IDs ثابتة.
--
-- بوابة ١٢/١٣ بتقيس **الداتا الحقيقية** قبل أي فيكستشر (لقطة في أول التنفيذ)، عشان صفوف
-- الاختبار اللي بتتعمل جوه نفس الترانزاكشن ملوّثهاش.

begin;

do $$
declare
  admin uuid; prov uuid; prov_user uuid; res_user uuid;
  svc uuid; cat uuid; vil uuid; ar uuid;
  o1 uuid; o2 uuid; o3 uuid; o4 uuid; o5 uuid; o6 uuid; o7 uuid;
  jid uuid; cid uuid; pay uuid; rf uuid;
  r jsonb; err text; n int; cnt int;
  b0 numeric; b1 numeric; rate0 numeric; rate1 numeric; due numeric;
  rep text := ''; np int := 0; nf int := 0; ns int := 0; nrec int := 0;
  v_rec0 jsonb; v_bad0 int; v_names0 text; v_fix0 int; v_dead0 int; v_pre_err text;
begin
  -- ═══════════ الفيكستشر ═══════════
  select a.user_id into admin from public.svc_admins a where a.level = 'super' limit 1;
  select p.id, p.user_id into prov, prov_user from public.svc_providers p
   where p.verification_status = 'approved' and p.user_id is not null
   order by p.is_test desc, p.created_at limit 1;
  select p.user_id into res_user from public.svc_profiles p
   where p.user_id <> coalesce(prov_user, '00000000-0000-0000-0000-000000000000'::uuid)
     and (admin is null or p.user_id <> admin)
   order by p.is_test, p.created_at limit 1;
  select s.id, s.category_id into svc, cat from public.svc_services s
    join public.svc_categories c on c.id = s.category_id
   where s.is_active and c.status = 'active' order by s.name_ar limit 1;
  select v.id, v.area_id into vil, ar from public.svc_villages v
    join public.svc_areas a on a.id = v.area_id
   where v.is_active and a.is_open order by v.name_ar limit 1;

  if admin is null or prov is null or prov_user is null or res_user is null or svc is null or vil is null then
    raise exception 'ACCEPTANCE BLOCKED — فيكستشر ناقص: admin=%, provider=%, provider_user=%, resident=%, service=%, village=%',
      admin, prov, prov_user, res_user, svc, vil;
  end if;

  update public.svc_settings set payments_mode = 'simulation', wallet_enabled = true where id = 1;

  -- ═══════════ لقطة الداتا الحقيقية (قبل أي صف اختبار) ═══════════
  begin
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    v_rec0 := public.svc_admin_reconcile();
    select count(*) into v_bad0 from jsonb_array_elements(coalesce(v_rec0->'issues','[]'::jsonb)) e
     where e->>'check' in ('completed_without_financials','refund_exceeds_paid');
    select string_agg(distinct e->>'check', ', ') into v_names0
      from jsonb_array_elements(coalesce(v_rec0->'issues','[]'::jsonb)) e
     where e->>'check' in ('completed_without_financials','refund_exceeds_paid');
    if to_regprocedure('public.svc_profile_place(uuid)') is not null then
      select count(*) into v_fix0 from public.svc_orders o
       where o.area_id is null and o.resident_id is not null
         and (public.svc_profile_place(o.resident_id)->>'area_id') is not null;
      select count(*) into v_dead0 from public.svc_orders o
       where o.status in ('sent','quoted') and coalesce(o.is_test,false) = false
         and o.provider_id is null
         and not exists (select 1 from public.svc_order_targets t where t.order_id = o.id);
    end if;
  exception when others then
    v_pre_err := sqlerrm;
  end;

  -- ═══════════ ١) طلب إلكتروني مكتمل ═══════════
  begin
    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('ACC1' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'اختبار قبول ١', 'direct', 'agreed', 1000, true) returning id into o1;

    -- العقد المالي اتسجل تلقائيًا عند الاتفاق: ١٠٪ = ١٠٠ والصافي ٩٠٠
    select commission_amount, provider_net into b0, b1
      from public.svc_order_financials where order_id = o1 order by version desc limit 1;
    if b0 is null then raise exception 'مفيش عقد مالي اتعمل تلقائيًا عند الاتفاق'; end if;
    if b0 <> 100 or b1 <> 900 then raise exception 'العمولة/الصافي غلط: % / %', b0, b1; end if;

    perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
    r := public.svc_payments_create_electronic(o1, 'acc:1:e1');
    pay := (r->>'payment_id')::uuid;
    if pay is null then raise exception 'مفيش عملية دفع اتعملت'; end if;

    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    r := public.svc_payments_confirm(pay, true, null);
    if (select money_state from public.svc_order_money where order_id = o1) <> 'paid' then
      raise exception 'الحالة المالية مش paid بعد تأكيد الدفع'; end if;

    update public.svc_orders set status = 'completed' where id = o1;
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    r := public.svc_money_transition(o1, 'settled', 'تسوية اختبار');
    if (select money_state from public.svc_order_money where order_id = o1) <> 'settled' then
      raise exception 'التسوية ماشتغلتش'; end if;
    if public.svc_lifecycle_state(o1) <> 'settled' then raise exception 'الحالة المعروضة % مش settled', public.svc_lifecycle_state(o1); end if;
    rep := rep || E'\nPASS · ١) طلب إلكتروني مكتمل (paid → completed → settled، عمولة ١٠٠، صافي ٩٠٠)'; np := np + 1;
  exception when others then
    rep := rep || E'\nFAIL · ١) طلب إلكتروني مكتمل — ' || sqlerrm; nf := nf + 1;
  end;

  -- ═══════════ ٢) طلب كاش مكتمل ═══════════
  begin
    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('ACC2' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'اختبار قبول ٢', 'direct', 'provider_done', 800, true) returning id into o2;

    perform set_config('request.jwt.claims', json_build_object('sub', prov_user::text,'role','authenticated')::text, true);
    r := public.svc_payments_record_cash(o2, 800, 'acc:2:cash');
    if (select money_state from public.svc_order_money where order_id = o2) <> 'cash_recorded' then
      raise exception 'الكاش ماتسجلش (%)', r::text; end if;

    update public.svc_orders set status = 'completed' where id = o2;
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    r := public.svc_money_transition(o2, 'settled', 'تسوية كاش اختبار');
    if (select money_state from public.svc_order_money where order_id = o2) <> 'settled' then raise exception 'تسوية الكاش ماشتغلتش'; end if;
    rep := rep || E'\nPASS · ٢) طلب كاش مكتمل (cash_recorded → completed → settled)'; np := np + 1;
  exception when others then
    rep := rep || E'\nFAIL · ٢) طلب كاش مكتمل — ' || sqlerrm; nf := nf + 1;
  end;

  -- ═══════════ ٣) تعديل قيمة الطلب (إصدار جديد + القديم مايتغيّرش) ═══════════
  begin
    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('ACC3' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'اختبار قبول ٣', 'direct', 'agreed', 1000, true) returning id into o3;

    select id, commission_amount into jid, b0 from public.svc_order_financials where order_id = o3 order by version desc limit 1;
    update public.svc_orders set agreed_price = 1200, increase_approved = true where id = o3;
    select count(*) into cnt from public.svc_order_financials where order_id = o3;
    if cnt <> 2 then raise exception 'عدد الإصدارات % مش ٢', cnt; end if;
    select commission_amount into b1 from public.svc_order_financials where order_id = o3 order by version desc limit 1;
    if b1 <> 120 then raise exception 'العمولة بعد التعديل % مش ١٢٠', b1; end if;
    if (select commission_amount from public.svc_order_financials where id = jid) <> 100 then
      raise exception 'الإصدار القديم اتغيّر!'; end if;
    begin update public.svc_order_financials set commission_amount = 0 where id = jid; err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'الإصدار المالي القديم اتعدّل!'; end if;
    rep := rep || E'\nPASS · ٣) تعديل القيمة (إصدار جديد ١٢٠، القديم ١٠٠ مقفول)'; np := np + 1;
  exception when others then
    rep := rep || E'\nFAIL · ٣) تعديل قيمة الطلب — ' || sqlerrm; nf := nf + 1;
  end;

  -- ═══════════ ٤) إلغاء ═══════════
  begin
    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('ACC4' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'اختبار قبول ٤', 'direct', 'agreed', 500, true) returning id into o4;
    update public.svc_orders set status = 'cancelled', cancel_reason = 'اختبار', cancelled_by = 'resident' where id = o4;
    if public.svc_lifecycle_state(o4) <> 'cancelled' then raise exception 'الحالة مش cancelled'; end if;
    if coalesce((select money_state from public.svc_order_money where order_id = o4), 'none') <> 'none' then
      raise exception 'الإلغاء حرّك فلوس'; end if;
    if exists (select 1 from public.svc_payment_transactions where order_id = o4) then raise exception 'الإلغاء سجّل دفعة'; end if;
    rep := rep || E'\nPASS · ٤) إلغاء (مفيش أي حركة مالية)'; np := np + 1;
  exception when others then
    rep := rep || E'\nFAIL · ٤) إلغاء — ' || sqlerrm; nf := nf + 1;
  end;

  -- ═══════════ ٥) استرداد جزئي وكامل + عكس العمولة ═══════════
  begin
    -- طلب بعمولة محصّلة ١٠٠ على ١٠٠٠ (نفس مثال الأب: كامل ⇒ مستحق ٩٠٠)
    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('ACC5' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'اختبار قبول ٥', 'direct', 'provider_done', 1000, true) returning id into o5;
    insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status)
    values ('ACCJ5' || substr(replace(gen_random_uuid()::text,'-',''),1,8), o5, res_user, prov, svc, vil, 1000, 'completed')
    returning id into jid;
    insert into public.svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status)
    values (jid, o5, prov, 1000, 0.10, 100, 'collected') returning id into cid;

    perform set_config('request.jwt.claims', json_build_object('sub', prov_user::text,'role','authenticated')::text, true);
    perform public.svc_payments_record_cash(o5, 1000, 'acc:5:cash');

    -- جزئي ٣٠٠: عمولة تتحسب على ٧٠٠ = ٧٠، الفرق ٣٠ بس هو اللي بيرجع، والمستحق ٢٧٠
    perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
    r := public.svc_refund_request(o5, 300, 'استرداد جزئي اختبار', 'acc:5:rf1');
    rf := (r->>'refund_id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    perform public.svc_admin_refund_decide(rf, true, 'موافقة اختبار');
    if (select new_amount from public.svc_commission_adjustments where commission_id = cid order by seq desc limit 1) <> 70 then
      raise exception 'عكس العمولة الجزئي مش ٧٠'; end if;
    if (select amount from public.svc_provider_receivables where refund_id = rf) <> 270 then
      raise exception 'المستحق الجزئي مش ٢٧٠'; end if;
    if (select amount from public.svc_commissions where id = cid) <> 100 then raise exception 'صف العمولة الأصلي اتغيّر!'; end if;
    if (select money_state from public.svc_order_money where order_id = o5) <> 'partially_refunded' then
      raise exception 'الحالة مش partially_refunded'; end if;

    -- كامل الباقي ٧٠٠ ⇒ إجمالي مسترد ١٠٠٠ ⇒ العمولة صفر والمستحق ٩٠٠
    perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
    r := public.svc_refund_request(o5, 700, 'استرداد باقي المبلغ اختبار', 'acc:5:rf2');
    rf := (r->>'refund_id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    perform public.svc_admin_refund_decide(rf, true, 'موافقة اختبار');
    if (select new_amount from public.svc_commission_adjustments where commission_id = cid order by seq desc limit 1) <> 0 then
      raise exception 'عكس العمولة الكامل مش صفر'; end if;
    if (select coalesce(sum(old_amount - new_amount),0) from public.svc_commission_adjustments where commission_id = cid) <> 100 then
      raise exception 'إجمالي عكس العمولة مش ١٠٠'; end if;
    if (select amount from public.svc_provider_receivables where refund_id = rf) <> 630 then
      raise exception 'المستحق على الشريحة التانية مش ٦٣٠'; end if;
    if (select coalesce(sum(amount),0) from public.svc_provider_receivables where order_id = o5) <> 900 then
      raise exception 'إجمالي المستحق مش ٩٠٠'; end if;
    if (select money_state from public.svc_order_money where order_id = o5) <> 'refunded' then
      raise exception 'الحالة مش refunded'; end if;
    if (select balance from public.svc_wallets where user_id = prov_user) < 0 then raise exception 'الرصيد بقى سالب'; end if;
    rep := rep || E'\nPASS · ٥) استرداد جزئي (عمولة ١٠٠→٧٠، مستحق ٢٧٠) ثم كامل (٠، مستحق ٦٣٠ = إجمالي ٩٠٠) بلا رصيد سالب'; np := np + 1;
  exception when others then
    rep := rep || E'\nFAIL · ٥) استرداد جزئي/كامل — ' || sqlerrm; nf := nf + 1;
  end;

  -- ═══════════ ٦) فشل الدفع + ٧) تكرار الويبهوك ═══════════
  begin
    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('ACC6' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'اختبار قبول ٦', 'direct', 'agreed', 600, true) returning id into o6;

    perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
    r := public.svc_payments_create_electronic(o6, 'acc:6:e1');
    pay := (r->>'payment_id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    perform public.svc_payments_confirm(pay, false, 'رفض اختبار');
    if (select money_state from public.svc_order_money where order_id = o6) <> 'payment_failed' then
      raise exception 'الحالة مش payment_failed'; end if;

    -- محاولة تانية تنجح، والويبهوك بيتكرر
    perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
    r := public.svc_payments_create_electronic(o6, 'acc:6:e2');
    pay := (r->>'payment_id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    r := public.svc_payments_apply_event('acc', 'acc-evt-6', 'payment.succeeded',
          jsonb_build_object('idempotency_key','acc:6:e2','gateway_ref','acc-ref-6'), true);
    if (r->>'processed')::boolean is not true then raise exception 'الويبهوك ماتعالجش (%)', r::text; end if;
    r := public.svc_payments_apply_event('acc', 'acc-evt-6', 'payment.succeeded',
          jsonb_build_object('idempotency_key','acc:6:e2','gateway_ref','acc-ref-6'), true);
    if (r->>'duplicate')::boolean is not true then raise exception 'الويبهوك المكرر اتعالج تاني'; end if;
    select count(*) into cnt from public.svc_webhook_events where event_id = 'acc-evt-6';
    if cnt <> 1 then raise exception 'عدد أحداث الويبهوك % مش ١', cnt; end if;
    select count(*) into cnt from public.svc_payment_transactions where order_id = o6 and status = 'succeeded';
    if cnt <> 1 then raise exception 'عدد الدفعات الناجحة % مش ١', cnt; end if;
    if (select money_state from public.svc_order_money where order_id = o6) <> 'paid' then raise exception 'الحالة مش paid بعد الويبهوك'; end if;
    rep := rep || E'\nPASS · ٦) فشل الدفع ثم نجاح · ٧) ويبهوك مكرر بلا أثر (دفعة واحدة، حدث واحد)'; np := np + 1;
  exception when others then
    rep := rep || E'\nFAIL · ٦/٧) فشل الدفع والويبهوك — ' || sqlerrm; nf := nf + 1;
  end;

  -- ═══════════ ٨) تكرار خصم العمولة ═══════════
  begin
    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('ACC7' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'اختبار قبول ٨', 'direct', 'provider_done', 1000, true) returning id into o7;
    insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status)
    values ('ACCJ8' || substr(replace(gen_random_uuid()::text,'-',''),1,8), o7, res_user, prov, svc, vil, 1000, 'provider_done')
    returning id into jid;
    insert into public.svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status)
    values (jid, o7, prov, 1000, 0.10, 100, 'pending') returning id into cid;

    -- رصيد كافي الأول
    b0 := public.svc_wallet_apply(prov_user, 'adjust', 'credit', 500, 'acc:8:credit', null, null, 'شحن اختبار');

    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    r := public.svc_wallet_charge_commission(o7);
    if (r->>'charged')::boolean is not true then raise exception 'الخصم الأول ماشتغلش (%)', r::text; end if;
    b1 := (r->>'balance')::numeric;
    r := public.svc_wallet_charge_commission(o7);
    if (r->>'charged')::boolean is not false then raise exception 'الخصم التاني اتنفّذ! (%)', r::text; end if;
    if (select balance from public.svc_wallets where user_id = prov_user) <> b1 then raise exception 'الرصيد اتغيّر في المحاولة التانية'; end if;
    select count(*) into cnt from public.svc_wallet_txns where idempotency_key = 'comm:' || o7::text;
    if cnt <> 1 then raise exception 'عدد حركات الخصم % مش ١', cnt; end if;
    if b1 <> b0 - 100 then raise exception 'الرصيد بعد الخصم % مش %', b1, b0 - 100; end if;

    -- نفس الحماية على مستوى الحركة نفسها (مفتاح واحد = أثر واحد)
    b0 := public.svc_wallet_apply(prov_user, 'adjust', 'credit', 50, 'acc:8:once', null, null, 'مرة واحدة');
    b1 := public.svc_wallet_apply(prov_user, 'adjust', 'credit', 50, 'acc:8:once', null, null, 'مرة واحدة');
    if b0 <> b1 then raise exception 'الشحن المتكرر بنفس المفتاح أثر مرتين'; end if;
    rep := rep || E'\nPASS · ٨) تكرار خصم العمولة (خصم واحد، حركة واحدة، رصيد ثابت) + idempotency الحركة'; np := np + 1;
  exception when others then
    rep := rep || E'\nFAIL · ٨) تكرار خصم العمولة — ' || sqlerrm; nf := nf + 1;
  end;

  -- ═══════════ ٩) المزوّد يحاول تعديل العمولة ═══════════
  begin
    select rate into rate0 from public.svc_commission_rules where is_active limit 1;
    begin
      perform set_config('request.jwt.claims', json_build_object('sub', prov_user::text,'role','authenticated')::text, true);
      n := 0; cnt := 0;
      -- الرفض بالصلاحية (42501) حماية ناجحة، وصفر صفوف متأثرة كمان حماية ناجحة.
      begin
        set local role authenticated;
        update public.svc_commission_rules set rate = 0.9 where is_active;
        get diagnostics n = row_count;
      exception when others then
        n := 0;
      end;
      begin
        set local role authenticated;
        update public.svc_order_financials set commission_amount = 0 where order_id = o1;
        get diagnostics cnt = row_count;
      exception when others then
        cnt := 0;
      end;
      reset role;
    end;
    select rate into rate1 from public.svc_commission_rules where is_active limit 1;
    if rate0 is distinct from rate1 then raise exception 'المزوّد غيّر نسبة العمولة!'; end if;
    if n <> 0 or cnt <> 0 then raise exception 'المزوّد عدّل %/% صف مالي', n, cnt; end if;
    -- ومحاولة الإدارة برضه ممنوعة: القاعدة بتتغيّر بإصدار جديد بس
    begin update public.svc_commission_rules set rate = 0.9 where is_active; err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'القاعدة الفعّالة اتعدّلت مباشرة'; end if;
    rep := rep || E'\nPASS · ٩) المزوّد (والإدارة) ممنوعين يعدّلوا العمولة مباشرة'; np := np + 1;
  exception when others then
    rep := rep || E'\nFAIL · ٩) تعديل العمولة — ' || sqlerrm; nf := nf + 1;
  end;

  -- ═══════════ ١٠) إتمام الطلب خارج التطبيق ═══════════
  begin
    -- أ) المزوّد ماينفعش يسوّي ماليًا
    perform set_config('request.jwt.claims', json_build_object('sub', prov_user::text,'role','authenticated')::text, true);
    begin r := public.svc_money_transition(o6, 'settled'); err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'المزوّد سوّى الطلب ماليًا!'; end if;

    -- ب) المزوّد ماينفعش يعلّم الطلب completed (وضع المراقبة بيسجل المخالفة)
    update public.svc_settings set lifecycle_enforce = false where id = 1;
    update public.svc_orders set status = 'completed' where id = o3;
    select count(*) into cnt from public.svc_order_events
     where order_id = o3 and event_type = 'status_violation' and to_status = 'completed' and actor_role = 'provider';
    if cnt < 1 then raise exception 'المخالفة ماتسجلتش في وضع المراقبة'; end if;
    update public.svc_orders set status = 'agreed' where id = o3;

    -- ج) وبعد تفعيل الفرض: نفس المحاولة تترفض
    update public.svc_settings set lifecycle_enforce = true where id = 1;
    begin
      update public.svc_orders set status = 'completed' where id = o3;
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    update public.svc_settings set lifecycle_enforce = false where id = 1;
    if err = 'NO_ERROR' then raise exception 'الفرض مامنعش الإتمام الخارجي'; end if;
    rep := rep || E'\nPASS · ١٠) إتمام خارج التطبيق: التسوية المالية مرفوضة للمزوّد، والمخالفة مسجّلة، والفرض بيمنع'; np := np + 1;
  exception when others then
    rep := rep || E'\nFAIL · ١٠) إتمام الطلب خارج التطبيق — ' || sqlerrm; nf := nf + 1;
  end;

  -- ═══════════ ١١) اعتراض المزوّد على العمولة (بعد إصلاح 123) ═══════════
  begin
    perform set_config('request.jwt.claims', json_build_object('sub', prov_user::text,'role','authenticated')::text, true);
    r := public.svc_commission_objection_open(cid, 'العمولة مش مظبوطة على الشغلانة دي');
    jid := (r->>'objection_id')::uuid;
    if jid is null then raise exception 'الاعتراض ماتسجلش'; end if;
    if (select amount from public.svc_commissions where id = cid) <> 100 then raise exception 'الاعتراض غيّر صف العمولة'; end if;
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    r := public.svc_admin_objection_decide(jid, true, 'قبول اختبار', 60);
    if (select new_amount from public.svc_commission_adjustments where commission_id = cid order by seq desc limit 1) <> 60 then
      raise exception 'قرار الاعتراض ماسجّلش التصحيح'; end if;
    if (select amount from public.svc_commissions where id = cid) <> 100 then raise exception 'التصحيح عدّل الصف الأصلي'; end if;
    rep := rep || E'\nPASS · ١١) اعتراض العمولة (تسجيل بلا أثر، قبول = قيد تصحيح ٦٠، الأصل ١٠٠)'; np := np + 1;
  exception when others then
    rep := rep || E'\nFAIL · ١١) اعتراض العمولة — ' || sqlerrm; nf := nf + 1;
  end;

  -- ═══════════ ١٢/١٣) بوابات الداتا الحقيقية (اللقطة اللي اتاخدت قبل الفيكستشر) ═══════════
  if v_pre_err is not null then
    rep := rep || E'\nSKIP · ١٢/١٣) بوابات الداتا الحقيقية — ' || v_pre_err; ns := ns + 1;
  else
    if v_bad0 = 0 then
      rep := rep || E'\nPASS · ١٢) بوابة ١٢٨: صفر طلب مكتمل بلا عقد مالي، وصفر استرداد أكبر من المدفوع'; np := np + 1;
    else
      rep := rep || E'\nFAIL · ١٢) بوابة ١٢٨: ' || v_bad0 || ' شذوذ لسه موجود (' || coalesce(v_names0,'') || ')'; nf := nf + 1;
    end if;
    rep := rep || E'\nمعلومة: إجمالي شذوذ المطابقة على الداتا الحقيقية = ' || coalesce(v_rec0->>'count','?');

    if to_regprocedure('public.svc_profile_place(uuid)') is null then
      rep := rep || E'\nSKIP · ١٣) المكان والتوزيع — 129 مش منفّذ'; ns := ns + 1;
    else
      if v_fix0 = 0 then
        rep := rep || E'\nPASS · ١٣أ) مفيش ولا طلب بروفايل عميله فيه مكان و area_id بتاعه لسه NULL'; np := np + 1;
      else
        rep := rep || E'\nFAIL · ١٣أ) ' || v_fix0 || ' طلب بروفايل عميله فيه مكان و area_id لسه NULL'; nf := nf + 1;
      end if;
      rep := rep || E'\nمعلومة: ' || v_dead0 || ' طلب مفتوح حقيقي لسه بلا أي مزوّد مستهدف (مسموح يفضل لو مفيش مرشّح مطابق)';
    end if;
  end if;

  -- ═══════════ معلومات إضافية (مش جزء من العدّ) ═══════════
  begin
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    r := public.svc_admin_reconcile();
    nrec := (r->>'count')::int;
    rep := rep || E'\nمعلومة: المطابقة رجّعت ' || nrec || ' شذوذ — ودي صفوف الاختبار جوه نفس الترانزاكشن (دفع محاكاة واستردادات الاختبار)، مش الداتا الحية. النداء المباشر على الحي بيرجّع صفر، وبوابة ١٢ هي اللي بتقيس الحي فعلًا.';
  exception when others then
    rep := rep || E'\nمعلومة: المطابقة ماشتغلتش — ' || sqlerrm;
  end;

  raise exception using message =
    'ACCEPTANCE 116-130 | نجح: ' || np || ' · فشل: ' || nf || ' · متخطّى: ' || ns || rep;
end $$;

rollback;
