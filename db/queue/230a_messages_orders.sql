-- ================================================================
-- 230a_messages_orders.sql — نصوص المستخدم: الطلب، العرض، الاتفاق، الشغلانة، الإتمام، الاعتراض، التقييم، الدفع
-- المصدر: تعريفات الإنتاج الحيّة (286 دالة) — pg_get_functiondef حرفي.
-- القاعدة: نص بس. مفيش منطق ولا توقيع ولا errcode اتغيّر. مفيش مفتاح ولا معرّف اتغيّر.
-- كل دالة: قايمة قبل/بعد، وبعدها التعريف الكامل.
-- الدوال اللي في ملفات الإصدار مش هنا — قايمتها في آخر 230d_messages_chat.sql.
-- ================================================================

-- القايمة:
--   1. svc_agreement_accept(uuid)  (3 رسالة)
--   2. svc_agreement_versions_guard()  (2 رسالة)
--   3. svc_cancel_order(uuid,text)  (4 رسالة)
--   4. svc_collection_submit(uuid,numeric,text,text,text,text,numeric)  (10 رسالة)
--   5. svc_commission_adjust(uuid,numeric,text)  (4 رسالة)
--   6. svc_commission_calc(numeric,numeric,numeric,numeric,numeric,numeric,numeric,uuid)  (1 رسالة)
--   7. svc_commission_immutable()  (1 رسالة)
--   8. svc_commission_objection_open(uuid,text,jsonb)  (2 رسالة)
--   9. svc_commission_rules_guard()  (2 رسالة)
--  10. svc_commission_settlement_confirm(uuid,text,text,jsonb)  (3 رسالة)
--  11. svc_conversation_for_order(uuid)  (1 رسالة)
--  12. svc_create_order(uuid,text,uuid,text,numeric,numeric,timestamp with time zone,uuid[],numeric,text,jsonb)  (14 رسالة)
--  13. svc_create_order_draft(uuid,text,uuid,text,numeric,numeric,timestamp with time zone,uuid[],numeric,text,jsonb)  (7 رسالة)
--  14. svc_discard_order_draft(uuid)  (3 رسالة)
--  15. svc_dispute_attach_evidence(uuid,jsonb)  (5 رسالة)
--  16. svc_dispute_detail(uuid)  (2 رسالة)
--  17. svc_issue_receipt(uuid)  (3 رسالة)
--  18. svc_job_completion_get(uuid)  (1 رسالة)
--  19. svc_job_completion_note(uuid,text)  (4 رسالة)
--  20. svc_job_completion_proofs(uuid,text[])  (6 رسالة)
--  21. svc_job_detail(uuid)  (1 رسالة)
--  22. svc_job_open(uuid)  (1 رسالة)
--  23. svc_job_set_final(uuid,numeric)  (4 رسالة)
--  24. svc_job_set_status(uuid,text,text)  (8 رسالة)
--  25. svc_my_orders(text,integer)  (1 رسالة)
--  26. svc_open_dispute(uuid,text)  (4 رسالة)
--  27. svc_open_job_dispute(uuid,text)  (1 رسالة)
--  28. svc_order_detail(uuid)  (2 رسالة)
--  29. svc_order_disputes(uuid)  (2 رسالة)
--  30. svc_order_events_list(uuid)  (1 رسالة)
--  31. svc_order_financials_get(uuid)  (2 رسالة)
--  32. svc_order_media_add(uuid,text,text,bigint,text)  (6 رسالة)
--  33. svc_order_media_list(uuid)  (1 رسالة)
--  34. svc_order_media_remove(uuid)  (2 رسالة)
--  35. svc_order_messages_paged(uuid,text,integer)  (2 رسالة)
--  36. svc_order_money_guard()  (2 رسالة)
--  37. svc_order_set_answers(uuid,jsonb)  (5 رسالة)
--  38. svc_order_snapshot_get(uuid)  (1 رسالة)
--  39. svc_order_status_guard()  (1 رسالة)
--  40. svc_orders_area_open_trg()  (1 رسالة)
--  41. svc_payment_paid(uuid)  (3 رسالة)
--  42. svc_payments_apply_event(text,text,text,jsonb,boolean)  (1 رسالة)
--  43. svc_payments_confirm(uuid,boolean,text)  (1 رسالة)
--  44. svc_payments_create_electronic(uuid,text)  (6 رسالة)
--  45. svc_payments_record_cash(uuid,numeric,text)  (6 رسالة)
--  46. svc_provider_reply_review(uuid,text)  (2 رسالة)
--  47. svc_publish_order(uuid,uuid[])  (11 رسالة)
--  48. svc_quote_agreement_guard()  (1 رسالة)
--  49. svc_quote_debt_guard()  (1 رسالة)
--  50. svc_quote_guard()  (2 رسالة)
--  51. svc_receipt_immutable()  (1 رسالة)
--  52. svc_refund_commission_trg()  (1 رسالة)
--  53. svc_refund_request(uuid,numeric,text,text)  (4 رسالة)
--  54. svc_submit_quote(uuid,numeric,text,integer)  (8 رسالة)
--  55. svc_submit_review(uuid,integer,text[],text)  (5 رسالة)
--  56. svc_update_order_draft(uuid,text,text,numeric,numeric,timestamp with time zone,uuid[],numeric,text,jsonb)  (7 رسالة)
--  57. svc_wallet_charge_commission(uuid)  (3 رسالة)
--  58. svc_withdraw_quote(uuid)  (5 رسالة)

-- مستنية الإصدار (مش في الملف ده): svc_accept_quote(uuid), svc_agree(uuid,uuid,numeric)


-- ##############################################################
-- svc_agreement_accept(uuid)
-- قبل:
--  1. لازم تسجل دخول
--  2. الاتفاقية مش موجودة
--  3. ده مش الإصدار الحالي
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. الاتفاقية مش موجودة.
--  3. ده مش الإصدار الحالي من الاتفاقية. حدّث الصفحة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_agreement_accept(p_version uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v public.svc_agreement_versions;
begin
  if auth.uid() is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode='P0001'; end if;
  select * into v from public.svc_agreement_versions where id = p_version;
  if v.id is null then raise exception 'الاتفاقية مش موجودة.' using errcode='P0001'; end if;
  if not v.is_current then raise exception 'ده مش الإصدار الحالي من الاتفاقية. حدّث الصفحة.' using errcode='P0001'; end if;
  insert into public.svc_agreement_acceptances(user_id, version_id, body_hash) values (auth.uid(), v.id, v.body_hash)
  on conflict (user_id, version_id) do nothing;
  return jsonb_build_object('ok', true, 'version', v.version);
end $function$

-- ##############################################################
-- svc_agreement_versions_guard()
-- قبل:
--  1. الاتفاقيات مابتتمسحش
--  2. نص الاتفاقية مابيتعدلش: انشر إصدار جديد
-- بعد:
--  1. الاتفاقيات مابتتمسحش. انشر إصدار جديد بدلها.
--  2. نص الاتفاقية مابيتعدلش. انشر إصدار جديد.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_agreement_versions_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if tg_op = 'DELETE' then raise exception 'الاتفاقيات مابتتمسحش. انشر إصدار جديد بدلها.' using errcode='P0001'; end if;
  if (new.kind, new.version, new.body, new.body_hash) is distinct from (old.kind, old.version, old.body, old.body_hash) then
    raise exception 'نص الاتفاقية مابيتعدلش. انشر إصدار جديد.' using errcode='P0001'; end if;
  return new;
end $function$

-- ##############################################################
-- svc_cancel_order(uuid,text)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
--  3. الطلب مقفول
--  4. مينفعش تلغي بعد ما المزّود وصل. كلّم الدعم.
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. الطلب مقفول. مينفعش يتعدل.
--  4. المزوّد وصل. الإلغاء بعد كده بيتعمل مع الدعم.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_cancel_order(p_order uuid, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); o public.svc_orders;
        is_resident boolean; is_provider boolean;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  is_resident := o.resident_id = uid;
  is_provider := pid is not null and o.provider_id = pid;
  if not (is_resident or is_provider or public.svc_is_admin()) then
    raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001';
  end if;
  if o.status in ('completed','cancelled') then raise exception 'الطلب مقفول. مينفعش يتعدل.' using errcode = 'P0001'; end if;
  if o.status in ('on_way','arrived','started','provider_done') and is_resident then
    raise exception 'المزوّد وصل. الإلغاء بعد كده بيتعمل مع الدعم.' using errcode = 'P0001';
  end if;
  if is_provider and o.status = 'agreed' then
    perform public.svc_discipline(pid, 'cancel_after_accept', -5, o.id, 'إلغاء بعد القبول');
    update public.svc_providers set cancelled_orders = cancelled_orders + 1, updated_at = now() where id = pid;
  end if;
  update public.svc_orders set status = 'cancelled', cancel_reason = p_reason,
         cancelled_by = case when is_resident then 'resident' when is_provider then 'provider' else 'admin' end,
         updated_at = now() where id = o.id;
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, uid, case when is_provider then 'provider' else 'resident' end,
          'الطلب اتلغى. ' || coalesce(p_reason,''), 'system');
  return jsonb_build_object('ok', true, 'status', 'cancelled');
end $function$

-- ##############################################################
-- svc_collection_submit(uuid,numeric,text,text,text,text,numeric)
-- قبل:
--  1. الشغلانة مش موجودة
--  2. المزوّد بس اللي يسجل التحصيل
--  3. فيه نزاع مفتوح على الشغلانة — التحصيل موقوف لحد قرار الإدارة
--  4. التحصيل بيتسجل بعد إتمام الشغلانة
--  5. المبلغ لازم يكون أكبر من صفر
--  6. طريقة دفع غير معروفة
--  7. إثبات التحصيل مطلوب (صورة أو ملف)
--  8. الشغلانة دي مجانية — مفيش عمولة تتحصّل
--  9. المبلغ المحصل لازم يكون أكبر من صفر
--  10. مفيش عمولة مسجلة على الشغلانة دي
-- بعد:
--  1. الشغلانة مش موجودة. ارجع لشغلاناتك.
--  2. المزوّد بس هو اللي يسجّل التحصيل.
--  3. فيه نزاع مفتوح على الشغلانة. التحصيل موقوف لحد قرار الإدارة.
--  4. التحصيل بيتسجل بعد ما الشغلانة تخلص.
--  5. المبلغ لازم يبقى أكبر من صفر.
--  6. طريقة الدفع مش معروفة. اختار كاش أو تحويل.
--  7. ارفع إثبات التحصيل: صورة أو ملف.
--  8. الشغلانة دي مجانية. مفيش عمولة عليها.
--  9. اكتب مبلغ التحصيل. لازم يبقى أكبر من صفر.
--  10. مفيش عمولة على الشغلانة دي.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_collection_submit(p_job uuid, p_amount numeric, p_method text, p_reference text DEFAULT NULL::text, p_proof_path text DEFAULT NULL::text, p_note text DEFAULT NULL::text, p_collected_amount numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs; cid uuid; cidc uuid; amt numeric; camt numeric; cst text;
begin
  select * into j from svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة. ارجع لشغلاناتك.' using errcode = 'P0001'; end if;
  if not svc_is_admin() then
    if svc_my_provider_id() is distinct from j.provider_id then raise exception 'المزوّد بس هو اللي يسجّل التحصيل.' using errcode = 'P0001'; end if;
  end if;
  if public.svc_dispute_open_for(j.id, j.order_id) then
    raise exception 'فيه نزاع مفتوح على الشغلانة. التحصيل موقوف لحد قرار الإدارة.' using errcode = 'P0001';
  end if;
  if j.status <> 'completed' then raise exception 'التحصيل بيتسجل بعد ما الشغلانة تخلص.' using errcode = 'P0001'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'المبلغ لازم يبقى أكبر من صفر.' using errcode = 'P0001'; end if;
  if p_method not in ('cash','instapay','vodafone_cash','bank_transfer','wallet','other') then raise exception 'طريقة الدفع مش معروفة. اختار كاش أو تحويل.' using errcode = 'P0001'; end if;
  if p_proof_path is null or p_proof_path = '' then raise exception 'ارفع إثبات التحصيل: صورة أو ملف.' using errcode = 'P0001'; end if;
  select id, amount, status into cidc, camt, cst from svc_commissions where job_id = j.id;
  -- 110: الشغلانة اللي مالهاش عمولة (أول ٣ مجانية) مفيش عليها حاجة تتحصّل.
  if cidc is not null and (coalesce(camt, 0) = 0 or cst = 'waived') then
    raise exception 'الشغلانة دي مجانية. مفيش عمولة عليها.' using errcode = 'P0001';
  end if;
  if p_collected_amount is not null then
    if p_collected_amount <= 0 then raise exception 'اكتب مبلغ التحصيل. لازم يبقى أكبر من صفر.' using errcode = 'P0001'; end if;
    if cidc is null then raise exception 'مفيش عمولة على الشغلانة دي.' using errcode = 'P0001'; end if;
    amt := camt;
  else
    amt := p_amount;
  end if;
  insert into svc_collections(job_id, order_id, provider_id, commission_id, amount, method, reference, proof_path,
      proof_note, submitted_by, is_test, collected_amount)
  values (j.id, j.order_id, j.provider_id, cidc, amt, p_method, p_reference, p_proof_path, p_note, auth.uid(), j.is_test, p_collected_amount)
  returning id into cid;
  perform svc_notify(j.resident_id, 'finance', 'تم تسجيل تحصيل', 'المزوّد سجل تحصيل عمولة ' || amt || ' جنيه في انتظار مراجعة الإدارة.', j.order_id);
  return jsonb_build_object('ok', true, 'collection_id', cid, 'status', 'pending', 'amount', amt, 'collected_amount', p_collected_amount);
end $function$

-- ##############################################################
-- svc_commission_adjust(uuid,numeric,text)
-- قبل:
--  1. سبب التصحيح مطلوب
--  2. المبلغ غير صحيح
--  3. العمولة مش موجودة
--  4. العمولة اتحصلت بالفعل — التصحيح بقيد عكسي مش بتعديل
-- بعد:
--  1. اكتب سبب التصحيح.
--  2. المبلغ غلط. راجع الرقم وجرّب تاني.
--  3. مفيش عمولة على الشغلانة دي.
--  4. العمولة اتحصلت خلاص. صحّحها بقيد عكسي، مش بتعديل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_commission_adjust(p_commission uuid, p_base numeric, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare c public.svc_commissions; amt numeric; delta numeric; dir text;
begin
  if p_reason is null or btrim(p_reason) = '' then
    raise exception 'اكتب سبب التصحيح.' using errcode = 'P0001';
  end if;
  if p_base is null or p_base < 0 then
    raise exception 'المبلغ غلط. راجع الرقم وجرّب تاني.' using errcode = 'P0001';
  end if;
  select * into c from public.svc_commissions where id = p_commission for update;
  if c.id is null then raise exception 'مفيش عمولة على الشغلانة دي.' using errcode = 'P0001'; end if;
  if c.status = 'collected' then
    raise exception 'العمولة اتحصلت خلاص. صحّحها بقيد عكسي، مش بتعديل.' using errcode = 'P0001';
  end if;
  amt := round(p_base * c.rate, 2);
  if amt = c.amount and p_base = c.base_amount then
    return jsonb_build_object('ok', true, 'changed', false, 'amount', c.amount, 'base', c.base_amount);
  end if;
  perform set_config('app.commission_adjust', 'on', true);
  perform set_config('app.reason', p_reason, true);
  update public.svc_commissions set base_amount = p_base, amount = amt where id = c.id;
  insert into public.svc_commission_adjustments(commission_id, old_base, new_base, old_amount, new_amount, reason)
  values (c.id, c.base_amount, p_base, c.amount, amt, p_reason);
  delta := round(amt - c.amount, 2);
  if delta <> 0 then
    dir := case when delta > 0 then 'out' else 'in' end;
    insert into public.svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, reference, idempotency_key, created_by)
    values ('commission', c.job_id, c.order_id, c.provider_id, c.provider_id, abs(delta), dir, 'adjustment', p_reason,
            'commission_adjust:' || c.id || ':' || to_char(clock_timestamp(), 'YYYYMMDDHH24MISSUS'), auth.uid());
  end if;
  return jsonb_build_object('ok', true, 'changed', true, 'old_amount', c.amount, 'amount', amt, 'base', p_base, 'rate', c.rate, 'ledger_delta', delta);
end $function$

-- ##############################################################
-- svc_commission_calc(numeric,numeric,numeric,numeric,numeric,numeric,numeric,uuid)
-- قبل:
--  1. مفيش قاعدة عمولة فعّالة
-- بعد:
--  1. مفيش قاعدة عمولة شغّالة. فعّل قاعدة الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_commission_calc(p_service numeric, p_discount numeric DEFAULT 0, p_travel numeric DEFAULT 0, p_materials numeric DEFAULT 0, p_taxes numeric DEFAULT 0, p_payment_fee numeric DEFAULT 0, p_other numeric DEFAULT 0, p_rule uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_commission_rules; base numeric; comm numeric; net numeric; disc numeric;
begin
  if p_rule is null then select * into r from public.svc_commission_rules where is_active limit 1;
  else select * into r from public.svc_commission_rules where id = p_rule; end if;
  if r.id is null then raise exception 'مفيش قاعدة عمولة شغّالة. فعّل قاعدة الأول.' using errcode='P0001'; end if;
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
end $function$

-- ##############################################################
-- svc_commission_immutable()
-- قبل:
--  1. قيمة العمولة محسوبة ومقفولة: مينفعش تتعدل
-- بعد:
--  1. العمولة محسوبة ومقفولة. مينفعش تتعدل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_commission_immutable()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_agreed numeric; v_amt numeric; v_before jsonb; v_pinned boolean := false;
begin
  -- تصحيح إداري صريح: مدير + العلامة. ده المسار الوحيد اللي مسموح يغيّر الوعاء.
  if coalesce(current_setting('app.commission_adjust', true), '') = 'on'
     and coalesce(public.svc_is_admin(), false) then
    return new;
  end if;

  v_agreed := public.svc_commission_base_price(new.order_id);
  if v_agreed is not null and v_agreed > 0 then
    if new.status = 'waived' then
      v_amt := 0;
    else
      v_amt := public.svc_money_round(v_agreed * coalesce(new.rate, 0));
    end if;
    if new.base_amount <> v_agreed or new.amount <> v_amt then
      v_before := jsonb_build_object('base_amount', new.base_amount, 'amount', new.amount, 'rate', new.rate);
      new.base_amount := v_agreed;
      new.amount := v_amt;
      v_pinned := true;
      perform public.svc_audit_write('commission_base_pinned', 'commission', new.id::text, v_before,
        jsonb_build_object('base_amount', v_agreed, 'amount', v_amt, 'rate', new.rate),
        'العمولة على السعر المتفق عليه: الوعاء اترجّع من ' || coalesce(v_before->>'base_amount', '-')
        || ' لـ ' || v_agreed::text);
    end if;
  end if;

  if v_pinned then
    return new;
  end if;

  -- اللي فاضل زي الأول: أي تغيير في الوعاء أو النسبة أو المبلغ ممنوع
  if new.base_amount <> old.base_amount or new.rate <> old.rate or new.amount <> old.amount then
    raise exception 'العمولة محسوبة ومقفولة. مينفعش تتعدل.' using errcode = 'P0001';
  end if;
  return new;
end $function$

-- ##############################################################
-- svc_commission_objection_open(uuid,text,jsonb)
-- قبل:
--  1. مالكش ملف مزّود
--  2. العمولة مش موجودة
-- بعد:
--  1. الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.
--  2. مفيش عمولة على الشغلانة دي.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_commission_objection_open(p_commission uuid, p_reason text, p_evidence jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); c public.svc_commissions; v_id uuid;
begin
  if pid is null then raise exception 'الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.' using errcode='P0001'; end if;
  select * into c from public.svc_commissions where id = p_commission;
  if c.id is null or c.provider_id <> pid then raise exception 'مفيش عمولة على الشغلانة دي.' using errcode='P0001'; end if;
  insert into public.svc_commission_objections(provider_id, commission_id, order_id, reason, evidence)
  values (pid, c.id, c.order_id, p_reason, coalesce(p_evidence,'[]'::jsonb)) returning svc_commission_objections.id into v_id;
  insert into public.svc_objection_log(objection_id, actor, action, note) values (v_id, auth.uid(), 'opened', p_reason);
  return jsonb_build_object('ok', true, 'objection_id', v_id, 'note', 'الاعتراض ماوقفش التسوية. الإدارة هتراجعه.');
end $function$

-- ##############################################################
-- svc_commission_rules_guard()
-- قبل:
--  1. قواعد العمولة مابتتمسحش
--  2. قاعدة العمولة مابتتعدلش: اعمل إصدار جديد
-- بعد:
--  1. قواعد العمولة مابتتمسحش. اقفل القاعدة بدلها.
--  2. القاعدة مابتتعدلش. اعمل إصدار جديد.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_commission_rules_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if tg_op = 'DELETE' then raise exception 'قواعد العمولة مابتتمسحش. اقفل القاعدة بدلها.' using errcode='P0001'; end if;
  -- الاستثناء الوحيد: إيقاف قاعدة (is_active/effective_to). أي قيمة تانية = إصدار جديد.
  if (new.rate, new.include_travel_fee, new.include_materials, new.include_taxes, new.include_payment_fees,
      new.discounts_reduce_base, new.payment_fee_bearer, new.version)
     is distinct from
     (old.rate, old.include_travel_fee, old.include_materials, old.include_taxes, old.include_payment_fees,
      old.discounts_reduce_base, old.payment_fee_bearer, old.version) then
    raise exception 'القاعدة مابتتعدلش. اعمل إصدار جديد.' using errcode='P0001';
  end if;
  return new;
end $function$

-- ##############################################################
-- svc_commission_settlement_confirm(uuid,text,text,jsonb)
-- قبل:
--  1. التسوية مش موجودة
--  2. التسوية دي مش بوابة
--  3. التسوية معكوسة
-- بعد:
--  1. التسوية مش موجودة.
--  2. التسوية دي مش من بوابة الدفع.
--  3. التسوية معكوسة خلاص.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_commission_settlement_confirm(p_settlement uuid, p_gateway text, p_gateway_ref text, p_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_commission_settlements;
begin
  select * into s from public.svc_commission_settlements where id = p_settlement for update;
  if s.id is null then raise exception 'التسوية مش موجودة.' using errcode = 'P0001'; end if;
  if s.method <> 'gateway' then raise exception 'التسوية دي مش من بوابة الدفع.' using errcode = 'P0001'; end if;
  if s.status = 'confirmed' then return jsonb_build_object('ok', true, 'status', 'confirmed', 'idempotent', true); end if;
  if s.status = 'reversed' then raise exception 'التسوية معكوسة خلاص.' using errcode = 'P0001'; end if;
  update public.svc_commission_settlements
     set status = 'confirmed', gateway = p_gateway, gateway_ref = p_gateway_ref,
         gateway_payload = coalesce(p_payload, '{}'::jsonb), confirmed_by = auth.uid(),
         confirmed_at = now(), updated_at = now()
   where id = s.id;
  perform public.svc_audit_write('commission_settlement_confirm', 'commission_settlement', s.id::text,
    jsonb_build_object('status', s.status),
    jsonb_build_object('status', 'confirmed', 'gateway', p_gateway, 'gateway_ref', p_gateway_ref), 'تأكيد بوابة دفع');
  return jsonb_build_object('ok', true, 'status', 'confirmed');
end $function$

-- ##############################################################
-- svc_conversation_for_order(uuid)
-- قبل:
--  1. الطلب مش موجود
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_conversation_for_order(p_order uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o svc_orders; cid uuid;
begin
  select * into o from svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  insert into svc_conversations(order_id, job_id, resident_id, provider_id, kind)
  values (o.id, (select id from svc_jobs where order_id = o.id), o.resident_id, o.provider_id, 'order')
  on conflict (order_id) do nothing;
  select id into cid from svc_conversations where order_id = o.id;
  update svc_messages set conversation_id = cid where order_id = o.id and conversation_id is null;
  return cid;
end $function$

-- ##############################################################
-- svc_create_order(uuid,text,uuid,text,numeric,numeric,timestamp with time zone,uuid[],numeric,text,jsonb)
-- قبل:
--  1. لازم تسجل دخول
--  2. وصلت للحد اليومي لعدد الطلبات (%). جرّب تاني بكرة.
--  3. الخدمة مش موجودة
--  4. القسم ده لسه قريبًا ومش متاح للطلب دلوقتي
--  5. أقل مبلغ للطلب % ج.
--  6. نوع الطلب غير معروف
--  7. حدّد منطقتك أو قريتك في حسابك الأول (أو ابعت القرية مع الطلب) — مينفعش يتعمل طلب من غير مكان
--  8. المنطقة دي لسه مش مفتوحة، هتفتح قريب. سجّل اهتمامك وهنبلغك أول ما مزوّدين يشتغلوا فيها.
--  9. اختار مزوّد واحد للطلب المباشر
--  10. أقصى عدد مزوّدين للعرض %
--  11. المزوّد ده مش متاح للطلب المباشر دلوقتي — حسابه لسه مش معتمد. اختار مزوّد تاني، أو ابعت طلب عروض سعر وهنوصّله لمزوّدين تانيين.
--  12. مفيش ولا مزوّد معتمد في المزوّدين اللي اخترتهم — اختار غيرهم أو ابعت طلب عروض سعر.
--  13. اختار مزوّد واحد على الأقل للطلب
--  14. مفيش مزوّدين متاحين للخدمة دي في منطقتك لسه. سجّل اهتمامك وهنبلغك أول ما حد يشتغل فيها.
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. وصلت لحد % طلبات في اليوم. جرّب تاني بكرة.
--  3. الخدمة مش موجودة. اختار خدمة تانية.
--  4. القسم ده لسه مش مفتوح للطلب. هنبلغك أول ما يفتح.
--  5. أقل مبلغ للطلب % جنيه. زوّد المبلغ.
--  6. نوع الطلب مش مفهوم. اختار طلب عروض أو طلب مباشر.
--  7. حدّد منطقتك في حسابك الأول. مفيش طلب من غير مكان.
--  8. المنطقة دي لسه مش مفتوحة. سجّل اهتمامك وهنبلغك أول ما مزوّد يشتغل فيها.
--  9. اختار مزوّد واحد للطلب المباشر.
--  10. أقصى عدد مزوّدين للطلب %. قلّل العدد.
--  11. المزوّد ده حسابه لسه مش معتمد. اختار مزوّد تاني، أو ابعت طلب عروض سعر.
--  12. مفيش مزوّد معتمد في اللي اخترتهم. اختار غيرهم، أو ابعت طلب عروض سعر.
--  13. اختار مزوّد واحد على الأقل.
--  14. مفيش مزوّدين للخدمة دي في منطقتك لسه. سجّل اهتمامك وهنبلغك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_create_order(p_service uuid, p_description text, p_village uuid DEFAULT NULL::uuid, p_address text DEFAULT NULL::text, p_lat numeric DEFAULT NULL::numeric, p_lng numeric DEFAULT NULL::numeric, p_scheduled timestamp with time zone DEFAULT NULL::timestamp with time zone, p_targets uuid[] DEFAULT '{}'::uuid[], p_estimate numeric DEFAULT NULL::numeric, p_mode text DEFAULT 'quotes'::text, p_photos jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  uid uuid := auth.uid();
  s public.svc_settings;
  cat uuid;
  o public.svc_orders;
  n int;
  tgt uuid;
  vid uuid;
  v_area uuid;
  v_place jsonb;
  v_auto boolean;
  v_cands uuid[];
begin
  if uid is null then
    raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001';
  end if;

  s := public.svc_setting();

  if (select count(*) from public.svc_orders o2
       where o2.resident_id = uid
         and o2.status <> 'draft'
         and o2.created_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
     ) >= coalesce(s.max_orders_per_day, 10) then
    raise exception 'وصلت لحد % طلبات في اليوم. جرّب تاني بكرة.', coalesce(s.max_orders_per_day, 10) using errcode = 'P0001';
  end if;

  select sv.category_id into cat from public.svc_services sv where sv.id = p_service and sv.is_active;
  if cat is null then
    raise exception 'الخدمة مش موجودة. اختار خدمة تانية.' using errcode = 'P0001';
  end if;

  if (select status from public.svc_categories where id = cat) <> 'active' then
    raise exception 'القسم ده لسه مش مفتوح للطلب. هنبلغك أول ما يفتح.' using errcode = 'P0001';
  end if;

  if p_estimate is not null and p_estimate < s.min_order_amount then
    raise exception 'أقل مبلغ للطلب % جنيه. زوّد المبلغ.', s.min_order_amount using errcode = 'P0001';
  end if;

  if coalesce(p_mode,'quotes') not in ('direct','quotes') then
    raise exception 'نوع الطلب مش مفهوم. اختار طلب عروض أو طلب مباشر.' using errcode = 'P0001';
  end if;

  -- المكان
  v_place := public.svc_profile_place(uid);
  vid := coalesce(p_village, (v_place->>'village_id')::uuid);
  v_area := (v_place->>'area_id')::uuid;

  if vid is not null then
    select x.area_id into v_area from public.svc_villages x where x.id = vid;
  elsif p_village is not null then
    select x.id into v_area from public.svc_areas x where x.id = p_village;
    if v_area is not null then vid := null; end if;
  end if;

  if v_area is null then
    raise exception 'حدّد منطقتك في حسابك الأول. مفيش طلب من غير مكان.' using errcode = 'P0001';
  end if;

  if not exists (select 1 from public.svc_areas a where a.id = v_area and a.is_open) then
    raise exception 'المنطقة دي لسه مش مفتوحة. سجّل اهتمامك وهنبلغك أول ما مزوّد يشتغل فيها.' using errcode = 'P0001';
  end if;

  n := coalesce(array_length(p_targets, 1), 0);

  if p_mode = 'direct' and n <> 1 then
    raise exception 'اختار مزوّد واحد للطلب المباشر.' using errcode = 'P0001';
  end if;

  if p_mode = 'quotes' and n > s.max_quote_targets then
    raise exception 'أقصى عدد مزوّدين للطلب %. قلّل العدد.', s.max_quote_targets using errcode = 'P0001';
  end if;

  -- 199: التارجت لازم يكون موجود ومعتمد — مفيش طلب بيتعمل من غير مزوّد.
  -- كان قبل كده السطر بيتخطّى بصمت لو verification_status <> 'approved'
  -- فالطلب المباشر كان بيتسجل بمزوّد ولا حاجة، ويفضل مفتوح كأنه طلب عادي.
  if n > 0 then
    if coalesce(p_mode,'quotes') = 'direct' then
      tgt := p_targets[1];
      if not exists (select 1 from public.svc_providers p
                      where p.id = tgt and p.verification_status = 'approved') then
        raise exception 'المزوّد ده حسابه لسه مش معتمد. اختار مزوّد تاني، أو ابعت طلب عروض سعر.' using errcode = 'P0001';
      end if;
    elsif not exists (select 1 from unnest(p_targets) as tt(pid)
                        join public.svc_providers p on p.id = tt.pid
                       where p.verification_status = 'approved') then
      raise exception 'مفيش مزوّد معتمد في اللي اخترتهم. اختار غيرهم، أو ابعت طلب عروض سعر.' using errcode = 'P0001';
    end if;
  end if;

  -- التوزيع التلقائي: بنحسب المرشّحين **قبل** الإنشاء، ولو مفيش حد بنرفض قبل أي كتابة
  v_auto := coalesce((select auto_target_area_orders from public.svc_settings where id = 1), true);

  if coalesce(p_mode,'quotes') = 'quotes' and n = 0 then
    if not v_auto then
      raise exception 'اختار مزوّد واحد على الأقل.' using errcode = 'P0001';
    end if;
    v_cands := public.svc_candidate_providers(p_service, vid, v_area, s.max_quote_targets);
    if coalesce(array_length(v_cands, 1), 0) = 0 then
      raise exception 'مفيش مزوّدين للخدمة دي في منطقتك لسه. سجّل اهتمامك وهنبلغك.' using errcode = 'P0001';
    end if;
  end if;

  insert into public.svc_orders(code, resident_id, service_id, category_id, village_id, area_id, description, photos, address_text, lat, lng, scheduled_at, mode, status, estimate_max, response_deadline)
  values (public.svc_order_code(), uid, p_service, cat, vid, v_area, coalesce(p_description,''), coalesce(p_photos,'[]'::jsonb), p_address, p_lat, p_lng, p_scheduled, coalesce(p_mode,'quotes'), 'sent', p_estimate, now() + make_interval(mins => s.provider_response_min))
  returning * into o;

  foreach tgt in array coalesce(p_targets, '{}') loop
    insert into public.svc_order_targets(order_id, provider_id)
    select o.id, tgt where exists (select 1 from public.svc_providers p where p.id = tgt and p.verification_status = 'approved');
  end loop;

  if coalesce(p_mode,'quotes') = 'quotes' and n = 0 then
    foreach tgt in array v_cands loop
      insert into public.svc_order_targets(order_id, provider_id) values (o.id, tgt) on conflict do nothing;
    end loop;
  end if;

  insert into public.svc_quote_events(order_id, actor, actor_id, kind, price, body)
  values (o.id, 'resident', uid, 'offer', p_estimate, case when p_mode = 'direct' then 'طلب مباشر' else 'طلب عروض سعر' end);

  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$

-- ##############################################################
-- svc_create_order_draft(uuid,text,uuid,text,numeric,numeric,timestamp with time zone,uuid[],numeric,text,jsonb)
-- قبل:
--  1. لازم تسجل دخول
--  2. الخدمة مش موجودة
--  3. القسم ده لسه قريبًا ومش متاح للطلب دلوقتي
--  4. أقل مبلغ للطلب % ج.
--  5. نوع الطلب غير معروف
--  6. الطلب المباشر مزّود واحد بس
--  7. أقصى عدد مزّودين للعرض %
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. الخدمة مش موجودة. اختار خدمة تانية.
--  3. القسم ده لسه مش مفتوح للطلب. هنبلغك أول ما يفتح.
--  4. أقل مبلغ للطلب % جنيه. زوّد المبلغ.
--  5. نوع الطلب مش مفهوم. اختار طلب عروض أو طلب مباشر.
--  6. الطلب المباشر لمزوّد واحد بس. اختار مزوّد واحد.
--  7. أقصى عدد مزوّدين للطلب %. قلّل العدد.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_create_order_draft(p_service uuid, p_description text, p_village uuid DEFAULT NULL::uuid, p_address text DEFAULT NULL::text, p_lat numeric DEFAULT NULL::numeric, p_lng numeric DEFAULT NULL::numeric, p_scheduled timestamp with time zone DEFAULT NULL::timestamp with time zone, p_targets uuid[] DEFAULT '{}'::uuid[], p_estimate numeric DEFAULT NULL::numeric, p_mode text DEFAULT 'quotes'::text, p_photos jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); s public.svc_settings; cat uuid; o public.svc_orders; vid uuid;
        tgt uuid; n int; tgts uuid[] := '{}';
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  s := public.svc_setting();
  select sv.category_id into cat from public.svc_services sv where sv.id = p_service and sv.is_active;
  if cat is null then raise exception 'الخدمة مش موجودة. اختار خدمة تانية.' using errcode = 'P0001'; end if;
  if (select status from public.svc_categories where id = cat) <> 'active' then
    raise exception 'القسم ده لسه مش مفتوح للطلب. هنبلغك أول ما يفتح.' using errcode = 'P0001';
  end if;
  if p_estimate is not null and p_estimate < s.min_order_amount then
    raise exception 'أقل مبلغ للطلب % جنيه. زوّد المبلغ.', s.min_order_amount using errcode = 'P0001';
  end if;
  if coalesce(p_mode,'quotes') not in ('direct','quotes') then raise exception 'نوع الطلب مش مفهوم. اختار طلب عروض أو طلب مباشر.' using errcode = 'P0001'; end if;
  n := coalesce(array_length(p_targets, 1), 0);
  if p_mode = 'direct' and n > 1 then raise exception 'الطلب المباشر لمزوّد واحد بس. اختار مزوّد واحد.' using errcode = 'P0001'; end if;
  if p_mode = 'quotes' and n > s.max_quote_targets then
    raise exception 'أقصى عدد مزوّدين للطلب %. قلّل العدد.', s.max_quote_targets using errcode = 'P0001';
  end if;
  vid := coalesce(p_village, (select village_id from public.svc_profiles where user_id = uid));
  foreach tgt in array coalesce(p_targets, '{}') loop
    if exists (select 1 from public.svc_providers p where p.id = tgt and p.verification_status = 'approved') then
      tgts := tgts || tgt;
    end if;
  end loop;
  insert into public.svc_orders(code, resident_id, service_id, category_id, village_id, description, photos,
         address_text, lat, lng, scheduled_at, mode, status, estimate_max, draft_targets)
  values (public.svc_order_code(), uid, p_service, cat, vid, coalesce(p_description,''), coalesce(p_photos,'[]'::jsonb),
          p_address, p_lat, p_lng, p_scheduled, coalesce(p_mode,'quotes'), 'draft', p_estimate, tgts)
  returning * into o;
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$

-- ##############################################################
-- svc_discard_order_draft(uuid)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
--  3. ده مش مسودة (%)
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. ده مش مسودة (%). مينفعش يتعدل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_discard_order_draft(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  if o.status <> 'draft' then raise exception 'ده مش مسودة (%). مينفعش يتعدل.', o.status using errcode = 'P0001'; end if;
  delete from public.svc_order_media where order_id = o.id;
  delete from public.svc_order_targets where order_id = o.id;
  delete from public.svc_quote_events where order_id = o.id;
  delete from public.svc_orders where id = o.id;
  return jsonb_build_object('ok', true, 'discarded', o.id);
end $function$

-- ##############################################################
-- svc_dispute_attach_evidence(uuid,jsonb)
-- قبل:
--  1. النزاع مش موجود
--  2. مالكش صلاحية
--  3. النزاع مقفول — مينفعش تضيف أدلة
--  4. لازم مرفق واحد على الأقل
--  5. صيغة المرفق غير صحيحة
-- بعد:
--  1. النزاع مش موجود.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. النزاع مقفول. مينفعش تضيف أدلة.
--  4. ارفع مرفق واحد على الأقل.
--  5. صيغة الملف مش مدعومة. ارفع صورة أو PDF.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_dispute_attach_evidence(p_dispute uuid, p_files jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare d public.svc_disputes; o public.svc_orders; uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id();
        item jsonb; norm jsonb := '[]'::jsonb; n int := 0; before_row jsonb;
begin
  select * into d from public.svc_disputes where id = p_dispute for update;
  if d.id is null then raise exception 'النزاع مش موجود.' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = d.order_id;
  if not (public.svc_is_admin() or d.opened_by = uid or o.resident_id = uid
          or (pid is not null and o.provider_id = pid)) then
    raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001';
  end if;
  if d.status <> 'open' then
    raise exception 'النزاع مقفول. مينفعش تضيف أدلة.' using errcode = 'P0001';
  end if;
  if p_files is null or jsonb_typeof(p_files) <> 'array' or jsonb_array_length(p_files) = 0 then
    raise exception 'ارفع مرفق واحد على الأقل.' using errcode = 'P0001';
  end if;
  before_row := to_jsonb(d);
  for item in select * from jsonb_array_elements(p_files) loop
    if jsonb_typeof(item) = 'string' then
      norm := norm || jsonb_build_object('path', btrim(item #>> '{}'), 'by', uid, 'at', now());
    elsif jsonb_typeof(item) = 'object' then
      norm := norm || (item || jsonb_build_object('by', uid, 'at', now()));
    else
      raise exception 'صيغة الملف مش مدعومة. ارفع صورة أو PDF.' using errcode = 'P0001';
    end if;
    n := n + 1;
  end loop;
  update public.svc_disputes set evidence = coalesce(evidence, '[]'::jsonb) || norm where id = d.id;
  perform public.svc_audit_write('dispute_evidence', 'svc_disputes', d.id::text,
    before_row, jsonb_build_object('evidence', coalesce((select evidence from public.svc_disputes where id = d.id), '[]'::jsonb)),
    null);
  return jsonb_build_object('ok', true, 'added', n,
    'evidence_count', jsonb_array_length(coalesce((select evidence from public.svc_disputes where id = d.id), '[]'::jsonb)));
end $function$

-- ##############################################################
-- svc_dispute_detail(uuid)
-- قبل:
--  1. النزاع مش موجود
--  2. مالكش صلاحية
-- بعد:
--  1. النزاع مش موجود.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_dispute_detail(p_dispute uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare d public.svc_disputes; o public.svc_orders; j public.svc_jobs; pid uuid := public.svc_my_provider_id();
begin
  select * into d from public.svc_disputes where id = p_dispute;
  if d.id is null then raise exception 'النزاع مش موجود.' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = d.order_id;
  if not (public.svc_is_admin() or o.resident_id = auth.uid() or (pid is not null and o.provider_id = pid)) then
    raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001';
  end if;
  select * into j from public.svc_jobs where id = d.job_id;
  return jsonb_build_object(
    'dispute', to_jsonb(d),
    'order', jsonb_build_object('id', o.id, 'status', o.status),
    'job', case when j.id is null then null else jsonb_build_object('id', j.id, 'status', j.status) end,
    'timeline', coalesce((select jsonb_agg(t order by t.at) from (
        select 'opened'::text as kind, d.created_at as at, d.reason as note
        union all
        select 'decided'::text, d.decided_at, d.decision where d.decided_at is not null) t), '[]'::jsonb));
end $function$

-- ##############################################################
-- svc_issue_receipt(uuid)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية على الطلب ده
--  3. الإيصال بيتصدر بعد إتمام الطلب
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. الطلب ده مش بتاعك. افتح طلباتك.
--  3. الإيصال بيطلع بعد ما الطلب يخلص.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_issue_receipt(p_order uuid)
 RETURNS svc_receipts
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; r public.svc_receipts; rate numeric; amt numeric; base numeric; v_comm numeric; jid uuid; meth text;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  -- 208b: كان أي حساب مسجّل يقدر يصدر إيصال على أي طلب مكتمل
  if auth.uid() is not null
     and not (o.resident_id = auth.uid()
              or exists (select 1 from public.svc_providers p where p.id = o.provider_id and p.user_id = auth.uid())
              or public.svc_is_admin()) then
    raise exception 'الطلب ده مش بتاعك. افتح طلباتك.' using errcode = 'P0001';
  end if;
  if o.status <> 'completed' then raise exception 'الإيصال بيطلع بعد ما الطلب يخلص.' using errcode = 'P0001'; end if;
  select * into r from public.svc_receipts where order_id = o.id;
  if r.id is not null then return r; end if;
  select id into jid from public.svc_jobs where order_id = o.id;
  amt := coalesce(o.collected_amount, o.final_price, o.agreed_price, 0);   -- مبلغ الإيصال = اللي اتحصّل
  meth := public.svc_collection_method_ok(coalesce(o.collection_method, 'cash'));
  base := coalesce(nullif(o.agreed_price, 0), o.final_price, o.collected_amount, 0);
  -- 108: الإيصال بياخد النسبة والمبلغ من سجل العمولة نفسه (مصدر واحد).
  -- ولو مفيش صف عمولة، بيحسبها بقاعدة المزوّد (أول ٣ شغلانات مجانًا).
  select c.rate, c.amount into rate, v_comm from public.svc_commissions c where c.job_id = jid;
  if rate is null then
    rate := public.svc_commission_rate_for(o.provider_id, jid);
    v_comm := public.svc_commission_for_provider(o.provider_id, base, jid);
  end if;
  insert into public.svc_receipts(receipt_no, order_id, job_id, resident_id, provider_id, amount,
         commission_rate, commission_amount, payment_method, note, is_test)
  values (public.svc_receipt_no(), o.id, jid, o.resident_id, o.provider_id, amt, rate, v_comm,
          meth, 'المبلغ المحصّل المؤكد — العمولة على المبلغ المتفق عليه', o.is_test)
  returning * into r;
  return r;
end $function$

-- ##############################################################
-- svc_job_completion_get(uuid)
-- قبل:
--  1. مالكش صلاحية على الشغلانة دي
-- بعد:
--  1. الشغلانة دي مش بتاعتك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_job_completion_get(p_job uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c jsonb;
begin
  if not public.svc_job_visible(p_job) then
    raise exception 'الشغلانة دي مش بتاعتك.' using errcode = 'P0001';
  end if;
  select to_jsonb(x) into c from public.svc_job_completions x where x.job_id = p_job;
  return jsonb_build_object('ok', true, 'found', c is not null, 'completion', coalesce(c, '{}'::jsonb));
end $function$

-- ##############################################################
-- svc_job_completion_note(uuid,text)
-- قبل:
--  1. الشغلانة مش موجودة
--  2. الملاحظة فاضية
--  3. الشغلانة لسه المزوّد ما أعلنش خلاصها
--  4. مالكش صلاحية
-- بعد:
--  1. الشغلانة مش موجودة. ارجع لشغلاناتك.
--  2. اكتب الملاحظة الأول.
--  3. المزوّد لسه ما أعلنش إنه خلّص. استنى إعلانه.
--  4. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_job_completion_note(p_job uuid, p_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j public.svc_jobs; pid uuid; n text := nullif(btrim(coalesce(p_note,'')), '');
begin
  select * into j from public.svc_jobs where id = p_job;
  if j.id is null then raise exception 'الشغلانة مش موجودة. ارجع لشغلاناتك.' using errcode = 'P0001'; end if;
  pid := public.svc_my_provider_id();
  if n is null then raise exception 'اكتب الملاحظة الأول.' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.svc_job_completions c where c.job_id = j.id) then
    raise exception 'المزوّد لسه ما أعلنش إنه خلّص. استنى إعلانه.' using errcode = 'P0001';
  end if;
  if pid is not null and pid = j.provider_id then
    update public.svc_job_completions set provider_note = n, updated_at = now() where job_id = j.id;
  elsif j.resident_id = auth.uid() then
    update public.svc_job_completions set resident_note = n, updated_at = now() where job_id = j.id;
  else
    raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001';
  end if;
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_job_completion_proofs(uuid,text[])
-- قبل:
--  1. الشغلانة مش موجودة
--  2. المزوّد المسنَد بس يرفع إثبات الإتمام
--  3. أعلن خلاص الشغلانة الأول وبعدين ارفع الإثبات
--  4. مفيش ملفات
--  5. أقصى عدد ملفات إثبات 6
--  6. مسار الإثبات لازم يبدأ بـ<user-id>/jobs/<job-id>/ — مثال: %/jobs/%/1.webp
-- بعد:
--  1. الشغلانة مش موجودة. ارجع لشغلاناتك.
--  2. المزوّد المسنَد بس هو اللي يرفع الإثبات.
--  3. أعلن الخلاص الأول، وبعدها ارفع الإثبات.
--  4. مفيش ملفات مرفوعة لسه. ارفع ملف.
--  5. أقصى عدد ملفات إثبات 6. شيل واحد الأول.
--  6. مسار الإثبات مش مطابق للنمط %/jobs/%/1.webp. ارفع الملف من التطبيق تاني.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_job_completion_proofs(p_job uuid, p_paths text[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j public.svc_jobs; pid uuid; arr text[] := coalesce(p_paths, '{}'); p text; chk jsonb; out jsonb := '[]'::jsonb;
begin
  select * into j from public.svc_jobs where id = p_job;
  if j.id is null then raise exception 'الشغلانة مش موجودة. ارجع لشغلاناتك.' using errcode = 'P0001'; end if;
  pid := public.svc_my_provider_id();
  if pid is null or pid <> j.provider_id then raise exception 'المزوّد المسنَد بس هو اللي يرفع الإثبات.' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.svc_job_completions c where c.job_id = j.id) then
    raise exception 'أعلن الخلاص الأول، وبعدها ارفع الإثبات.' using errcode = 'P0001';
  end if;
  if array_length(arr, 1) is null then raise exception 'مفيش ملفات مرفوعة لسه. ارفع ملف.' using errcode = 'P0001'; end if;
  if array_length(arr, 1) > 6 then raise exception 'أقصى عدد ملفات إثبات 6. شيل واحد الأول.' using errcode = 'P0001'; end if;

  foreach p in array arr loop
    if btrim(p) not like (auth.uid()::text || '/jobs/' || j.id::text || '/%') then
      raise exception 'مسار الإثبات مش مطابق للنمط %/jobs/%/1.webp. ارفع الملف من التطبيق تاني.', auth.uid(), j.id
        using errcode = 'P0001';
    end if;
    chk := public.svc_storage_file_check('svc-proofs', p, 10485760,
              array['image/jpeg','image/png','image/webp','application/pdf']);
    out := out || to_jsonb(chk->>'path');
  end loop;

  update public.svc_job_completions set proof_paths = out, updated_at = now() where job_id = j.id;
  return jsonb_build_object('ok', true, 'count', array_length(arr, 1), 'paths', out);
end $function$

-- ##############################################################
-- svc_job_detail(uuid)
-- قبل:
--  1. الشغلانة مش متاحة
-- بعد:
--  1. الشغلانة مش متاحة دلوقتي.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_job_detail(p_job uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs;
begin
  select * into j from svc_jobs where id = p_job;
  if j.id is null or not svc_job_visible(p_job) then raise exception 'الشغلانة مش متاحة دلوقتي.' using errcode = 'P0001'; end if;
  return jsonb_build_object(
    'job', to_jsonb(j),
    'agreement', (select to_jsonb(a) from svc_job_agreements a where a.id = j.agreement_id),
    'order', (select jsonb_build_object('id', o.id, 'code', o.code, 'description', o.description, 'address_text', o.address_text,
         'photos', o.photos, 'answers', o.answers, 'scheduled_at', o.scheduled_at) from svc_orders o where o.id = j.order_id),
    'events', coalesce((select jsonb_agg(to_jsonb(e) order by e.created_at) from svc_job_events e where e.job_id = j.id), '[]'::jsonb),
    'commission', (select to_jsonb(c) from svc_commissions c where c.job_id = j.id),
    'collections', coalesce((select jsonb_agg(to_jsonb(c) order by c.submitted_at) from svc_collections c where c.job_id = j.id), '[]'::jsonb),
    'review', (select to_jsonb(r) from svc_reviews r where r.job_id = j.id));
end $function$

-- ##############################################################
-- svc_job_open(uuid)
-- قبل:
--  1. الطلب مش موجود
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_job_open(p_order uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o svc_orders; q svc_quotes; a svc_job_agreements; j svc_jobs; price numeric;
begin
  select * into o from svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.provider_id is null then return null; end if;
  price := coalesce(o.agreed_price, o.final_price, o.estimate_max, 0);
  select * into q from svc_quotes
   where order_id = o.id and provider_id = o.provider_id and status = 'accepted'
   order by updated_at desc limit 1;
  insert into svc_job_agreements(order_id, quote_id, resident_id, provider_id, price,
      resident_accepted_at, provider_accepted_at, fingerprint)
  values (o.id, q.id, o.resident_id, o.provider_id, greatest(price, 1), now(), now(),
      md5(o.id::text || ':' || o.provider_id::text || ':' || greatest(price,1)::text))
  on conflict (order_id) do nothing;
  select * into a from svc_job_agreements where order_id = o.id;
  insert into svc_jobs(code, order_id, agreement_id, resident_id, provider_id, service_id,
      village_id, agreed_price, scheduled_at, is_test)
  values ('J-' || o.code, o.id, a.id, o.resident_id, o.provider_id, o.service_id,
      o.village_id, greatest(price, 0), o.scheduled_at, o.is_test)
  on conflict (order_id) do nothing;
  select * into j from svc_jobs where order_id = o.id;
  if not exists (select 1 from svc_job_events e where e.job_id = j.id) then
    insert into svc_job_events(job_id, status, actor, note)
    values (j.id, j.status, 'system', 'اتفاق شغلانة موثق');
  end if;
  return j.id;
end $function$

-- ##############################################################
-- svc_job_set_final(uuid,numeric)
-- قبل:
--  1. الشغلانة مش موجودة
--  2. المزوّد بس اللي يسجل القيمة النهائية
--  3. قيمة غير صحيحة
--  4. الشغلانة مقفولة
-- بعد:
--  1. الشغلانة مش موجودة. ارجع لشغلاناتك.
--  2. المزوّد بس هو اللي يسجّل القيمة النهائية.
--  3. القيمة غلط. اكتب رقم صحيح.
--  4. الشغلانة مقفولة. مينفعش يتعدل فيها.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_job_set_final(p_job uuid, p_final numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs; pid uuid;
begin
  select * into j from svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة. ارجع لشغلاناتك.' using errcode = 'P0001'; end if;
  pid := svc_my_provider_id();
  if not (pid is not null and pid = j.provider_id) and not svc_is_admin() then raise exception 'المزوّد بس هو اللي يسجّل القيمة النهائية.' using errcode = 'P0001'; end if;
  if p_final is null or p_final < 0 then raise exception 'القيمة غلط. اكتب رقم صحيح.' using errcode = 'P0001'; end if;
  if j.status in ('completed','cancelled') then raise exception 'الشغلانة مقفولة. مينفعش يتعدل فيها.' using errcode = 'P0001'; end if;
  update svc_jobs set final_price = p_final, updated_at = now() where id = j.id;
  update svc_orders set final_price = p_final, updated_at = now() where id = j.order_id;
  insert into svc_job_events(job_id, status, actor, actor_id, note)
  values (j.id, j.status, 'provider', auth.uid(), 'القيمة النهائية: ' || p_final);
  perform svc_notify(j.resident_id, 'order', 'القيمة النهائية للشغلانة', 'المزوّد سجل ' || p_final || ' جنيه.', j.order_id);
  return jsonb_build_object('ok', true, 'final_price', p_final);
end $function$

-- ##############################################################
-- svc_job_set_status(uuid,text,text)
-- قبل:
--  1. الشغلانة مش موجودة
--  2. مالكش صلاحية
--  3. الشغلانة متجمدة بسبب نزاع مفتوح — لازم قرار الإدارة الأول
--  4. حالة غير مسموحة
--  5. المزوّد بس اللي يبدأ
--  6. المزوّد بس اللي يعلن الخلاص
--  7. العميل بس اللي يأكد الإتمام
--  8. الشغلانة مقفولة (%)
-- بعد:
--  1. الشغلانة مش موجودة. ارجع لشغلاناتك.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. الشغلانة متجمدة بسبب نزاع مفتوح. لازم قرار الإدارة الأول.
--  4. مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.
--  5. المزوّد بس هو اللي يبدأ الشغلانة.
--  6. المزوّد بس هو اللي يعلن الخلاص.
--  7. العميل بس هو اللي يأكد الإتمام.
--  8. الشغلانة مقفولة (%).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_job_set_status(p_job uuid, p_status text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs; pid uuid; is_prov boolean; is_res boolean; new_order_status text;
begin
  select * into j from svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة. ارجع لشغلاناتك.' using errcode = 'P0001'; end if;
  pid := svc_my_provider_id();
  is_prov := (pid is not null and pid = j.provider_id);
  is_res := (j.resident_id = auth.uid());
  if not (is_prov or is_res or svc_is_admin()) then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  if public.svc_dispute_open_for(j.id, j.order_id) then
    raise exception 'الشغلانة متجمدة بسبب نزاع مفتوح. لازم قرار الإدارة الأول.' using errcode = 'P0001';
  end if;
  if p_status not in ('in_progress','provider_done','completed','cancelled') then
    raise exception 'مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.' using errcode = 'P0001';
  end if;
  if p_status = 'in_progress' and not (is_prov or svc_is_admin()) then raise exception 'المزوّد بس هو اللي يبدأ الشغلانة.' using errcode = 'P0001'; end if;
  if p_status = 'provider_done' and not (is_prov or svc_is_admin()) then raise exception 'المزوّد بس هو اللي يعلن الخلاص.' using errcode = 'P0001'; end if;
  if p_status = 'completed' and not (is_res or svc_is_admin()) then raise exception 'العميل بس هو اللي يأكد الإتمام.' using errcode = 'P0001'; end if;
  if j.status in ('completed','cancelled') then raise exception 'الشغلانة مقفولة (%).', j.status using errcode = 'P0001'; end if;

  update svc_jobs set status = p_status,
    started_at = case when p_status = 'in_progress' then coalesce(started_at, now()) else started_at end,
    provider_done_at = case when p_status = 'provider_done' then now() else provider_done_at end,
    completed_at = case when p_status = 'completed' then now() else completed_at end,
    cancelled_at = case when p_status = 'cancelled' then now() else cancelled_at end,
    cancel_reason = case when p_status = 'cancelled' then p_note else cancel_reason end,
    cancelled_by = case when p_status = 'cancelled' then (case when is_prov then 'provider' when is_res then 'resident' else 'admin' end) else cancelled_by end
   where id = j.id;
  insert into svc_job_events(job_id, status, actor, actor_id, note)
  values (j.id, p_status, case when is_prov then 'provider' when is_res then 'resident' else 'admin' end, auth.uid(), p_note);
  if p_status = 'completed' then perform svc_job_settle(j.id); end if;

  new_order_status := case p_status when 'in_progress' then 'started' when 'provider_done' then 'provider_done'
                      when 'completed' then 'completed' when 'cancelled' then 'cancelled' end;
  update svc_orders set status = new_order_status, updated_at = now(),
    cancel_reason = case when p_status = 'cancelled' then coalesce(p_note, cancel_reason) else cancel_reason end,
    cancelled_by = case when p_status = 'cancelled' then (case when is_prov then 'provider' when is_res then 'resident' else 'admin' end) else cancelled_by end
   where id = j.order_id and status is distinct from new_order_status;
  return jsonb_build_object('ok', true, 'status', p_status);
end $function$

-- ##############################################################
-- svc_my_orders(text,integer)
-- قبل:
--  1. لازم تسجل دخول
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_my_orders(p_role text DEFAULT 'resident'::text, p_limit integer DEFAULT 30)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); pid uuid; res jsonb;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  pid := public.svc_my_provider_id();
  select coalesce(jsonb_agg(x order by x.created_at desc), '[]'::jsonb) into res from (
    select o.id, o.code, o.status, o.mode, o.description, o.address_text, o.scheduled_at,
           o.agreed_price, o.final_price, o.estimate_max, o.created_at, o.is_test,
           c.name_ar as category_name, s.name_ar as service_name,
           pr.display_name as provider_name, pr.id as provider_id, rr.full_name as resident_name,
           (select count(*) from public.svc_quotes q where q.order_id = o.id and q.status in ('sent','countered')) as quotes_count,
           (select r.stars from public.svc_reviews r where r.order_id = o.id) as my_review_stars,
           mq.id as my_quote_id, mq.status as my_quote_status
    from public.svc_orders o
    join public.svc_categories c on c.id = o.category_id
    join public.svc_services s on s.id = o.service_id
    left join public.svc_providers pr on pr.id = o.provider_id
    left join public.svc_profiles rr on rr.user_id = o.resident_id
    left join lateral (
      select q.id, q.status from public.svc_quotes q
      where p_role = 'provider' and q.order_id = o.id and q.provider_id = pid
      order by (q.status in ('sent','countered')) desc, q.created_at desc
      limit 1
    ) mq on true
    where (p_role = 'provider' and (o.provider_id = pid
            or exists (select 1 from public.svc_order_targets t where t.order_id = o.id and t.provider_id = pid)))
       or (p_role <> 'provider' and o.resident_id = uid)
    order by o.created_at desc limit greatest(1, least(100, p_limit))) x;
  return res;
end $function$

-- ##############################################################
-- svc_open_dispute(uuid,text)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
--  3. سبب الشكوى مطلوب
--  4. فيه نزاع مفتوح على الطلب ده بالفعل
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. اكتب سبب الشكوى.
--  4. فيه نزاع مفتوح على الطلب ده. استنى قرار الإدارة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_open_dispute(p_order uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); o public.svc_orders;
        d public.svc_disputes; jid uuid; other uuid;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if not (o.resident_id = uid or (pid is not null and o.provider_id = pid)) then
    raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001';
  end if;
  if p_reason is null or btrim(p_reason) = '' then
    raise exception 'اكتب سبب الشكوى.' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.svc_disputes where order_id = o.id and status = 'open') then
    raise exception 'فيه نزاع مفتوح على الطلب ده. استنى قرار الإدارة.' using errcode = 'P0001';
  end if;
  select id into jid from public.svc_jobs where order_id = o.id limit 1;
  insert into public.svc_disputes(order_id, job_id, opened_by, reason)
  values (o.id, jid, uid, p_reason) returning * into d;
  update public.svc_orders set status = 'disputed', updated_at = now() where id = o.id;
  perform public.svc_audit_write('dispute_open', 'svc_disputes', d.id::text, null, to_jsonb(d), p_reason);
  other := case when uid = o.resident_id then (select user_id from public.svc_providers where id = o.provider_id) else o.resident_id end;
  if other is not null then
    perform public.svc_notify(other, 'order', 'نزاع مفتوح',
      'اتفتح نزاع على الطلب — الخطوات متجمدة لحد قرار الإدارة.', o.id);
  end if;
  return to_jsonb(d);
end $function$

-- ##############################################################
-- svc_open_job_dispute(uuid,text)
-- قبل:
--  1. الشغلانة مش موجودة
-- بعد:
--  1. الشغلانة مش موجودة. ارجع لشغلاناتك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_open_job_dispute(p_job uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j public.svc_jobs;
begin
  select * into j from public.svc_jobs where id = p_job;
  if j.id is null then raise exception 'الشغلانة مش موجودة. ارجع لشغلاناتك.' using errcode = 'P0001'; end if;
  return public.svc_open_dispute(j.order_id, p_reason);
end $function$

-- ##############################################################
-- svc_order_detail(uuid)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية على الطلب ده
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. الطلب ده مش بتاعك. افتح طلباتك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_detail(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; pid uuid; pr public.svc_providers;
        rr public.svc_profiles; reveal boolean; res jsonb;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  pid := public.svc_my_provider_id();
  if not (o.resident_id = uid or (pid is not null and (o.provider_id = pid
          or exists (select 1 from public.svc_order_targets t where t.order_id = o.id and t.provider_id = pid)))
          or public.svc_is_admin()) then
    raise exception 'الطلب ده مش بتاعك. افتح طلباتك.' using errcode = 'P0001';
  end if;
  select * into pr from public.svc_providers where id = o.provider_id;
  select * into rr from public.svc_profiles where user_id = o.resident_id;
  reveal := public.svc_contact_revealed(o.status);
  select jsonb_build_object(
    'order', to_jsonb(o),
    'category', (select name_ar from public.svc_categories where id = o.category_id),
    'service', (select name_ar from public.svc_services where id = o.service_id),
    'village', (select name_ar from public.svc_villages where id = o.village_id),
    'resident', jsonb_build_object('name', rr.full_name, 'phone', case when reveal then rr.phone else null end),
    'provider', case when pr.id is null then null else jsonb_build_object(
        'id', pr.id, 'name', pr.display_name, 'headline', pr.headline, 'rating_avg', pr.rating_avg,
        'rating_count', pr.rating_count, 'discipline_points', pr.discipline_points,
        'phone', case when reveal then pr.phone else null end) end,
    'quotes', coalesce((select jsonb_agg(jsonb_build_object('id',q.id,'provider_id',q.provider_id,
        'provider_name',(select display_name from public.svc_providers where id = q.provider_id),
        'rating_avg',(select rating_avg from public.svc_providers where id = q.provider_id),
        'discipline_points',(select discipline_points from public.svc_providers where id = q.provider_id),
        'price',q.price,'note',q.note,'eta_minutes',q.eta_minutes,'status',q.status,'created_at',q.created_at)
        order by q.price) from public.svc_quotes q where q.order_id = o.id), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object('id',e.id,'actor',e.actor,'kind',e.kind,
        'price',e.price,'body',e.body,'created_at',e.created_at) order by e.created_at)
        from public.svc_quote_events e where e.order_id = o.id), '[]'::jsonb),
    'messages', coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'sender_id',m.sender_id,
        'role',m.sender_role,'body',m.body,'kind',m.kind,'created_at',m.created_at) order by m.created_at)
        from public.svc_messages m where m.order_id = o.id), '[]'::jsonb),
    'review', (select jsonb_build_object('id',r.id,'stars',r.stars,'tags',r.tags,'comment',r.comment,
        'reply',r.provider_reply,'created_at',r.created_at) from public.svc_reviews r where r.order_id = o.id),
    'dispute', (select jsonb_build_object('id',d.id,'status',d.status,'reason',d.reason,'decision',d.decision)
        from public.svc_disputes d where d.order_id = o.id order by d.created_at desc limit 1),
    'receipt', (select jsonb_build_object('receipt_no',r.receipt_no,'amount',r.amount,
        'commission_rate',r.commission_rate,'commission_amount',r.commission_amount,
        'payment_method',r.payment_method,'issued_at',r.issued_at)
        from public.svc_receipts r where r.order_id = o.id),
    'fair_price', public.svc_fair_price(o.service_id, (select area_id from public.svc_villages where id = o.village_id)),
    'counters_used', (select count(*) from public.svc_quote_events e where e.order_id = o.id and e.kind = 'counter' and e.actor = 'resident')
  ) into res;
  return res;
end $function$

-- ##############################################################
-- svc_order_disputes(uuid)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_disputes(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; pid uuid := public.svc_my_provider_id();
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if not (public.svc_is_admin() or o.resident_id = auth.uid() or (pid is not null and o.provider_id = pid)) then
    raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001';
  end if;
  return coalesce((select jsonb_agg(to_jsonb(d) order by d.created_at) from public.svc_disputes d
                    where d.order_id = o.id), '[]'::jsonb);
end $function$

-- ##############################################################
-- svc_order_events_list(uuid)
-- قبل:
--  1. مالكش صلاحية على الطلب ده
-- بعد:
--  1. الطلب ده مش بتاعك. افتح طلباتك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_events_list(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare ev jsonb; n int;
begin
  if not public.svc_order_visible(p_order) then
    raise exception 'الطلب ده مش بتاعك. افتح طلباتك.' using errcode = 'P0001';
  end if;
  select count(*) into n from public.svc_order_events where order_id = p_order;
  select coalesce(jsonb_agg(to_jsonb(e) order by e.created_at), '[]'::jsonb) into ev
    from public.svc_order_events e where e.order_id = p_order;
  return jsonb_build_object('ok', true, 'count', n, 'events', ev);
end $function$

-- ##############################################################
-- svc_order_financials_get(uuid)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_financials_get(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; pid uuid := public.svc_my_provider_id();
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode='P0001'; end if;
  if not (o.resident_id = auth.uid() or (pid is not null and o.provider_id = pid) or public.svc_is_admin()) then
    raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode='P0001';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object('version',version,'service_value',service_value,'discount',discount,
           'commission_base',commission_base,'commission_rate',commission_rate,'commission_amount',commission_amount,
           'provider_net',provider_net,'payment_fee',payment_fee,'reason',reason,'created_at',created_at) order by version)
           from public.svc_order_financials where order_id = o.id), '[]'::jsonb);
end $function$

-- ##############################################################
-- svc_order_media_add(uuid,text,text,bigint,text)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
--  3. نوع ميديا غير معروف
--  4. رفع الفيديو مش متاح حاليًا — صور ومستندات PDF بس
--  5. حجم الملف المسجّل (%) مش مطابق للمرفوع (%)
--  6. أقصى عدد ملفات % لكل طلب
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. نوع الملف مش معروف. ارفع صورة أو PDF.
--  4. الفيديو مش مدعوم دلوقتي. ارفع صور أو PDF.
--  5. حجم الملف مش مطابق (% ≠ %). ارفعه تاني.
--  6. أقصى عدد ملفات لكل طلب %.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_media_add(p_order uuid, p_path text, p_mime text DEFAULT NULL::text, p_bytes bigint DEFAULT NULL::bigint, p_kind text DEFAULT 'photo'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o svc_orders; n int; rid uuid; maxn int := 6; chk jsonb; mt text[]; lim bigint; sz bigint;
begin
  select * into o from svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.resident_id <> auth.uid() then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  if p_kind not in ('photo','video','doc') then raise exception 'نوع الملف مش معروف. ارفع صورة أو PDF.' using errcode = 'P0001'; end if;
  if p_kind = 'video' then
    raise exception 'الفيديو مش مدعوم دلوقتي. ارفع صور أو PDF.' using errcode = 'P0001';
  end if;

  if p_kind = 'doc' then
    mt := array['application/pdf']; lim := 10485760;
  else
    mt := array['image/jpeg','image/png','image/webp']; lim := 8388608;
  end if;

  chk := public.svc_storage_file_check('svc-order-photos', p_path, lim, mt);
  sz := (chk->>'size')::bigint;
  if p_bytes is not null and p_bytes <> sz then
    raise exception 'حجم الملف مش مطابق (% ≠ %). ارفعه تاني.', p_bytes, sz using errcode = 'P0001';
  end if;

  select count(*) into n from svc_order_media where order_id = o.id and kind = p_kind;
  if n >= maxn then raise exception 'أقصى عدد ملفات لكل طلب %.', maxn using errcode = 'P0001'; end if;

  insert into svc_order_media(order_id, uploader_id, file_path, mime_type, byte_size, kind)
  values (o.id, auth.uid(), chk->>'path', coalesce(nullif(btrim(coalesce(p_mime,'')),''), chk->>'mimetype'), sz, p_kind)
  returning id into rid;

  update svc_orders set photos = coalesce(photos,'[]'::jsonb) || to_jsonb(chk->>'path'), updated_at = now() where id = o.id;
  return jsonb_build_object('ok', true, 'id', rid, 'count', n + 1);
end $function$

-- ##############################################################
-- svc_order_media_list(uuid)
-- قبل:
--  1. مالكش صلاحية
-- بعد:
--  1. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_media_list(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if not svc_order_visible(p_order) then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  return coalesce((select jsonb_agg(to_jsonb(m) order by m.created_at) from svc_order_media m where m.order_id = p_order), '[]'::jsonb);
end $function$

-- ##############################################################
-- svc_order_media_remove(uuid)
-- قبل:
--  1. الملف مش موجود
--  2. مالكش صلاحية
-- بعد:
--  1. الملف مش موجود. ارفعه تاني.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_media_remove(p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare m svc_order_media;
begin
  select * into m from svc_order_media where id = p_id;
  if m.id is null then raise exception 'الملف مش موجود. ارفعه تاني.' using errcode = 'P0001'; end if;
  if m.uploader_id <> auth.uid() and not svc_is_admin() then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  delete from svc_order_media where id = p_id;
  update svc_orders set photos = coalesce((select jsonb_agg(x) from jsonb_array_elements(photos) x where x <> to_jsonb(m.file_path)), '[]'::jsonb)
   where id = m.order_id;
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_order_messages_paged(uuid,text,integer)
-- قبل:
--  1. لازم تسجل دخول
--  2. مالكش صلاحية على الطلب ده
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. الطلب ده مش بتاعك. افتح طلباتك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_messages_paged(p_order uuid, p_cursor text DEFAULT NULL::text, p_limit integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); lim int := least(greatest(coalesce(p_limit,50),1),200);
        c_ts timestamptz; c_id uuid; rows jsonb; nxt text; ok boolean;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  select exists (select 1 from public.svc_orders o where o.id = p_order and o.resident_id = uid)
      or exists (select 1 from public.svc_jobs j join public.svc_providers p on p.id = j.provider_id
                  where j.order_id = p_order and p.user_id = uid)
    into ok;
  if not ok then raise exception 'الطلب ده مش بتاعك. افتح طلباتك.' using errcode = 'P0001'; end if;
  select ts, id into c_ts, c_id from public.svc_cursor_parse(p_cursor);
  with page as (
    select m.id, m.sender_id, m.sender_role, m.body, m.kind, m.media_path, m.created_at,
           m.is_read, m.quote_id
      from public.svc_messages m
     where m.order_id = p_order
       and (c_ts is null or (m.created_at, m.id) < (c_ts, c_id))
     order by m.created_at desc, m.id desc
     limit lim
  )
  select coalesce(jsonb_agg(to_jsonb(page) order by page.created_at desc), '[]'::jsonb),
         (select public.svc_cursor_make(p.created_at, p.id) from page p order by p.created_at asc, p.id asc limit 1)
    into rows, nxt from page;
  return jsonb_build_object('items', rows, 'next_cursor', case when jsonb_array_length(rows) = lim then nxt else null end);
end $function$

-- ##############################################################
-- svc_order_money_guard()
-- قبل:
--  1. حالة الفلوس مابتتمسحش
--  2. حالة الفلوس بتتغيّر من svc_money_transition بس
-- بعد:
--  1. حالة الفلوس مابتتمسحش. اعمل قيد جديد بدلها.
--  2. تغيير حالة الفلوس بيتعمل من مسار التحصيل بس.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_money_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if tg_op = 'DELETE' then raise exception 'حالة الفلوس مابتتمسحش. اعمل قيد جديد بدلها.' using errcode='P0001'; end if;
  if tg_op = 'UPDATE' and new.money_state is distinct from old.money_state
     and coalesce(current_setting('app.money_ok', true), '') <> 'on' then
    raise exception 'تغيير حالة الفلوس بيتعمل من مسار التحصيل بس.' using errcode='P0001';
  end if;
  return new;
end $function$

-- ##############################################################
-- svc_order_set_answers(uuid,jsonb)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
--  3. مينفعش تعدل أسئلة الطلب بعد الاتفاق
--  4. السؤال "%" مطلوب
--  5. السؤال "%" لازم يكون رقم
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. أسئلة الطلب مابتتعدلش بعد الاتفاق.
--  4. جاوب السؤال «%».
--  5. السؤال «%» لازم يبقى رقم.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_set_answers(p_order uuid, p_answers jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o svc_orders; f record; v text;
begin
  select * into o from svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.resident_id <> auth.uid() then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  if o.status not in ('draft','sent','quoted') then raise exception 'أسئلة الطلب مابتتعدلش بعد الاتفاق.' using errcode = 'P0001'; end if;
  for f in select * from svc_category_fields
            where is_active and applies_to = 'order' and (service_id = o.service_id or category_id = o.category_id)
  loop
    v := p_answers ->> f.code;
    if f.is_required and (v is null or v = '') then
      raise exception 'جاوب السؤال «%».', f.label_ar using errcode = 'P0001';
    end if;
    if v is not null and f.field_type = 'number' and (v !~ '^-?[0-9]+(\.[0-9]+)?$') then
      raise exception 'السؤال «%» لازم يبقى رقم.', f.label_ar using errcode = 'P0001';
    end if;
  end loop;
  update svc_orders set answers = coalesce(p_answers,'{}'::jsonb), updated_at = now() where id = o.id;
  return jsonb_build_object('ok', true, 'answers', coalesce(p_answers,'{}'::jsonb));
end $function$

-- ##############################################################
-- svc_order_snapshot_get(uuid)
-- قبل:
--  1. مالكش صلاحية على الطلب ده
-- بعد:
--  1. الطلب ده مش بتاعك. افتح طلباتك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_snapshot_get(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s jsonb;
begin
  if not public.svc_order_visible(p_order) then
    raise exception 'الطلب ده مش بتاعك. افتح طلباتك.' using errcode = 'P0001';
  end if;
  select to_jsonb(x) into s from public.svc_order_snapshots x where x.order_id = p_order;
  return jsonb_build_object('ok', true, 'found', s is not null, 'snapshot', coalesce(s, '{}'::jsonb));
end $function$

-- ##############################################################
-- svc_order_status_guard()
-- قبل:
--  1. انتقال غير مسموح للدور %: % ← %
-- بعد:
--  1. مش ينفع تغيّر الدور % من % لـ%. كلّم الدعم.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_order_status_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare role text; enforce boolean;
begin
  if new.status is not distinct from old.status then return new; end if;
  role := public.svc_actor_role_for(new.id);
  if public.svc_order_status_ok(old.status, new.status, role) then return new; end if;
  enforce := coalesce((select s.lifecycle_enforce from public.svc_settings s where s.id = 1), false);
  insert into public.svc_order_events(order_id, event_type, actor_id, actor_role, from_status, to_status, payload)
  values (new.id, 'status_violation', auth.uid(), role, old.status, new.status, jsonb_build_object('enforced', enforce));
  if enforce then
    raise exception 'مش ينفع تغيّر الدور % من % لـ%. كلّم الدعم.', role, old.status, new.status using errcode='P0001';
  end if;
  return new;
end $function$

-- ##############################################################
-- svc_orders_area_open_trg()
-- قبل:
--  1. المنطقة دي لسه مش مفتوحة، هتفتح قريب. سجّل اهتمامك وهنبلغك أول ما مزوّدين يشتغلوا فيها.
-- بعد:
--  1. المنطقة دي لسه مش مفتوحة. سجّل اهتمامك وهنبلغك أول ما مزوّد يشتغل فيها.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_orders_area_open_trg()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_area uuid;
  v_open boolean;
  v_found boolean := false;
begin
  if auth.uid() is null or public.svc_is_admin() then
    return new;
  end if;

  v_area := new.area_id;
  if v_area is null and new.village_id is not null then
    select x.area_id into v_area from public.svc_villages x where x.id = new.village_id;
  end if;
  if v_area is null then
    return new;
  end if;

  select a.is_open into v_open from public.svc_areas a where a.id = v_area;
  if found then
    v_found := true;
  else
    -- لو اللي جاي في area_id كان قرية/عزبة، بنجيب مركزها
    select a.is_open into v_open
      from public.svc_villages x join public.svc_areas a on a.id = x.area_id
     where x.id = v_area;
    if found then v_found := true; end if;
  end if;

  if v_found and v_open is false then
    raise exception 'المنطقة دي لسه مش مفتوحة. سجّل اهتمامك وهنبلغك أول ما مزوّد يشتغل فيها.'
      using errcode = 'P0001';
  end if;

  return new;
end $function$

-- ##############################################################
-- svc_payment_paid(uuid)
-- قبل:
--  1. عملية الدفع مش موجودة
--  2. العملية مش مدفوعة
--  3. الطلب مش موجود
-- بعد:
--  1. عملية الدفع مش موجودة.
--  2. العملية لسه ما اتدفعتش.
--  3. الطلب مش موجود. ارجع لقايمة الطلبات.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_payment_paid(p_payment uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pay public.svc_payments; o public.svc_orders;
begin
  -- 208b: كانت مكشوفة لـPUBLIC — أي حد يقدر يسجّل حركة دفع
  perform public.svc_require_internal_or_admin();
  select * into pay from public.svc_payments where id = p_payment;
  if pay.id is null then raise exception 'عملية الدفع مش موجودة.' using errcode = 'P0001'; end if;
  if pay.status <> 'paid' then raise exception 'العملية لسه ما اتدفعتش.' using errcode = 'P0001'; end if;

  select * into o from public.svc_orders where id = pay.order_id;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;

  insert into public.svc_transactions(kind, order_id, provider_id, user_id, amount, direction, method, idempotency_key)
  values ('payment', pay.order_id, o.provider_id, o.resident_id, pay.amount, 'in', 'paymob',
          'pay:' || pay.id::text)
  on conflict (idempotency_key) do nothing;

  return jsonb_build_object('ok', true, 'payment', pay.id, 'order', o.id, 'amount', pay.amount);
end $function$

-- ##############################################################
-- svc_payments_apply_event(text,text,text,jsonb,boolean)
-- قبل:
--  1. مالكش صلاحية
-- بعد:
--  1. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_payments_apply_event(p_gateway text, p_event_id text, p_type text, p_payload jsonb, p_signature_ok boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare ev public.svc_webhook_events; t public.svc_payment_transactions; key text; ins int;
begin
  if not (coalesce(auth.role(),'') = 'service_role' or public.svc_has_permission('finance.collect_review')) then
    raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode='P0001';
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
end $function$

-- ##############################################################
-- svc_payments_confirm(uuid,boolean,text)
-- قبل:
--  1. عملية الدفع مش موجودة
-- بعد:
--  1. عملية الدفع مش موجودة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_payments_confirm(p_payment uuid, p_success boolean, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare t public.svc_payment_transactions;
begin
  perform public.svc_require_permission('finance.collect_review');
  select * into t from public.svc_payment_transactions where id = p_payment for update;
  if t.id is null then raise exception 'عملية الدفع مش موجودة.' using errcode='P0001'; end if;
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
end $function$

-- ##############################################################
-- svc_payments_create_electronic(uuid,text)
-- قبل:
--  1. الدفع الإلكتروني مش مفعّل
--  2. مزود الدفع مش مربوط لسه
--  3. مفتاح التكرار مطلوب
--  4. الطلب مش موجود
--  5. العميل صاحب الطلب بس
--  6. مفيش سعر متفق عليه
-- بعد:
--  1. الدفع الإلكتروني مش متاح دلوقتي. ادفع كاش أو كلّم الدعم.
--  2. بوابة الدفع مش متصلة لسه. ادفع كاش أو كلّم الدعم.
--  3. مفتاح التكرار ناقص. حدّث الصفحة وجرّب تاني.
--  4. الطلب مش موجود. ارجع لقايمة الطلبات.
--  5. صاحب الطلب بس هو اللي يعمل كده.
--  6. مفيش سعر متفق عليه لسه. اتفقوا الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_payments_create_electronic(p_order uuid, p_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; mode text; ex public.svc_payment_transactions; f public.svc_order_financials; v_expected numeric; v_id uuid;
begin
  select coalesce(s.payments_mode,'manual') into mode from public.svc_settings s where s.id = 1;
  if mode = 'manual' then raise exception 'الدفع الإلكتروني مش متاح دلوقتي. ادفع كاش أو كلّم الدعم.' using errcode='P0001'; end if;
  if mode = 'live' then raise exception 'بوابة الدفع مش متصلة لسه. ادفع كاش أو كلّم الدعم.' using errcode='P0001'; end if;
  if coalesce(btrim(p_key),'') = '' then raise exception 'مفتاح التكرار ناقص. حدّث الصفحة وجرّب تاني.' using errcode='P0001'; end if;
  select * into ex from public.svc_payment_transactions where idempotency_key = p_key;
  if ex.id is not null then return jsonb_build_object('ok', true, 'duplicate', true, 'payment_id', ex.id); end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode='P0001'; end if;
  if public.svc_actor_role_for(p_order) <> 'resident' then raise exception 'صاحب الطلب بس هو اللي يعمل كده.' using errcode='P0001'; end if;
  select * into f from public.svc_order_financials where order_id = o.id order by version desc limit 1;
  if f.id is null then raise exception 'مفيش سعر متفق عليه لسه. اتفقوا الأول.' using errcode='P0001'; end if;
  v_expected := f.service_value - f.discount + f.travel_fee + f.materials + f.taxes + f.other_fees;
  perform public.svc_money_init(o.id);
  perform public.svc_money_transition(o.id, 'payment_pending', 'بدء دفع إلكتروني (محاكاة)', 'electronic');
  insert into public.svc_payment_transactions(order_id, provider_id, payer_id, method, channel, amount, expected_amount,
         idempotency_key, is_simulated, created_by)
  values (o.id, o.provider_id, o.resident_id, 'electronic', 'simulation', v_expected, v_expected, p_key, true, auth.uid())
  returning svc_payment_transactions.id into v_id;
  return jsonb_build_object('ok', true, 'payment_id', v_id, 'amount', v_expected, 'simulated', true);
end $function$

-- ##############################################################
-- svc_payments_record_cash(uuid,numeric,text)
-- قبل:
--  1. مفتاح التكرار مطلوب
--  2. المفتاح ده مستخدم لطلب تاني
--  3. الطلب مش موجود
--  4. تسجيل الكاش للمزوّد صاحب الطلب أو الإدارة
--  5. المبلغ لازم يكون أكبر من صفر
--  6. المبلغ (%) أعلى بكتير من المتوقع (%)
-- بعد:
--  1. مفتاح التكرار ناقص. حدّث الصفحة وجرّب تاني.
--  2. المفتاح ده مستخدم في طلب تاني.
--  3. الطلب مش موجود. ارجع لقايمة الطلبات.
--  4. تسجيل الكاش للمزوّد صاحب الشغلانة أو الإدارة.
--  5. المبلغ لازم يبقى أكبر من صفر.
--  6. المبلغ % أعلى بكتير من المتوقع %. راجع الرقم.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_payments_record_cash(p_order uuid, p_amount numeric, p_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; pid uuid := public.svc_my_provider_id(); ex public.svc_payment_transactions;
        f public.svc_order_financials; v_expected numeric; v_id uuid; role text;
begin
  if coalesce(btrim(p_key),'') = '' then raise exception 'مفتاح التكرار ناقص. حدّث الصفحة وجرّب تاني.' using errcode='P0001'; end if;
  select * into ex from public.svc_payment_transactions where idempotency_key = p_key;
  if ex.id is not null then
    if ex.order_id <> p_order then raise exception 'المفتاح ده مستخدم في طلب تاني.' using errcode='P0001'; end if;
    return jsonb_build_object('ok', true, 'duplicate', true, 'payment_id', ex.id);
  end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode='P0001'; end if;
  role := public.svc_actor_role_for(p_order);
  if role not in ('provider','admin') then raise exception 'تسجيل الكاش للمزوّد صاحب الشغلانة أو الإدارة.' using errcode='P0001'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'المبلغ لازم يبقى أكبر من صفر.' using errcode='P0001'; end if;
  select * into f from public.svc_order_financials where order_id = o.id order by version desc limit 1;
  v_expected := case when f.id is null then coalesce(o.final_price, o.agreed_price)
              else f.service_value - f.discount + f.travel_fee + f.materials + f.taxes + f.other_fees end;
  if v_expected is not null and p_amount > v_expected * 1.5 then
    raise exception 'المبلغ % أعلى بكتير من المتوقع %. راجع الرقم.', p_amount, v_expected using errcode='P0001';
  end if;
  perform public.svc_money_init(o.id);
  if (select money_state from public.svc_order_money where order_id = o.id) = 'none' then
    perform public.svc_money_transition(o.id, 'cash_due', 'دفع كاش', 'cash');
  end if;
  perform public.svc_money_transition(o.id, 'cash_recorded', 'تسجيل استلام كاش', 'cash');
  insert into public.svc_payment_transactions(order_id, provider_id, payer_id, purpose, method, channel, amount, expected_amount,
         status, idempotency_key, created_by, confirmed_by, confirmed_at)
  values (o.id, o.provider_id, o.resident_id, 'service', 'cash', 'manual', p_amount, v_expected, 'succeeded', p_key, auth.uid(), auth.uid(), now())
  returning svc_payment_transactions.id into v_id;
  perform public.svc_audit_write('payment_cash','order', o.id::text, null,
          jsonb_build_object('payment_id', v_id, 'amount', p_amount, 'expected', v_expected), null);
  return jsonb_build_object('ok', true, 'payment_id', v_id, 'amount', p_amount, 'expected_amount', v_expected,
                            'mismatch', v_expected is not null and p_amount <> v_expected);
end $function$

-- ##############################################################
-- svc_provider_reply_review(uuid,text)
-- قبل:
--  1. التقييم مش موجود
--  2. مالكش صلاحية
-- بعد:
--  1. التقييم مش موجود.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_provider_reply_review(p_review uuid, p_text text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); r public.svc_reviews;
begin
  select * into r from public.svc_reviews where id = p_review;
  if r.id is null then raise exception 'التقييم مش موجود.' using errcode = 'P0001'; end if;
  if r.provider_id <> pid then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  update public.svc_reviews set provider_reply = p_text, replied_at = now() where id = p_review returning * into r;
  return to_jsonb(r);
end $function$

-- ##############################################################
-- svc_publish_order(uuid,uuid[])
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
--  3. الطلب ده مش مسودة (%)
--  4. لازم تكمّل الحقول المطلوبة قبل النشر: %
--  5. اكتب وصف الطلب قبل النشر
--  6. نوع الطلب غير معروف
--  7. أقل مبلغ للطلب % ج.
--  8. الطلب المباشر محتاج مزّود واحد معتمد
--  9. اختار مزّود واحد على الأقل قبل النشر
--  10. أقصى عدد مزّودين للعرض %
--  11. وصلت للحد اليومي لعدد الطلبات (%). جرّب تاني بكرة.
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. الطلب ده مش مسودة (%). مينفعش يتعدل.
--  4. كمّل الحقول دي قبل النشر: %.
--  5. اكتب وصف الطلب قبل النشر.
--  6. نوع الطلب مش مفهوم. اختار طلب عروض أو طلب مباشر.
--  7. أقل مبلغ للطلب % جنيه. زوّد المبلغ.
--  8. الطلب المباشر محتاج مزوّد معتمد. اختار واحد.
--  9. اختار مزوّد واحد على الأقل قبل النشر.
--  10. أقصى عدد مزوّدين للطلب %. قلّل العدد.
--  11. وصلت لحد % طلبات في اليوم. جرّب تاني بكرة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_publish_order(p_order uuid, p_targets uuid[] DEFAULT NULL::uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; s public.svc_settings; tgt uuid; tgts uuid[]; n int;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  if o.status <> 'draft' then raise exception 'الطلب ده مش مسودة (%). مينفعش يتعدل.', o.status using errcode = 'P0001'; end if;
  s := public.svc_setting();
  -- الحقول المطلوبة في نموذج الخدمة لازم تكون مكتملة قبل النشر
  declare missing text;
  begin
    select string_agg(f.label_ar, '، ' order by f.sort) into missing
      from public.svc_category_fields f
     where f.is_active and f.is_required and f.applies_to = 'order'
       and (f.service_id = o.service_id
            or (f.service_id is null and f.category_id = o.category_id))
       and coalesce(btrim(coalesce(o.answers ->> f.code, '')), '') = '';
    if missing is not null then
      raise exception 'كمّل الحقول دي قبل النشر: %.', missing using errcode = 'P0001';
    end if;
  end;
  if coalesce(btrim(o.description), '') = '' then
    raise exception 'اكتب وصف الطلب قبل النشر.' using errcode = 'P0001';
  end if;
  if o.mode not in ('direct','quotes') then raise exception 'نوع الطلب مش مفهوم. اختار طلب عروض أو طلب مباشر.' using errcode = 'P0001'; end if;
  if o.estimate_max is not null and o.estimate_max < s.min_order_amount then
    raise exception 'أقل مبلغ للطلب % جنيه. زوّد المبلغ.', s.min_order_amount using errcode = 'P0001';
  end if;
  tgts := coalesce(p_targets, o.draft_targets, '{}');
  tgts := array(select t from unnest(tgts) t
                 where exists (select 1 from public.svc_providers p where p.id = t and p.verification_status = 'approved'));
  n := coalesce(array_length(tgts, 1), 0);
  if o.mode = 'direct' and n <> 1 then
    raise exception 'الطلب المباشر محتاج مزوّد معتمد. اختار واحد.' using errcode = 'P0001';
  end if;
  if o.mode = 'quotes' and n < 1 then
    raise exception 'اختار مزوّد واحد على الأقل قبل النشر.' using errcode = 'P0001';
  end if;
  if n > s.max_quote_targets then
    raise exception 'أقصى عدد مزوّدين للطلب %. قلّل العدد.', s.max_quote_targets using errcode = 'P0001';
  end if;
  if (select count(*) from public.svc_orders o2
        where o2.resident_id = uid
          and o2.status <> 'draft'
          and o2.created_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
     ) >= coalesce(s.max_orders_per_day, 10) then
    raise exception 'وصلت لحد % طلبات في اليوم. جرّب تاني بكرة.', coalesce(s.max_orders_per_day, 10) using errcode = 'P0001';
  end if;
  delete from public.svc_order_targets where order_id = o.id;
  foreach tgt in array tgts loop
    insert into public.svc_order_targets(order_id, provider_id) values (o.id, tgt);
  end loop;
  update public.svc_orders set status = 'sent', draft_targets = null, updated_at = now(),
         response_deadline = now() + make_interval(mins => s.provider_response_min)
   where id = o.id;
  insert into public.svc_quote_events(order_id, actor, actor_id, kind, price, body)
  values (o.id, 'resident', uid, 'offer', o.estimate_max,
          case when o.mode = 'direct' then 'طلب مباشر' else 'طلب عروض سعر' end);
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$

-- ##############################################################
-- svc_quote_agreement_guard()
-- قبل:
--  1. لازم توافق على اتفاقية المزوّد الحالية الأول
-- بعد:
--  1. وافق على اتفاقية المزوّد الحالية الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_quote_agreement_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare req boolean; vid uuid; uid uuid;
begin
  select agreement_required into req from public.svc_settings where id = 1;
  if not coalesce(req, false) then return new; end if;
  select id into vid from public.svc_agreement_versions where kind = 'provider' and is_current;
  if vid is null then return new; end if;
  select user_id into uid from public.svc_providers where id = new.provider_id;
  if not exists (select 1 from public.svc_agreement_acceptances a where a.version_id = vid and a.user_id = uid) then
    raise exception 'وافق على اتفاقية المزوّد الحالية الأول.' using errcode='P0001';
  end if;
  return new;
end $function$

-- ##############################################################
-- svc_quote_debt_guard()
-- قبل:
--  1. عدّيت حد المديونية. سدّد العمولة المستحقة عشان تقدر تقدّم عروض جديدة
-- بعد:
--  1. عدّيت حد المديونية. سدّد العمولة المستحقة قبل عروض جديدة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_quote_debt_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if tg_op = 'INSERT' and public.svc_provider_restricted(new.provider_id) then
    raise exception 'عدّيت حد المديونية. سدّد العمولة المستحقة قبل عروض جديدة.' using errcode='P0001';
  end if;
  return new;
end $function$

-- ##############################################################
-- svc_quote_guard()
-- قبل:
--  1. سعر العرض المقبول مقفول — أي تعديل بعرض جديد أو موافقة موثقة
--  2. العرض المقبول ميتغيرش لـ«%» من غير قرار موثق
-- بعد:
--  1. سعر العرض المقبول مقفول. أي تعديل بعرض جديد أو موافقة موثقة.
--  2. العرض المقبول ميتغيرش لـ«%» من غير قرار موثق.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_quote_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if old.status = 'accepted' and current_setting('app.quote_amend', true) is distinct from 'on' then
    if new.price is distinct from old.price or new.eta_minutes is distinct from old.eta_minutes then
      raise exception 'سعر العرض المقبول مقفول. أي تعديل بعرض جديد أو موافقة موثقة.' using errcode = 'P0001';
    end if;
    if new.status is distinct from old.status and new.status <> 'accepted' then
      raise exception 'العرض المقبول ميتغيرش لـ«%» من غير قرار موثق.', new.status using errcode = 'P0001';
    end if;
  end if;
  return new;
end $function$

-- ##############################################################
-- svc_receipt_immutable()
-- قبل:
--  1. الإيصال مقفول: المبالغ مينفعش تتعدل
-- بعد:
--  1. الإيصال مقفول. المبالغ مينفعش تتعدل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_receipt_immutable()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  if new.amount <> old.amount or new.commission_amount <> old.commission_amount or new.commission_rate <> old.commission_rate then
    raise exception 'الإيصال مقفول. المبالغ مينفعش تتعدل.' using errcode = 'P0001';
  end if;
  return new;
end $function$

-- ##############################################################
-- svc_refund_commission_trg()
-- قبل:
--  1. عكس العمولة فشل: %
-- بعد:
--  1. عكس العمولة مافيش: %. جرّب تاني أو كلّم الدعم.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_refund_commission_trg()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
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
                      order by a.seq desc limit 1), c.amount) into cur;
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
            raise exception 'عكس العمولة مافيش: %. جرّب تاني أو كلّم الدعم.', sqlerrm using errcode='P0001';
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
end $function$

-- ##############################################################
-- svc_refund_request(uuid,numeric,text,text)
-- قبل:
--  1. السبب ومفتاح التكرار مطلوبين
--  2. الطلب مش موجود
--  3. طلب الاسترداد للعميل أو الإدارة
--  4. مبلغ الاسترداد (%) أكبر من المتاح (%)
-- بعد:
--  1. اكتب السبب ومفتاح التكرار.
--  2. الطلب مش موجود. ارجع لقايمة الطلبات.
--  3. طلب الاسترداد للعميل أو الإدارة بس.
--  4. مبلغ الاسترداد % أكبر من المتاح %. قلّله.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_refund_request(p_order uuid, p_amount numeric, p_reason text, p_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; role text; paid numeric; done numeric; ex public.svc_refunds; rid uuid; ms text;
begin
  if coalesce(btrim(p_key),'') = '' or coalesce(btrim(p_reason),'') = '' then
    raise exception 'اكتب السبب ومفتاح التكرار.' using errcode='P0001'; end if;
  select * into ex from public.svc_refunds where idempotency_key = p_key;
  if ex.id is not null then return jsonb_build_object('ok', true, 'duplicate', true, 'refund_id', ex.id); end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode='P0001'; end if;
  role := public.svc_actor_role_for(p_order);
  if role not in ('resident','admin') then raise exception 'طلب الاسترداد للعميل أو الإدارة بس.' using errcode='P0001'; end if;
  select coalesce(sum(amount),0) into paid from public.svc_payment_transactions
   where order_id = o.id and purpose = 'service' and status = 'succeeded' and not is_simulated;
  select coalesce(sum(amount),0) into done from public.svc_refunds where order_id = o.id and status in ('pending','approved','paid');
  if p_amount is null or p_amount <= 0 or p_amount > paid - done then
    raise exception 'مبلغ الاسترداد % أكبر من المتاح %. قلّله.', p_amount, paid - done using errcode='P0001';
  end if;
  select money_state into ms from public.svc_order_money where order_id = o.id;
  if ms <> 'refund_pending' then perform public.svc_money_transition(o.id, 'refund_pending', 'طلب استرداد'); end if;
  insert into public.svc_refunds(order_id, amount, reason, status, requested_by, idempotency_key, kind)
  values (o.id, p_amount, p_reason, 'pending', auth.uid(), p_key, case when p_amount >= paid - done then 'full' else 'partial' end)
  returning id into rid;
  return jsonb_build_object('ok', true, 'refund_id', rid);
end $function$

-- ##############################################################
-- svc_submit_quote(uuid,numeric,text,integer)
-- قبل:
--  1. أقل مبلغ للطلب % ج.
--  2. مالكش ملف مزّود
--  3. اكتب سعر صحيح
--  4. الطلب مش موجود
--  5. الطلب مابقاش بياخد عروض
--  6. الطلب ده مش موجه لك
--  7. عندك عرض قايم بالفعل. عدّله أو استنى.
--  8. عرضك على الطلب ده حالته «%» — مش ممكن تقدّم عرض جديد
-- بعد:
--  1. أقل مبلغ للطلب % جنيه. زوّد المبلغ.
--  2. الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.
--  3. اكتب سعر صحيح.
--  4. الطلب مش موجود. ارجع لقايمة الطلبات.
--  5. الطلب ده مابقاش بياخد عروض.
--  6. الطلب ده مش موجه لك.
--  7. عندك عرض قايم. عدّله أو استنى الرد.
--  8. عرضك حالته «%». مينفعش تقدّم عرض جديد.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_submit_quote(p_order uuid, p_price numeric, p_note text DEFAULT NULL::text, p_eta integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); o public.svc_orders; q public.svc_quotes;
begin
  if p_price < (select min_order_amount from public.svc_settings where id = 1) then
    raise exception 'أقل مبلغ للطلب % جنيه. زوّد المبلغ.', (select min_order_amount from public.svc_settings where id = 1) using errcode = 'P0001';
  end if;
  if pid is null then raise exception 'الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.' using errcode = 'P0001'; end if;
  if p_price is null or p_price <= 0 then raise exception 'اكتب سعر صحيح.' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.status not in ('sent','quoted') then raise exception 'الطلب ده مابقاش بياخد عروض.' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.svc_order_targets t where t.order_id = o.id and t.provider_id = pid) then
    raise exception 'الطلب ده مش موجه لك.' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.svc_quotes q2 where q2.order_id = o.id and q2.provider_id = pid
              and q2.status in ('sent','countered')) then
    raise exception 'عندك عرض قايم. عدّله أو استنى الرد.' using errcode = 'P0001';
  end if;
  -- 108: عرض قديم لنفس المزوّد على نفس الطلب (مسحوب أو مرفوض) بيتحدّث ويرجع 'sent'
  -- بدل صف جديد، لأن svc_quotes_order_provider_uq بيمنع صف تاني لنفس (الطلب، المزوّد).
  select * into q from public.svc_quotes where order_id = o.id and provider_id = pid;
  if q.id is not null then
    if q.status in ('withdrawn','rejected') then
      update public.svc_quotes
         set price = p_price, note = p_note, eta_minutes = p_eta, status = 'sent',
             expires_at = now() + interval '24 hours', updated_at = now()
       where id = q.id
       returning * into q;
    else
      raise exception 'عرضك حالته «%». مينفعش تقدّم عرض جديد.', q.status using errcode = 'P0001';
    end if;
  else
    insert into public.svc_quotes(order_id, provider_id, price, note, eta_minutes, expires_at)
    values (o.id, pid, p_price, p_note, p_eta, now() + interval '24 hours') returning * into q;
  end if;
  update public.svc_order_targets set status = 'quoted', responded_at = now()
   where order_id = o.id and provider_id = pid;
  update public.svc_orders set status = 'quoted', updated_at = now() where id = o.id and status = 'sent';
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (o.id, q.id, 'provider', auth.uid(), 'offer', p_price, p_note);
  perform public.svc_notify(o.resident_id, 'order', 'وصلك عرض سعر',
    'عرض بـ ' || p_price || ' ج على الطلب ' || o.code, o.id);
  return to_jsonb(q);
end $function$

-- ##############################################################
-- svc_submit_review(uuid,integer,text[],text)
-- قبل:
--  1. التقييم من ١ لـ٥ نجوم
--  2. الطلب مش موجود
--  3. مالكش صلاحية
--  4. التقييم بعد إتمام الطلب بس
--  5. قيّمت الطلب ده قبل كده
-- بعد:
--  1. التقييم من ١ لـ٥ نجوم.
--  2. الطلب مش موجود. ارجع لقايمة الطلبات.
--  3. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  4. التقييم بيبقى بعد ما الطلب يخلص.
--  5. قيّمت الطلب ده قبل كده.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_submit_review(p_order uuid, p_stars integer, p_tags text[] DEFAULT '{}'::text[], p_comment text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; r public.svc_reviews; jid uuid;
begin
  -- 106: نطاق النجوم بيتفحص الأول قبل أي شرط تاني، عشان الرسالة تكون واضحة
  --      («التقييم من ١ لـ٥ نجوم») مش «التقييم بعد إتمام الطلب».
  if p_stars is null or p_stars < 1 or p_stars > 5 then
    raise exception 'التقييم من ١ لـ٥ نجوم.' using errcode = 'P0001';
  end if;
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  if o.status <> 'completed' then raise exception 'التقييم بيبقى بعد ما الطلب يخلص.' using errcode = 'P0001'; end if;
  if exists (select 1 from public.svc_reviews where order_id = o.id) then
    raise exception 'قيّمت الطلب ده قبل كده.' using errcode = 'P0001';
  end if;
  select id into jid from public.svc_jobs where order_id = o.id;
  insert into public.svc_reviews(order_id, job_id, resident_id, provider_id, stars, tags, comment, is_test)
  values (o.id, jid, uid, o.provider_id, p_stars, coalesce(p_tags,'{}'), p_comment, o.is_test) returning * into r;
  if p_stars = 5 then perform public.svc_discipline(o.provider_id, 'five_star', 1, o.id, 'تقييم 5 نجوم'); end if;
  return to_jsonb(r);
end $function$

-- ##############################################################
-- svc_update_order_draft(uuid,text,text,numeric,numeric,timestamp with time zone,uuid[],numeric,text,jsonb)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
--  3. التعديل ده للمسودات بس (الطلب %)
--  4. أقل مبلغ للطلب % ج.
--  5. نوع الطلب غير معروف
--  6. الطلب المباشر مزّود واحد بس
--  7. أقصى عدد مزّودين للعرض %
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. التعديل للمسودات بس. الطلب ده %.
--  4. أقل مبلغ للطلب % جنيه. زوّد المبلغ.
--  5. نوع الطلب مش مفهوم. اختار طلب عروض أو طلب مباشر.
--  6. الطلب المباشر لمزوّد واحد بس. اختار مزوّد واحد.
--  7. أقصى عدد مزوّدين للطلب %. قلّل العدد.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_update_order_draft(p_order uuid, p_description text DEFAULT NULL::text, p_address text DEFAULT NULL::text, p_lat numeric DEFAULT NULL::numeric, p_lng numeric DEFAULT NULL::numeric, p_scheduled timestamp with time zone DEFAULT NULL::timestamp with time zone, p_targets uuid[] DEFAULT NULL::uuid[], p_estimate numeric DEFAULT NULL::numeric, p_mode text DEFAULT NULL::text, p_photos jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; s public.svc_settings; tgt uuid; tgts uuid[]; n int;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  if o.status <> 'draft' then raise exception 'التعديل للمسودات بس. الطلب ده %.', o.status using errcode = 'P0001'; end if;
  s := public.svc_setting();
  if p_estimate is not null and p_estimate < s.min_order_amount then
    raise exception 'أقل مبلغ للطلب % جنيه. زوّد المبلغ.', s.min_order_amount using errcode = 'P0001';
  end if;
  if p_mode is not null and p_mode not in ('direct','quotes') then raise exception 'نوع الطلب مش مفهوم. اختار طلب عروض أو طلب مباشر.' using errcode = 'P0001'; end if;
  tgts := coalesce(o.draft_targets, '{}');
  if p_targets is not null then
    tgts := '{}';
    foreach tgt in array p_targets loop
      if exists (select 1 from public.svc_providers p where p.id = tgt and p.verification_status = 'approved') then
        tgts := tgts || tgt;
      end if;
    end loop;
  end if;
  n := coalesce(array_length(tgts, 1), 0);
  if coalesce(p_mode, o.mode) = 'direct' and n > 1 then
    raise exception 'الطلب المباشر لمزوّد واحد بس. اختار مزوّد واحد.' using errcode = 'P0001';
  end if;
  if n > s.max_quote_targets then
    raise exception 'أقصى عدد مزوّدين للطلب %. قلّل العدد.', s.max_quote_targets using errcode = 'P0001';
  end if;
  update public.svc_orders set
    description = coalesce(p_description, description),
    address_text = coalesce(p_address, address_text),
    lat = coalesce(p_lat, lat),
    lng = coalesce(p_lng, lng),
    scheduled_at = coalesce(p_scheduled, scheduled_at),
    estimate_max = coalesce(p_estimate, estimate_max),
    mode = coalesce(p_mode, mode),
    photos = coalesce(p_photos, photos),
    draft_targets = tgts,
    updated_at = now()
  where id = o.id;
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$

-- ##############################################################
-- svc_wallet_charge_commission(uuid)
-- قبل:
--  1. الطلب مش موجود
--  2. مفيش عمولة مسجلة على الطلب ده
--  3. مفيش حساب للمزوّد
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مفيش عمولة على الطلب ده.
--  3. الحساب ده مش مسجّل كمزوّد.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_wallet_charge_commission(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; jid uuid; c public.svc_commissions; u uuid; bal numeric;
begin
  perform public.svc_wallet_guard();
  -- 113: تحريك فلوس من محفظة مزوّد — للمالية بس، ومش مفتوحة لأي مستخدم
  perform public.svc_require_permission('finance.collect_review');
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  select id into jid from public.svc_jobs where order_id = o.id;

  -- شغلانة ملغية: مفيش خصم من محفظة المزوّد ومفيش تحويل العمولة لـcollected
  if jid is not null and exists (select 1 from public.svc_jobs j where j.id = jid and j.status = 'cancelled') then
    return jsonb_build_object('ok', true, 'charged', false, 'reason', 'الشغلانة ملغية');
  end if;

  select * into c from public.svc_commissions where job_id = jid;
  if c.id is null then raise exception 'مفيش عمولة على الطلب ده.' using errcode = 'P0001'; end if;
  if c.status = 'waived' or coalesce(c.amount, 0) = 0 then
    return jsonb_build_object('ok', true, 'charged', false, 'reason', 'الشغلانة دي مجانية');
  end if;
  if c.status in ('collected', 'settled', 'partially_settled') then
    return jsonb_build_object('ok', true, 'charged', false, 'reason', 'العمولة محصّلة بالفعل');
  end if;

  select p.user_id into u from public.svc_providers p where p.id = c.provider_id;
  if u is null then raise exception 'الحساب ده مش مسجّل كمزوّد.' using errcode = 'P0001'; end if;

  bal := public.svc_wallet_apply(u, 'commission', 'debit', c.amount,
           'comm:' || o.id::text, 'order', o.id, 'عمولة الطلب');

  update public.svc_commissions set status = 'collected' where id = c.id;

  return jsonb_build_object('ok', true, 'charged', true, 'amount', c.amount, 'balance', bal);
end $function$

-- ##############################################################
-- svc_withdraw_quote(uuid)
-- قبل:
--  1. مالكش ملف مزّود
--  2. العرض مش موجود
--  3. العرض ده مش بتاعك
--  4. مش ممكن تسحب عرض حالته %
--  5. مش ممكن تسحب عرض بعد ما الطلب اتحدد
-- بعد:
--  1. الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.
--  2. العرض مش موجود. حدّث الصفحة وشوف العروض.
--  3. العرض ده مش بتاعك.
--  4. مش ينفع تسحب عرض حالته %.
--  5. مش ينفع تسحب العرض بعد ما الطلب اتحدد.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_withdraw_quote(p_quote uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); q public.svc_quotes; o public.svc_orders;
begin
  if pid is null then raise exception 'الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.' using errcode = 'P0001'; end if;
  select * into q from public.svc_quotes where id = p_quote for update;
  if q.id is null then raise exception 'العرض مش موجود. حدّث الصفحة وشوف العروض.' using errcode = 'P0001'; end if;
  if q.provider_id <> pid then raise exception 'العرض ده مش بتاعك.' using errcode = 'P0001'; end if;
  if q.status not in ('sent','countered') then
    raise exception 'مش ينفع تسحب عرض حالته %.', q.status using errcode = 'P0001';
  end if;
  select * into o from public.svc_orders where id = q.order_id;
  if o.status not in ('sent','quoted') then
    raise exception 'مش ينفع تسحب العرض بعد ما الطلب اتحدد.' using errcode = 'P0001';
  end if;
  update public.svc_quotes set status = 'withdrawn', updated_at = now() where id = q.id;
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (q.order_id, q.id, 'provider', auth.uid(), 'withdrawn', q.price, 'المزوّد سحب العرض');
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (q.order_id, auth.uid(), 'provider', 'المزوّد سحب عرضه (' || q.price || ' ج).', 'system');
  perform public.svc_notify(o.resident_id, 'order', 'عرض اتسحب',
    'مزوّد سحب عرضه على الطلب ' || o.code || '.', q.order_id);
  return jsonb_build_object('ok', true, 'quote_id', q.id, 'status', 'withdrawn');
end $function$
