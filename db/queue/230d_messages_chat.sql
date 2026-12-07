-- ================================================================
-- 230d_messages_chat.sql — نصوص المحادثة + قايمة مستنية الإصدار
-- المصدر: تعريفات الإنتاج الحيّة (286 دالة) — pg_get_functiondef حرفي.
-- القاعدة: نص بس. مفيش منطق ولا توقيع ولا errcode اتغيّر.
-- التنفيذ: 230 آخر ملف في النافذة، بعد كل ملفات الإصدار.
-- ================================================================

-- القايمة:
--   1. svc_chat_access(uuid)  (2 رسالة)
--   2. svc_chat_lock_guard()  (1 رسالة)
--   3. svc_chat_unlock_pay(uuid)  (6 رسالة)
--   4. svc_conversation_messages(uuid,integer)  (2 رسالة)
--   5. svc_messages_price_guard_trg()  (2 رسالة)
--   6. svc_send_message(uuid,text)  (3 رسالة)


-- ##############################################################
-- svc_chat_access(uuid)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_chat_access(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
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
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if not (o.resident_id = auth.uid() or (pid is not null and o.provider_id = pid) or public.svc_is_admin()) then
    raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001';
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
end $function$

-- ##############################################################
-- svc_chat_lock_guard()
-- قبل:
--  1. المحادثة مقفولة عليك — لازم عمولة آخر صفقة تتدفع الأول (المستحق: % جنيه)
-- بعد:
--  1. المحادثة مقفولة. سدّد عمولة آخر شغلانة الأول (% جنيه).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_chat_lock_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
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
    raise exception 'المحادثة مقفولة. سدّد عمولة آخر شغلانة الأول (% جنيه).',
      coalesce(a->>'commission_due', '0') using errcode = 'P0001';
  end if;
  return new;
end $function$

-- ##############################################################
-- svc_chat_unlock_pay(uuid)
-- قبل:
--  1. قفل المحادثة مش مفعّل
--  2. الطلب مش موجود
--  3. المزوّد صاحب الطلب بس اللي يدفع
--  4. المحادثة مفتوحة بالفعل — مفيش حاجة تتدفع
--  5. مفيش مبلغ مستحق
--  6. مفيش حساب للمزوّد
-- بعد:
--  1. قفل المحادثة مش مفعّل. كلّم الدعم.
--  2. الطلب مش موجود. ارجع لقايمة الطلبات.
--  3. المزوّد صاحب الشغلانة بس هو اللي يدفع.
--  4. المحادثة مفتوحة خلاص. مفيش حاجة تتدفع.
--  5. مفيش مبلغ مستحق عليك.
--  6. الحساب ده مش مسجّل كمزوّد.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_chat_unlock_pay(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  o public.svc_orders;
  pid uuid := public.svc_my_provider_id();
  v_on boolean := coalesce((select s.chat_unlock_enabled from public.svc_settings s where s.id = 1), false);
  a jsonb;
  due numeric;
  u uuid;
  bal numeric;
begin
  if not v_on then raise exception 'قفل المحادثة مش مفعّل. كلّم الدعم.' using errcode = 'P0001'; end if;
  perform public.svc_wallet_guard();

  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if pid is null or o.provider_id is distinct from pid then
    raise exception 'المزوّد صاحب الشغلانة بس هو اللي يدفع.' using errcode = 'P0001';
  end if;

  a := public.svc_chat_access(p_order);
  if (a->>'allowed')::boolean is true then
    raise exception 'المحادثة مفتوحة خلاص. مفيش حاجة تتدفع.' using errcode = 'P0001';
  end if;
  due := coalesce((a->>'commission_due')::numeric, 0);
  if due <= 0 then raise exception 'مفيش مبلغ مستحق عليك.' using errcode = 'P0001'; end if;

  select p.user_id into u from public.svc_providers p where p.id = pid;
  if u is null then raise exception 'الحساب ده مش مسجّل كمزوّد.' using errcode = 'P0001'; end if;

  bal := public.svc_wallet_apply(u, 'commission', 'debit', due,
           'chat:' || o.id::text, 'order', o.id, 'فتح محادثة');

  return jsonb_build_object('ok', true, 'paid', true, 'amount', due, 'balance', bal);
end $function$

-- ##############################################################
-- svc_conversation_messages(uuid,integer)
-- قبل:
--  1. المحادثة مش موجودة
--  2. مالكش صلاحية
-- بعد:
--  1. المحادثة مش موجودة.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_conversation_messages(p_conversation uuid, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c svc_conversations; pid uuid := svc_my_provider_id();
begin
  select * into c from svc_conversations where id = p_conversation;
  if c.id is null then raise exception 'المحادثة مش موجودة.' using errcode = 'P0001'; end if;
  if not (c.resident_id = auth.uid() or (pid is not null and c.provider_id = pid) or svc_is_admin()) then
    raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001';
  end if;
  return coalesce((select jsonb_agg(t) from (
    select m.id, m.sender_id, m.sender_role, m.body, m.kind, m.media_path, m.created_at
      from svc_messages m where m.conversation_id = c.id order by m.created_at desc limit p_limit) t), '[]'::jsonb);
end $function$

-- ##############################################################
-- svc_messages_price_guard_trg()
-- قبل:
--  1. رسالة عرض السعر لازم تكون مربوطة بعرض سعر
--  2. عرض السعر ده مش تابع للطلب أو مش بتاعك
-- بعد:
--  1. رسالة العرض لازم تتربط بعرض.
--  2. العرض ده مش على الطلب أو مش بتاعك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_messages_price_guard_trg()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_reason text;
  v_ok boolean;
begin
  -- 106: رسائل النظام اللي بيكتبها الباك اند بنفسه (سحب عرض، اتفاق، تحصيل، تأكيد إتمام)
  --      فيها مبالغ بشكل طبيعي، وهي مش عرض سعر. لازم تعدي.
  if coalesce(new.kind, 'text') = 'system' then
    return new;
  end if;

  -- رسالة عرض رسمي: لازم مربوطة بعرض سعر تابع لنفس الطلب ولسيّد الرسالة
  if coalesce(new.kind, 'text') = 'quote' then
    if new.quote_id is null then
      raise exception 'رسالة العرض لازم تتربط بعرض.' using errcode = 'P0001';
    end if;
    select exists (
      select 1 from public.svc_quotes q
        join public.svc_providers p on p.id = q.provider_id
       where q.id = new.quote_id and q.order_id = new.order_id and p.user_id = new.sender_id)
      into v_ok;
    if not v_ok then
      raise exception 'العرض ده مش على الطلب أو مش بتاعك.' using errcode = 'P0001';
    end if;
    return new;
  end if;

  -- المزوّد بس هو اللي ممنوع يكتب سعر
  if new.sender_role = 'provider' then
    v_reason := public.svc_chat_price_guard(new.body);
    if v_reason is not null then
      raise exception '%', v_reason using errcode = 'P0001';
    end if;
  end if;

  return new;
end $function$

-- ##############################################################
-- svc_send_message(uuid,text)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
--  3. اكتب رسالة
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. اكتب رسالتك الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_send_message(p_order uuid, p_body text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); o public.svc_orders;
        m public.svc_messages; r text;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.resident_id = uid then r := 'resident';
  elsif pid is not null and o.provider_id = pid then r := 'provider';
  elsif public.svc_is_admin() then r := 'admin';
  else raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  if coalesce(trim(p_body),'') = '' then raise exception 'اكتب رسالتك الأول.' using errcode = 'P0001'; end if;
  insert into public.svc_messages(order_id, sender_id, sender_role, body)
  values (o.id, uid, r, trim(p_body)) returning * into m;
  return to_jsonb(m);
end $function$

-- ================================================================
-- مستنية الإصدار — دوال النصوص بتاعتها مش في الملفات الأربعة، لأنها متعدّلة في ملفات الإصدار
-- (225c / 225c2 / 215e / 227a). الـcreate or replace هنا هيمسح الحمايات اللي جوه الجسم،
-- فالنصوص دي بتتطبق **جوه ملفات الإصدار نفسها**، مش في 230.
--
-- ترتيب التنفيذ: 230 آخر ملف في النافذة، بعد كل ملفات الإصدار. لو 230 اتنفذ قبلهم،
-- الإصدار هيرجّع النصوص القديمة والشغل يضيع.
-- ================================================================

-- ##########################################################
-- svc_accept_quote(uuid)  (2 رسالة)
-- قبل:
--  1. العرض مش موجود
--  2. مالكش صلاحية
-- بعد:
--  1. العرض مش موجود. حدّث الصفحة وشوف العروض.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##########################################################
-- ##########################################################
-- svc_agree(uuid,uuid,numeric)  (7 رسالة)
-- قبل:
--  1. لازم تسجل دخول
--  2. الطلب مش موجود
--  3. مالكش صلاحية
--  4. الطلب مش في مرحلة الاتفاق
--  5. أقل مبلغ للطلب % ج.
--  6. العرض مش تابع للطلب
--  7. العرض ده مش متاح للقبول — حالته «%». اختار عرض قايم.
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. الطلب مش موجود. ارجع لقايمة الطلبات.
--  3. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  4. الطلب مش في مرحلة الاتفاق لسه.
--  5. أقل مبلغ للطلب % جنيه. زوّد المبلغ.
--  6. العرض ده مش على الطلب ده.
--  7. العرض ده حالته «%». اختار عرض قايم.
-- ##########################################################
-- ##########################################################
-- svc_job_detail(uuid)  (1 رسالة)
-- قبل:
--  1. الشغلانة مش متاحة
-- بعد:
--  1. الشغلانة مش متاحة دلوقتي.
-- ##########################################################
-- ##########################################################
-- svc_my_orders(text,integer)  (1 رسالة)
-- قبل:
--  1. لازم تسجل دخول
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
-- ##########################################################
-- ##########################################################
-- svc_order_detail(uuid)  (2 رسالة)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية على الطلب ده
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. الطلب ده مش بتاعك. افتح طلباتك.
-- ##########################################################
-- ##########################################################
-- svc_provider_status(uuid,text,numeric,numeric,text)  (7 رسالة)
-- قبل:
--  1. مالكش ملف مزّود
--  2. الطلب مش موجود
--  3. الطلب ده مش بتاعك
--  4. الطلب مش في مرحلة التنفيذ
--  5. اكتب السعر النهائي
--  6. اكتب المبلغ اللي حصّلته
--  7. حالة غير مسموحة
-- بعد:
--  1. الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.
--  2. الطلب مش موجود. ارجع لقايمة الطلبات.
--  3. الطلب ده مش بتاعك. افتح طلباتك.
--  4. الطلب مش في مرحلة التنفيذ لسه.
--  5. اكتب السعر النهائي.
--  6. اكتب المبلغ اللي حصّلته.
--  7. مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.
-- ##########################################################

-- أسماء اتقالت ومش موجودة في ملف تعريفات الإنتاج (مالهاش نص عربي، أو لسه مش موجودة):
--   - svc_my_jobs
--   - svc_order_sensitive
--   - svc_text_has_phone
--   - svc_text_mask_phone
--   - svc_text_phone_suspect
--   - svc_admin_orders
-- ================================================================
