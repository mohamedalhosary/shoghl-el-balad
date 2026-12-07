-- ================================================================
-- 230b_messages_account.sql — نصوص المستخدم: الحساب، المنطقة، الملف، الكتالوج، المحفظة، البلاغات، الصلاحيات
-- المصدر: تعريفات الإنتاج الحيّة (286 دالة) — pg_get_functiondef حرفي.
-- القاعدة: نص بس. مفيش منطق ولا توقيع ولا errcode اتغيّر. مفيش مفتاح ولا معرّف اتغيّر.
-- كل دالة: قايمة قبل/بعد، وبعدها التعريف الكامل.
-- الدوال اللي في ملفات الإصدار مش هنا — قايمتها في آخر 230d_messages_chat.sql.
-- ================================================================

-- القايمة:
--   1. svc_account_verify(text)  (2 رسالة)
--   2. svc_audit_immutable()  (1 رسالة)
--   3. svc_catalog_image_check(text)  (7 رسالة)
--   4. svc_category(text,uuid)  (1 رسالة)
--   5. svc_category_guard()  (3 رسالة)
--   6. svc_cms_page(text)  (2 رسالة)
--   7. svc_confirm_completion(uuid)  (3 رسالة)
--   8. svc_conversation_send(uuid,text,text)  (4 رسالة)
--   9. svc_counter_offer(uuid,numeric,text)  (5 رسالة)
--  10. svc_device_token_delete(text)  (2 رسالة)
--  11. svc_device_token_save(text,text)  (2 رسالة)
--  12. svc_ensure_profile(text,text)  (1 رسالة)
--  13. svc_favorite_toggle(uuid)  (1 رسالة)
--  14. svc_fin_block_delete()  (1 رسالة)
--  15. svc_fin_block_mutation()  (1 رسالة)
--  16. svc_fin_record(uuid,text)  (1 رسالة)
--  17. svc_heartbeat()  (2 رسالة)
--  18. svc_ledger_immutable()  (1 رسالة)
--  19. svc_lifecycle_state(uuid)  (1 رسالة)
--  20. svc_local_post_get(uuid)  (4 رسالة)
--  21. svc_me()  (1 رسالة)
--  22. svc_mkt_inquiry_send(uuid,text,text)  (3 رسالة)
--  23. svc_mkt_listing_get(uuid)  (2 رسالة)
--  24. svc_mkt_listing_publish(uuid)  (5 رسالة)
--  25. svc_mkt_listing_save(jsonb)  (6 رسالة)
--  26. svc_mkt_report(uuid,text,text)  (3 رسالة)
--  27. svc_mkt_seller_upsert(text,text,uuid)  (2 رسالة)
--  28. svc_money_transition(uuid,text,text,text)  (6 رسالة)
--  29. svc_my_debt()  (1 رسالة)
--  30. svc_my_reports(integer,integer)  (1 رسالة)
--  31. svc_notifications_list(integer)  (1 رسالة)
--  32. svc_notifications_read(uuid)  (1 رسالة)
--  33. svc_pay_tx_guard()  (3 رسالة)
--  34. svc_peer_presence(uuid)  (4 رسالة)
--  35. svc_post_comment_add(uuid,text)  (3 رسالة)
--  36. svc_profile_set_home_area(uuid)  (3 رسالة)
--  37. svc_provider_categories_set(uuid[])  (1 رسالة)
--  38. svc_provider_detail(uuid)  (3 رسالة)
--  39. svc_provider_doc_add(text,text)  (2 رسالة)
--  40. svc_provider_doc_history_list(uuid,integer)  (3 رسالة)
--  41. svc_provider_portfolio_add(text,text)  (3 رسالة)
--  42. svc_provider_portfolio_attach(text,text)  (3 رسالة)
--  43. svc_provider_set_availability(jsonb,numeric,boolean)  (1 رسالة)
--  44. svc_provider_status(uuid,text,numeric,numeric,text)  (8 رسالة)
--  45. svc_receivables_guard()  (3 رسالة)
--  46. svc_refresh_fair_prices()  (1 رسالة)
--  47. svc_register_provider(uuid,text,integer,text,uuid[],uuid[],text,text,numeric)  (4 رسالة)
--  48. svc_report_attach(uuid,text[])  (6 رسالة)
--  49. svc_report_attachments_list(uuid)  (1 رسالة)
--  50. svc_report_content(text,uuid,text,text)  (2 رسالة)
--  51. svc_require_active_account()  (3 رسالة)
--  52. svc_require_admin()  (1 رسالة)
--  53. svc_require_admin(text)  (4 رسالة)
--  54. svc_require_internal_or_admin()  (1 رسالة)
--  55. svc_require_permission(text)  (1 رسالة)
--  56. svc_respond_counter(uuid,text,numeric,text)  (5 رسالة)
--  57. svc_set_place(uuid,uuid,uuid)  (1 رسالة)
--  58. svc_sports_tournament_get(uuid)  (2 رسالة)
--  59. svc_storage_file_check(text,text,bigint,text[])  (6 رسالة)
--  60. svc_trg_require_active()  (1 رسالة)
--  61. svc_wallet_apply(uuid,text,text,numeric,text,text,uuid,text)  (7 رسالة)
--  62. svc_wallet_guard()  (1 رسالة)
--  63. svc_wallet_guard_user()  (1 رسالة)
--  64. svc_wallet_penalty_guard()  (2 رسالة)
--  65. svc_wallet_request_deposit(numeric,text,text,text)  (5 رسالة)
--  66. svc_wallet_request_withdrawal(numeric,text,text)  (5 رسالة)
--  67. svc_watch_service(uuid,uuid)  (1 رسالة)
--  68. svc_webhook_guard()  (3 رسالة)


-- ##############################################################
-- svc_account_verify(text)
-- قبل:
--  1. لازم تسجل دخول
--  2. مفيش ملف حساب — كمّل التسجيل الأول
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. مفيش ملف حساب لسه. كمّل التسجيل الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_account_verify(p_code text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  uid uuid := auth.uid();
  p public.svc_profiles;
  v public.svc_account_verifications;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;

  select * into p from public.svc_profiles where user_id = uid;
  if p.user_id is null then
    raise exception 'مفيش ملف حساب لسه. كمّل التسجيل الأول.' using errcode = 'P0001';
  end if;
  if p.account_status = 'active' then return 'active'; end if;
  if p.account_status <> 'pending' then return 'not_pending'; end if;

  select * into v from public.svc_account_verifications where user_id = uid;
  if v.user_id is null then return 'expired'; end if;
  if v.expires_at <= now() then return 'expired'; end if;
  if coalesce(v.attempts, 0) >= 5 then return 'too_many_attempts'; end if;

  if btrim(coalesce(p_code, '')) <> v.code then
    update public.svc_account_verifications set attempts = coalesce(attempts, 0) + 1 where user_id = uid;
    return 'wrong_code';
  end if;

  update public.svc_profiles
     set account_status = 'active', verified_at = now(), verified_by = uid,
         verification_method = 'code', updated_at = now()
   where user_id = uid;
  delete from public.svc_account_verifications where user_id = uid;

  return 'active';
end $function$

-- ##############################################################
-- svc_audit_immutable()
-- قبل:
--  1. سجل التدقيق مقفول: التعديل أو الحذف ممنوع
-- بعد:
--  1. سجل التدقيق مقفول. مفيش تعديل ولا حذف.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_audit_immutable()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin raise exception 'سجل التدقيق مقفول. مفيش تعديل ولا حذف.' using errcode = 'P0001'; end $function$

-- ##############################################################
-- svc_catalog_image_check(text)
-- قبل:
--  1. المسار فاضي
--  2. المسار طويل جدًا (أقصى 500 حرف)
--  3. الرابط مش تابع لـsvc-catalog-images
--  4. مسار غير صالح
--  5. امتداد غير مسموح (jpg, png, webp بس)
--  6. الملف % مش موجود في الـbucket — ارفع الصورة الأول وبعدين اربطها
--  7. حجم الصورة أكبر من 2 ميجا
-- بعد:
--  1. المسار فاضي. اكتبه.
--  2. المسار طويل. أقصى 500 حرف.
--  3. الرابط مش من مخزن الصور. ارفع الصورة من التطبيق.
--  4. المسار غلط. جرّب تاني من التطبيق.
--  5. الصيغة مش مسموحة. jpg أو png أو webp بس.
--  6. الملف % مش مرفوع لسه. ارفع الصورة الأول وبعدين اربطها.
--  7. الصورة أكبر من 2 ميجا. صغّرها وارفعها تاني.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_catalog_image_check(p_value text)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v text := btrim(coalesce(p_value,'')); p text; o storage.objects; ext text; arr text[];
begin
  if v = '' then raise exception 'المسار فاضي. اكتبه.' using errcode = 'P0001'; end if;
  if length(v) > 500 then raise exception 'المسار طويل. أقصى 500 حرف.' using errcode = 'P0001'; end if;

  if v like 'http%' then
    if position('/storage/v1/object/public/svc-catalog-images/' in v) = 0 then
      raise exception 'الرابط مش من مخزن الصور. ارفع الصورة من التطبيق.' using errcode = 'P0001';
    end if;
    p := split_part(v, '/storage/v1/object/public/svc-catalog-images/', 2);
  else
    p := v;
  end if;

  p := ltrim(p, '/');
  if p = '' or p like '%..%' then raise exception 'المسار غلط. جرّب تاني من التطبيق.' using errcode = 'P0001'; end if;
  arr := string_to_array(p, '.');
  ext := lower(arr[array_length(arr,1)]);
  if ext not in ('jpg','jpeg','png','webp') then
    raise exception 'الصيغة مش مسموحة. jpg أو png أو webp بس.' using errcode = 'P0001';
  end if;

  select * into o from storage.objects where bucket_id = 'svc-catalog-images' and name = p;
  if o.id is null then
    raise exception 'الملف % مش مرفوع لسه. ارفع الصورة الأول وبعدين اربطها.', p using errcode = 'P0001';
  end if;
  if coalesce(o.metadata->>'size','0')::bigint > 2097152 then
    raise exception 'الصورة أكبر من 2 ميجا. صغّرها وارفعها تاني.' using errcode = 'P0001';
  end if;
  return p;
end $function$

-- ##############################################################
-- svc_category(text,uuid)
-- قبل:
--  1. القسم مش موجود
-- بعد:
--  1. القسم مش موجود. اختار قسم تاني.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_category(p_slug text, p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c public.svc_categories; res jsonb;
begin
  select * into c from public.svc_categories where slug = p_slug;
  if c.id is null then raise exception 'القسم مش موجود. اختار قسم تاني.' using errcode = 'P0001'; end if;
  select jsonb_build_object(
    'category', to_jsonb(c),
    'subcategories', coalesce((
      select jsonb_agg(jsonb_build_object('id', s.id, 'slug', s.slug, 'name_ar', s.name_ar,
        'status', s.status, 'services_count', (select count(*) from public.svc_services v where v.category_id = s.id and v.is_active))
        order by s.sort)
      from public.svc_categories s where s.parent_id = c.id and s.is_active), '[]'::jsonb),
    'services', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', v.id, 'slug', v.slug, 'name_ar', v.name_ar, 'category_id', v.category_id,
        'state', case
          when c.status = 'coming_soon' then 'soon'
          when not v.is_active then 'disabled'
          when coalesce(st.providers_area,0) > 0 then 'available'
          when v.needs_license and coalesce(st.providers_total,0) = 0 then 'needs_verified'
          when coalesce(st.providers_total,0) > 0 then 'other_areas'
          else 'no_provider' end,
        'providers_area', coalesce(st.providers_area,0),
        'providers_total', coalesce(st.providers_total,0)
      ) order by v.sort)
      from public.svc_services v
      left join public.svc_service_stats(p_village) st on st.service_id = v.id
      where (v.category_id = c.id
             or v.category_id in (select s2.id from public.svc_categories s2 where s2.parent_id = c.id))
        and v.is_active), '[]'::jsonb)
  ) into res;
  return res;
end $function$

-- ##############################################################
-- svc_category_guard()
-- قبل:
--  1. القسم مينفعش يكون أب لنفسه
--  2. أقصى عمق لشجرة الأقسام 3 مستويات (رئيسي ← فرعي ← فرعي)
--  3. فيه دوران في شجرة الأقسام
-- بعد:
--  1. القسم مينفعش يبقى أب لنفسه. اختار قسم تاني.
--  2. أقصى عمق للأقسام 3 مستويات. حرّك القسم لمستوى أعلى.
--  3. فيه لفة في شجرة الأقسام. اختار قسم مش جوّه نفسه.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_category_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare lvl int := 1; p uuid;
begin
  if new.parent_id is not null and new.parent_id = new.id then
    raise exception 'القسم مينفعش يبقى أب لنفسه. اختار قسم تاني.' using errcode = 'P0001';
  end if;
  p := new.parent_id;
  while p is not null loop
    lvl := lvl + 1;
    if lvl > 3 then
      raise exception 'أقصى عمق للأقسام 3 مستويات. حرّك القسم لمستوى أعلى.' using errcode = 'P0001';
    end if;
    if p = new.id then
      raise exception 'فيه لفة في شجرة الأقسام. اختار قسم مش جوّه نفسه.' using errcode = 'P0001';
    end if;
    select parent_id into p from public.svc_categories where id = p;
  end loop;
  new.level := lvl;
  return new;
end $function$

-- ##############################################################
-- svc_cms_page(text)
-- قبل:
--  1. الصفحة مش موجودة
--  2. الصفحة مش منشورة
-- بعد:
--  1. الصفحة مش موجودة. ارجع للرئيسية.
--  2. الصفحة مش منشورة لسه.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_cms_page(p_slug text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pg public.svc_cms_pages;
begin
  select * into pg from public.svc_cms_pages where slug = p_slug;
  if pg.id is null then raise exception 'الصفحة مش موجودة. ارجع للرئيسية.' using errcode = 'P0001'; end if;
  if pg.status <> 'published' and not public.svc_is_admin() then raise exception 'الصفحة مش منشورة لسه.' using errcode = 'P0001'; end if;
  return jsonb_build_object('slug', pg.slug, 'title_ar', pg.title_ar, 'body', pg.body, 'updated_at', pg.updated_at);
end $function$

-- ##############################################################
-- svc_confirm_completion(uuid)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية
--  3. الطلب مش جاهز للتأكيد (الحالة: %)
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. الطلب مش جاهز للتأكيد (الحالة: %).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_confirm_completion(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; final numeric; coll numeric;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  if o.status not in ('provider_done','agreed','on_way','arrived','started') then
    raise exception 'الطلب مش جاهز للتأكيد (الحالة: %).', o.status using errcode = 'P0001';
  end if;
  final := coalesce(o.final_price, o.agreed_price);
  coll := coalesce(o.collected_amount, final);
  update public.svc_orders set status = 'completed', resident_confirmed_at = now(),
         final_price = final, collected_amount = coll, updated_at = now() where id = o.id;
  update public.svc_providers set completed_orders = completed_orders + 1, updated_at = now()
   where id = o.provider_id;
  if not exists (select 1 from public.svc_discipline_events d where d.order_id = o.id and d.event = 'late') then
    perform public.svc_discipline(o.provider_id, 'on_time', 1, o.id, 'وصول في الميعاد');
  end if;
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, uid, 'resident', 'تم تأكيد إتمام الخدمة بمبلغ محصّل ' || coll || ' ج.', 'system');
  perform public.svc_issue_receipt(o.id);
  perform public.svc_notify((select user_id from public.svc_providers where id = o.provider_id), 'order',
    'العميل أكد الإتمام', 'الطلب ' || o.code || ' خلص بمبلغ ' || coll || ' ج.', o.id);
  return jsonb_build_object('ok', true, 'final_price', final, 'collected_amount', coll,
    'receipt', (select to_jsonb(r) from public.svc_receipts r where r.order_id = o.id));
end $function$

-- ##############################################################
-- svc_conversation_send(uuid,text,text)
-- قبل:
--  1. المحادثة مش موجودة
--  2. مالكش صلاحية
--  3. الرسالة فاضية
--  4. مسار مرفق الرسالة لازم يبدأ بـ<user-id>/chat/<conversation-id>/ — مثال: %/chat/%/1.jpg
-- بعد:
--  1. المحادثة مش موجودة.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. اكتب رسالتك الأول.
--  4. مسار المرفق غلط (%/chat/%). ارفع الملف من التطبيق تاني.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_conversation_send(p_conversation uuid, p_body text, p_media_path text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c public.svc_conversations; pid uuid := public.svc_my_provider_id(); role text; mid uuid; chk jsonb; media text;
begin
  select * into c from public.svc_conversations where id = p_conversation;
  if c.id is null then raise exception 'المحادثة مش موجودة.' using errcode = 'P0001'; end if;
  if c.resident_id = auth.uid() then role := 'resident';
  elsif pid is not null and c.provider_id = pid then role := 'provider';
  elsif public.svc_is_admin() then role := 'admin';
  else raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001';
  end if;
  if coalesce(trim(p_body),'') = '' and p_media_path is null then raise exception 'اكتب رسالتك الأول.' using errcode = 'P0001'; end if;

  if p_media_path is not null then
    if btrim(p_media_path) not like (auth.uid()::text || '/chat/' || c.id::text || '/%') then
      raise exception 'مسار المرفق غلط (%/chat/%). ارفع الملف من التطبيق تاني.',
        auth.uid(), c.id using errcode = 'P0001';
    end if;
    chk := public.svc_storage_file_check('svc-chat-media', p_media_path, 10485760,
              array['image/jpeg','image/png','image/webp']);
    media := chk->>'path';
  end if;

  insert into svc_messages(order_id, conversation_id, sender_id, sender_role, body, kind, media_path)
  values (c.order_id, c.id, auth.uid(), role, coalesce(p_body,''),
          case when media is null then 'text' else 'photo' end, media)
  returning id into mid;
  update svc_conversations set last_message_at = now() where id = c.id;
  return jsonb_build_object('ok', true, 'message_id', mid);
end $function$

-- ##############################################################
-- svc_counter_offer(uuid,numeric,text)
-- قبل:
--  1. العرض مش موجود
--  2. مالكش صلاحية
--  3. الطلب مابقاش في مرحلة التفاوض
--  4. اكتب سعر صحيح
--  5. وصلت للحد الأقصى للتفاوض (%) في الطلب ده
-- بعد:
--  1. العرض مش موجود. حدّث الصفحة وشوف العروض.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. الطلب خلص مرحلة التفاوض.
--  4. اكتب سعر صحيح.
--  5. وصلت لأقصى عدد تفاوض في الطلب ده (%).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_counter_offer(p_quote uuid, p_price numeric, p_body text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); q public.svc_quotes; o public.svc_orders; s public.svc_settings; used int;
begin
  s := public.svc_setting();
  select * into q from public.svc_quotes where id = p_quote for update;
  if q.id is null then raise exception 'العرض مش موجود. حدّث الصفحة وشوف العروض.' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = q.order_id for update;
  if o.resident_id <> uid then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  if o.status not in ('sent','quoted') then raise exception 'الطلب خلص مرحلة التفاوض.' using errcode = 'P0001'; end if;
  if p_price is null or p_price <= 0 then raise exception 'اكتب سعر صحيح.' using errcode = 'P0001'; end if;
  select count(*) into used from public.svc_quote_events e
   where e.order_id = o.id and e.kind = 'counter' and e.actor = 'resident';
  if used >= s.max_counters then
    raise exception 'وصلت لأقصى عدد تفاوض في الطلب ده (%).', s.max_counters using errcode = 'P0001';
  end if;
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (o.id, q.id, 'resident', uid, 'counter', p_price, p_body);
  update public.svc_quotes set status = 'countered', updated_at = now() where id = q.id;
  perform public.svc_notify((select user_id from public.svc_providers where id = q.provider_id), 'order',
    'عرض مقابل من العميل', 'العميل اقترح ' || p_price || ' ج على الطلب ' || o.code, o.id);
  return jsonb_build_object('ok', true, 'counters_used', used + 1, 'max', s.max_counters);
end $function$

-- ##############################################################
-- svc_device_token_delete(text)
-- قبل:
--  1. لازم تسجل دخول
--  2. التوكن مش موجود على الحساب ده
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. الإشعارات مش متسجّلة على الحساب ده. فعّلها من الإعدادات.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_device_token_delete(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare n int;
begin
  if auth.uid() is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode='P0001'; end if;
  update public.svc_device_tokens set is_active = false
   where token = p_token and user_id = auth.uid();
  get diagnostics n = row_count;
  if n = 0 then raise exception 'الإشعارات مش متسجّلة على الحساب ده. فعّلها من الإعدادات.' using errcode='P0001'; end if;
  return jsonb_build_object('ok', true, 'deactivated', n);
end $function$

-- ##############################################################
-- svc_device_token_save(text,text)
-- قبل:
--  1. لازم تسجل دخول
--  2. التوكن مطلوب
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. الإشعارات مش متسجّلة. فعّلها من الإعدادات.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_device_token_save(p_token text, p_platform text DEFAULT 'android'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if auth.uid() is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode='P0001'; end if;
  if coalesce(btrim(p_token),'') = '' then raise exception 'الإشعارات مش متسجّلة. فعّلها من الإعدادات.' using errcode='P0001'; end if;
  insert into public.svc_device_tokens(user_id, token, platform, is_active)
  values (auth.uid(), p_token, coalesce(p_platform,'android'), true)
  on conflict (token) do update
    set user_id = excluded.user_id, last_seen_at = now(), platform = excluded.platform, is_active = true;
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_ensure_profile(text,text)
-- قبل:
--  1. لازم تسجل دخول
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_ensure_profile(p_name text DEFAULT NULL::text, p_phone text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  uid uuid := auth.uid();
  p public.svc_profiles;
  v_auto boolean;
  v_code text;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;

  select coalesce(s.auto_approve_signups, true) into v_auto from public.svc_settings s where s.id = 1;
  v_auto := coalesce(v_auto, true);

  insert into public.svc_profiles(user_id, full_name, phone, account_status, verified_at, verification_method)
  values (uid, coalesce(p_name,''), p_phone,
          case when v_auto then 'active' else 'pending' end,
          case when v_auto then now() else null end,
          case when v_auto then 'auto' else null end)
  on conflict (user_id) do update
    set full_name = case when coalesce(p_name,'') <> '' then p_name else public.svc_profiles.full_name end,
        phone = coalesce(p_phone, public.svc_profiles.phone),
        updated_at = now();

  select * into p from public.svc_profiles where user_id = uid;

  -- حساب لسه مش مفعّل: كود 6 أرقام صالح 15 دقيقة، لو مفيش كود ساري
  if p.account_status <> 'active' then
    if not exists (select 1 from public.svc_account_verifications v
                    where v.user_id = uid and v.expires_at > now()) then
      v_code := lpad((floor(random() * 1000000))::int::text, 6, '0');
      insert into public.svc_account_verifications(user_id, code, expires_at, attempts, created_at, created_by)
      values (uid, v_code, now() + interval '15 minutes', 0, now(), uid)
      on conflict (user_id) do update
        set code = excluded.code, expires_at = excluded.expires_at,
            attempts = 0, created_at = now(), created_by = excluded.created_by;
    end if;
  end if;

  -- الكود عمره ما بيرجع لصاحب الحساب
  return to_jsonb(p) - 'verify_code' - 'verify_attempts' - 'verify_code_expires_at';
end $function$

-- ##############################################################
-- svc_favorite_toggle(uuid)
-- قبل:
--  1. لازم تسجل دخول
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_favorite_toggle(p_provider uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); has boolean;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  select exists(select 1 from public.svc_favorites f where f.resident_id = uid and f.provider_id = p_provider) into has;
  if has then
    delete from public.svc_favorites f where f.resident_id = uid and f.provider_id = p_provider;
    return false;
  else
    insert into public.svc_favorites(resident_id, provider_id) values (uid, p_provider) on conflict do nothing;
    return true;
  end if;
end $function$

-- ##############################################################
-- svc_fin_block_delete()
-- قبل:
--  1. حذف السجلات المالية ممنوع (%). التصحيح بقيد عكسي.
-- بعد:
--  1. حذف السجلات المالية ممنوع (%). صحّح بقيد عكسي.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_fin_block_delete()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if coalesce(current_setting('app.fin_test_cleanup', true), '') = 'on' then return old; end if;
  raise exception 'حذف السجلات المالية ممنوع (%). صحّح بقيد عكسي.', tg_table_name using errcode='P0001';
end $function$

-- ##############################################################
-- svc_fin_block_mutation()
-- قبل:
--  1. السجل المالي مقفول: مفيش تعديل ولا حذف (%). التصحيح بقيد عكسي مسجّل.
-- بعد:
--  1. السجل المالي مقفول (%). صحّح بقيد عكسي.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_fin_block_mutation()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  raise exception 'السجل المالي مقفول (%). صحّح بقيد عكسي.', tg_table_name
    using errcode = 'P0001';
end $function$

-- ##############################################################
-- svc_fin_record(uuid,text)
-- قبل:
--  1. الطلب مش موجود
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_fin_record(p_order uuid, p_reason text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; last public.svc_order_financials; r public.svc_commission_rules;
        disc numeric; trv numeric; mat numeric; tx numeric; pf numeric; oth numeric; c jsonb; svc numeric; nid uuid;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode='P0001'; end if;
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
end $function$

-- ##############################################################
-- svc_heartbeat()
-- قبل:
--  1. لازم تسجل دخول
--  2. الملف الشخصي مش موجود
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. الملف الشخصي مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_heartbeat()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  uid uuid := auth.uid();
  ts timestamptz;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  -- مفيش كتابة أكتر من مرة كل ٣٠ ثانية لنفس المستخدم
  update public.svc_profiles
     set last_seen = now()
   where user_id = uid
     and (last_seen is null or last_seen < now() - interval '30 seconds')
  returning last_seen into ts;
  if ts is null then
    select last_seen into ts from public.svc_profiles where user_id = uid;
  end if;
  if ts is null then raise exception 'الملف الشخصي مش موجود.' using errcode = 'P0001'; end if;
  return jsonb_build_object('ok', true, 'last_seen', ts);
end $function$

-- ##############################################################
-- svc_ledger_immutable()
-- قبل:
--  1. السجل المالي مقفول: التعديل أو الحذف ممنوع (سجّل قيد عكسي بدل التعديل)
-- بعد:
--  1. السجل المالي مقفول. سجّل قيد عكسي بدل التعديل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_ledger_immutable()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  raise exception 'السجل المالي مقفول. سجّل قيد عكسي بدل التعديل.' using errcode = 'P0001';
end $function$

-- ##############################################################
-- svc_lifecycle_state(uuid)
-- قبل:
--  1. مالكش صلاحية
-- بعد:
--  1. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_lifecycle_state(p_order uuid)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; ms text;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then return null; end if;
  if not (o.resident_id = auth.uid() or o.provider_id = public.svc_my_provider_id() or public.svc_is_admin()) then
    raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode='P0001';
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
end $function$

-- ##############################################################
-- svc_local_post_get(uuid)
-- قبل:
--  1. الخبر مش موجود
--  2. المحتوى مش منشور
--  3. اختار منطقتك الأول عشان تشوف الأخبار
--  4. الخبر ده مش في منطقتك
-- بعد:
--  1. الخبر مش موجود. ارجع للأخبار.
--  2. المحتوى مش منشور لسه.
--  3. اختار منطقتك الأول عشان تشوف الأخبار.
--  4. الخبر ده مش في منطقتك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_local_post_get(p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  p public.svc_local_posts;
  me public.svc_profiles;
  v_area uuid;
  v_villages uuid[];
  v_gov uuid;
  v_ok boolean := false;
begin
  select * into p from public.svc_local_posts where id = p_id;
  if p.id is null then raise exception 'الخبر مش موجود. ارجع للأخبار.' using errcode = 'P0001'; end if;
  if p.status <> 'published' and not public.svc_is_admin() then raise exception 'المحتوى مش منشور لسه.' using errcode = 'P0001'; end if;

  if public.svc_is_admin() then
    v_ok := true;
  else
    select * into me from public.svc_profiles where user_id = auth.uid();
    v_area := coalesce(me.area_id, public.svc_scope_area(null));
    if v_area is null then
      raise exception 'اختار منطقتك الأول عشان تشوف الأخبار.' using errcode = 'P0001';
    end if;
    v_villages := coalesce(public.svc_scope_villages(null), '{}'::uuid[]);
    v_gov := coalesce(me.governorate_id, (select x.governorate_id from public.svc_areas x where x.id = v_area));
    v_ok := (p.area_id = v_area
             or p.village_id = any(v_villages)
             or (p.audience_scope = 'governorate' and p.governorate_id = v_gov)
             or p.audience_scope = 'country');
    if not v_ok then
      raise exception 'الخبر ده مش في منطقتك.' using errcode = 'P0001';
    end if;
  end if;

  update public.svc_local_posts set views = views + 1 where id = p.id;
  return jsonb_build_object('post', to_jsonb(p),
    'comments', case when p.comments_enabled then coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'body', c.body,
        'created_at', c.created_at, 'user_name', pf.full_name) order by c.created_at)
      from public.svc_post_comments c left join public.svc_profiles pf on pf.user_id = c.user_id
      where c.post_id = p.id and c.status = 'visible'), '[]'::jsonb) else '[]'::jsonb end);
end $function$

-- ##############################################################
-- svc_me()
-- قبل:
--  1. لازم تسجل دخول
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_me()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); p public.svc_profiles; pr public.svc_providers; s public.svc_settings;
        unread int; perms jsonb;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  select * into p from public.svc_profiles where user_id = uid;
  select * into pr from public.svc_providers where user_id = uid;
  s := public.svc_setting();
  select count(*) into unread from public.svc_notifications where user_id = uid and read_at is null;
  select coalesce(jsonb_agg(code order by code), '[]'::jsonb) into perms
    from public.svc_permissions where public.svc_has_permission(code);
  return jsonb_build_object(
    'profile', to_jsonb(p),
    'provider', case when pr.id is null then null else to_jsonb(pr) end,
    'is_admin', public.svc_is_admin(),
    'admin_level', public.svc_admin_level(),
    'permissions', perms,
    'unread_notifications', unread,
    'settings', jsonb_build_object(
      'provider_response_min', s.provider_response_min, 'max_quote_targets', s.max_quote_targets,
      'max_counters', s.max_counters, 'support_phone', s.support_phone)
  );
end $function$

-- ##############################################################
-- svc_mkt_inquiry_send(uuid,text,text)
-- قبل:
--  1. لازم تسجل دخول
--  2. نص الاستفسار مطلوب
--  3. الإعلان مش متاح
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. اكتب نص الاستفسار.
--  3. الإعلان مش متاح دلوقتي.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_mkt_inquiry_send(p_listing uuid, p_body text, p_contact_phone text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); iid uuid; l public.svc_mkt_listings;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  if coalesce(btrim(p_body), '') = '' then raise exception 'اكتب نص الاستفسار.' using errcode = 'P0001'; end if;
  select * into l from public.svc_mkt_listings where id = p_listing;
  if l.id is null or l.status <> 'published' then raise exception 'الإعلان مش متاح دلوقتي.' using errcode = 'P0001'; end if;
  insert into public.svc_mkt_inquiries(listing_id, buyer_id, body, contact_phone)
  values (l.id, uid, p_body, p_contact_phone) returning id into iid;
  perform public.svc_notify((select s.user_id from public.svc_mkt_sellers s where s.id = l.seller_id),
    'marketplace', 'استفسار جديد على إعلانك', left(p_body, 120), null);
  return jsonb_build_object('ok', true, 'inquiry_id', iid);
end $function$

-- ##############################################################
-- svc_mkt_listing_get(uuid)
-- قبل:
--  1. الإعلان مش موجود
--  2. الإعلان مش متاح
-- بعد:
--  1. الإعلان مش موجود. ارجع لإعلاناتك.
--  2. الإعلان مش متاح دلوقتي.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_mkt_listing_get(p_listing uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare l public.svc_mkt_listings;
begin
  select * into l from public.svc_mkt_listings where id = p_listing;
  if l.id is null then raise exception 'الإعلان مش موجود. ارجع لإعلاناتك.' using errcode = 'P0001'; end if;
  if l.status <> 'published' and not public.svc_is_admin()
     and not exists (select 1 from public.svc_mkt_sellers s where s.id = l.seller_id and s.user_id = auth.uid()) then
    raise exception 'الإعلان مش متاح دلوقتي.' using errcode = 'P0001';
  end if;
  update public.svc_mkt_listings set views = views + 1 where id = l.id;
  return jsonb_build_object('listing', to_jsonb(l),
    'seller', (select jsonb_build_object('id', s.id, 'display_name', s.display_name, 'village_id', s.village_id)
                 from public.svc_mkt_sellers s where s.id = l.seller_id),
    'images', coalesce((select jsonb_agg(jsonb_build_object('path', i.path, 'sort', i.sort) order by i.sort)
                          from public.svc_mkt_listing_images i where i.listing_id = l.id), '[]'::jsonb));
end $function$

-- ##############################################################
-- svc_mkt_listing_publish(uuid)
-- قبل:
--  1. لازم تسجل دخول
--  2. الإعلان مش موجود
--  3. مالكش صلاحية
--  4. حساب البائع لسه مش مفعّل
--  5. السعر مطلوب للنشر
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. الإعلان مش موجود. ارجع لإعلاناتك.
--  3. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  4. حساب البائع لسه مش مفعّل.
--  5. اكتب السعر قبل النشر.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_mkt_listing_publish(p_listing uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); l public.svc_mkt_listings; s public.svc_mkt_sellers;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  select * into l from public.svc_mkt_listings where id = p_listing for update;
  if l.id is null then raise exception 'الإعلان مش موجود. ارجع لإعلاناتك.' using errcode = 'P0001'; end if;
  select * into s from public.svc_mkt_sellers where id = l.seller_id;
  if s.user_id <> uid and not public.svc_is_admin() then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  if s.status <> 'active' and not public.svc_is_admin() then
    raise exception 'حساب البائع لسه مش مفعّل.' using errcode = 'P0001';
  end if;
  if l.price is null or l.price <= 0 then raise exception 'اكتب السعر قبل النشر.' using errcode = 'P0001'; end if;
  update public.svc_mkt_listings set status = 'published', publish_at = now(),
         expires_at = coalesce(expires_at, now() + interval '30 days'), updated_at = now()
   where id = l.id;
  return jsonb_build_object('ok', true, 'id', l.id, 'status', 'published');
end $function$

-- ##############################################################
-- svc_mkt_listing_save(jsonb)
-- قبل:
--  1. لازم تسجل دخول
--  2. سجّل كبائع الأول
--  3. عنوان الإعلان مطلوب
--  4. الإعلان مش موجود
--  5. مالكش صلاحية
--  6. الإعلان مقفول (%)
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. سجّل كبائع الأول.
--  3. اكتب عنوان الإعلان.
--  4. الإعلان مش موجود. ارجع لإعلاناتك.
--  5. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  6. الإعلان مقفول (%).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_mkt_listing_save(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); s public.svc_mkt_sellers; lid uuid; old public.svc_mkt_listings;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  select * into s from public.svc_mkt_sellers where user_id = uid;
  if s.id is null then raise exception 'سجّل كبائع الأول.' using errcode = 'P0001'; end if;
  if coalesce(btrim(p->>'title'), '') = '' then raise exception 'اكتب عنوان الإعلان.' using errcode = 'P0001'; end if;
  if (p->>'id') is null or p->>'id' = '' then
    insert into public.svc_mkt_listings(seller_id, category_id, title, description, price, price_unit, quantity,
        condition, village_id, status)
    values (s.id, (p->>'category_id')::uuid, p->>'title', p->>'description',
            nullif(p->>'price','')::numeric, p->>'price_unit', nullif(p->>'quantity','')::numeric,
            coalesce(p->>'condition','used'), nullif(p->>'village_id','')::uuid, 'draft')
    returning id into lid;
  else
    lid := (p->>'id')::uuid;
    select * into old from public.svc_mkt_listings where id = lid for update;
    if old.id is null then raise exception 'الإعلان مش موجود. ارجع لإعلاناتك.' using errcode = 'P0001'; end if;
    if old.seller_id <> s.id and not public.svc_is_admin() then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
    if old.status in ('sold','expired') then raise exception 'الإعلان مقفول (%).', old.status using errcode = 'P0001'; end if;
    update public.svc_mkt_listings set
      category_id = coalesce(nullif(p->>'category_id','')::uuid, category_id),
      title = coalesce(p->>'title', title), description = coalesce(p->>'description', description),
      price = coalesce(nullif(p->>'price','')::numeric, price),
      price_unit = coalesce(p->>'price_unit', price_unit),
      quantity = coalesce(nullif(p->>'quantity','')::numeric, quantity),
      condition = coalesce(p->>'condition', condition),
      village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
      status = case when status = 'published' then 'pending_review' else status end,
      updated_at = now()
     where id = lid;
  end if;
  return jsonb_build_object('ok', true, 'id', lid, 'status', (select status from public.svc_mkt_listings where id = lid));
end $function$

-- ##############################################################
-- svc_mkt_report(uuid,text,text)
-- قبل:
--  1. لازم تسجل دخول
--  2. سبب بلاغ غير معروف
--  3. الإعلان مش موجود
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. سبب البلاغ مش معروف. اختار سبب من القايمة.
--  3. الإعلان مش موجود. ارجع لإعلاناتك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_mkt_report(p_listing uuid, p_reason_code text, p_body text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); rid uuid;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  if p_reason_code not in ('fake','abuse','spam','wrong_info','price','prohibited','other') then
    raise exception 'سبب البلاغ مش معروف. اختار سبب من القايمة.' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.svc_mkt_listings where id = p_listing) then
    raise exception 'الإعلان مش موجود. ارجع لإعلاناتك.' using errcode = 'P0001';
  end if;
  insert into public.svc_mkt_reports(listing_id, reporter_id, reason_code, body)
  values (p_listing, uid, p_reason_code, p_body) returning id into rid;
  return jsonb_build_object('ok', true, 'report_id', rid);
end $function$

-- ##############################################################
-- svc_mkt_seller_upsert(text,text,uuid)
-- قبل:
--  1. لازم تسجل دخول
--  2. اسم البائع مطلوب
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. اكتب اسم البائع.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_mkt_seller_upsert(p_display_name text, p_phone text DEFAULT NULL::text, p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); s public.svc_mkt_sellers;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  if coalesce(btrim(p_display_name), '') = '' then raise exception 'اكتب اسم البائع.' using errcode = 'P0001'; end if;
  select * into s from public.svc_mkt_sellers where user_id = uid;
  if s.id is null then
    insert into public.svc_mkt_sellers(user_id, display_name, phone, village_id, status)
    values (uid, p_display_name, p_phone, p_village, 'pending') returning * into s;
  else
    update public.svc_mkt_sellers set display_name = p_display_name,
           phone = coalesce(p_phone, phone), village_id = coalesce(p_village, village_id), updated_at = now()
     where id = s.id returning * into s;
  end if;
  return jsonb_build_object('ok', true, 'seller_id', s.id, 'status', s.status);
end $function$

-- ##############################################################
-- svc_money_transition(uuid,text,text,text)
-- قبل:
--  1. الطلب مش موجود
--  2. مالكش صلاحية على الطلب
--  3. انتقال مالي غير مسموح: % ← % للدور %
--  4. التسوية مش ممكنة قبل ما العميل يأكد إتمام الطلب (الحالة: %)
--  5. تسجيل الكاش بعد ما المزوّد يعلّم «خلصت» بس (الحالة: %)
--  6. الانتقال ده للنظام أو الإدارة بس
-- بعد:
--  1. الطلب مش موجود. ارجع لقايمة الطلبات.
--  2. الطلب ده مش بتاعك.
--  3. (زي ما هو)
--  4. التسوية بتبدأ بعد ما العميل يأكد الإتمام (الحالة: %).
--  5. الكاش بيتسجل بعد ما المزوّد يعلّم «خلصت» (الحالة: %).
--  6. الانتقال ده للنظام أو الإدارة بس.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_money_transition(p_order uuid, p_to text, p_note text DEFAULT NULL::text, p_method text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; m public.svc_order_money; role text;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode='P0001'; end if;
  role := public.svc_actor_role_for(p_order);
  if role = 'none' then raise exception 'الطلب ده مش بتاعك.' using errcode='P0001'; end if;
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
    raise exception 'التسوية بتبدأ بعد ما العميل يأكد الإتمام (الحالة: %).', o.status using errcode='P0001';
  end if;
  if p_to = 'cash_recorded' and o.status not in ('provider_done','completed') then
    raise exception 'الكاش بيتسجل بعد ما المزوّد يعلّم «خلصت» (الحالة: %).', o.status using errcode='P0001';
  end if;
  if p_to in ('paid','settled','refunded','partially_refunded') and role in ('provider','resident') then
    raise exception 'الانتقال ده للنظام أو الإدارة بس.' using errcode='P0001';
  end if;
  perform set_config('app.money_ok', 'on', true);
  update public.svc_order_money set money_state = p_to, method = coalesce(p_method, method),
         updated_by = auth.uid(), updated_at = now() where order_id = p_order;
  perform set_config('app.money_ok', 'off', true);
  insert into public.svc_order_events(order_id, event_type, actor_id, actor_role, from_status, to_status, payload)
  values (p_order, 'money_state', auth.uid(), role, m.money_state, p_to, jsonb_build_object('note', p_note));
  return jsonb_build_object('ok', true, 'from', m.money_state, 'money_state', p_to, 'by_role', role);
end $function$

-- ##############################################################
-- svc_my_debt()
-- قبل:
--  1. مالكش ملف مزّود
-- بعد:
--  1. الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_my_debt()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); s public.svc_settings;
begin
  if pid is null then raise exception 'الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.' using errcode='P0001'; end if;
  select * into s from public.svc_settings where id = 1;
  return jsonb_build_object('debt', public.svc_provider_debt(pid), 'limit', s.debt_limit, 'enabled', s.debt_limit_enabled,
    'restricted', public.svc_provider_restricted(pid), 'policy', s.debt_policy_note,
    'effect', 'تقييد تقديم عروض جديدة بس، مش إيقاف حساب');
end $function$

-- ##############################################################
-- svc_my_reports(integer,integer)
-- قبل:
--  1. لازم تسجل دخول
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_my_reports(p_limit integer DEFAULT 30, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare res jsonb; lim int := greatest(1, least(100, coalesce(p_limit, 30))); off int := greatest(0, coalesce(p_offset, 0));
begin
  if auth.uid() is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  select coalesce(jsonb_agg(t order by t.created_at desc), '[]'::jsonb) into res from (
    select r.id, r.target_type, r.target_id, r.reason_code, r.body, r.status, r.action_note,
           r.created_at, r.handled_at,
           (select count(*) from public.svc_report_attachments a where a.report_id = r.id) as attachments
      from public.svc_reports r
     where r.reporter_id = auth.uid()
     order by r.created_at desc limit lim offset off) t;
  return jsonb_build_object('ok', true, 'reports', res);
end $function$

-- ##############################################################
-- svc_notifications_list(integer)
-- قبل:
--  1. لازم تسجل دخول
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_notifications_list(p_limit integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id',n.id,'kind',n.kind,'title',n.title,'body',n.body,
      'order_id',n.order_id,'read_at',n.read_at,'created_at',n.created_at) order by n.created_at desc)
    from (select * from public.svc_notifications where user_id = uid
           order by created_at desc limit greatest(1,least(200,p_limit))) n), '[]'::jsonb);
end $function$

-- ##############################################################
-- svc_notifications_read(uuid)
-- قبل:
--  1. لازم تسجل دخول
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_notifications_read(p_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  if p_id is null then
    update public.svc_notifications set read_at = now() where user_id = uid and read_at is null;
  else
    update public.svc_notifications set read_at = now() where id = p_id and user_id = uid;
  end if;
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_pay_tx_guard()
-- قبل:
--  1. عمليات الدفع مابتتمسحش
--  2. حالة عملية الدفع النهائية مابتتغيّرش (% ← %)
--  3. قيمة/طرف عملية الدفع مابتتعدلش
-- بعد:
--  1. عمليات الدفع مابتتمسحش. اعمل قيد عكسي.
--  2. حالة العملية النهائية مابتتغيّرش (% ← %).
--  3. قيمة العملية وطرفها مابتتعدلوش.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_pay_tx_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if tg_op = 'DELETE' then raise exception 'عمليات الدفع مابتتمسحش. اعمل قيد عكسي.' using errcode='P0001'; end if;
  if old.status <> 'pending' and new.status is distinct from old.status and not (old.status = 'succeeded' and new.status = 'reversed') then
    raise exception 'حالة العملية النهائية مابتتغيّرش (% ← %).', old.status, new.status using errcode='P0001';
  end if;
  if (new.amount, new.order_id, new.method, new.purpose, new.idempotency_key, new.is_simulated)
     is distinct from (old.amount, old.order_id, old.method, old.purpose, old.idempotency_key, old.is_simulated) then
    raise exception 'قيمة العملية وطرفها مابتتعدلوش.' using errcode='P0001';
  end if;
  new.updated_at := now();
  return new;
end $function$

-- ##############################################################
-- svc_peer_presence(uuid)
-- قبل:
--  1. لازم تسجل دخول
--  2. حدّد المستخدم
--  3. المستخدم مش موجود
--  4. مالكش صلاحية تشوف حالة الشخص ده — مفيش طلب مشترك بينكم
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. حدّد المستخدم الأول.
--  3. المستخدم مش موجود.
--  4. مش من حقك تشوف حالة الشخص ده. مفيش طلب مشترك بينكم.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_peer_presence(p_other uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  uid uuid := auth.uid();
  ts timestamptz;
  shared boolean;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  if p_other is null then raise exception 'حدّد المستخدم الأول.' using errcode = 'P0001'; end if;

  if p_other <> uid then
    if not exists (select 1 from public.svc_profiles where user_id = p_other) then
      raise exception 'المستخدم مش موجود.' using errcode = 'P0001';
    end if;
    select exists (
      select 1
        from public.svc_orders o
        join public.svc_providers p on p.id = o.provider_id
       where o.status in ('sent','quoted','agreed','on_way','arrived','started','provider_done','disputed')
         and ((o.resident_id = uid and p.user_id = p_other)
           or (o.resident_id = p_other and p.user_id = uid))
    ) into shared;
    if not coalesce(shared, false) then
      raise exception 'مش من حقك تشوف حالة الشخص ده. مفيش طلب مشترك بينكم.' using errcode = 'P0001';
    end if;
  end if;

  select last_seen into ts from public.svc_profiles where user_id = p_other;
  return jsonb_build_object(
    'ok', true,
    'user_id', p_other,
    'last_seen', ts,
    'is_online', coalesce(ts > now() - interval '2 minutes', false)
  );
end $function$

-- ##############################################################
-- svc_post_comment_add(uuid,text)
-- قبل:
--  1. الخبر مش موجود
--  2. التعليقات مقفولة على المحتوى ده
--  3. التعليق فاضي
-- بعد:
--  1. الخبر مش موجود. ارجع للأخبار.
--  2. التعليقات مقفولة على المحتوى ده.
--  3. اكتب تعليقك الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_post_comment_add(p_post uuid, p_body text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p svc_local_posts; cid uuid;
begin
  select * into p from svc_local_posts where id = p_post;
  if p.id is null then raise exception 'الخبر مش موجود. ارجع للأخبار.' using errcode = 'P0001'; end if;
  if not p.comments_enabled then raise exception 'التعليقات مقفولة على المحتوى ده.' using errcode = 'P0001'; end if;
  if coalesce(trim(p_body),'') = '' then raise exception 'اكتب تعليقك الأول.' using errcode = 'P0001'; end if;
  insert into svc_post_comments(post_id, user_id, body) values (p.id, auth.uid(), p_body) returning id into cid;
  return jsonb_build_object('ok', true, 'comment_id', cid);
end $function$

-- ##############################################################
-- svc_profile_set_home_area(uuid)
-- قبل:
--  1. لازم تسجل دخول
--  2. اختار المنطقة الأول
--  3. المنطقة مش موجودة
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. اختار منطقتك الأول.
--  3. المنطقة مش موجودة. اختار منطقة تانية.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_profile_set_home_area(p_area uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  uid uuid := auth.uid();
  v_area public.svc_areas;
  v_area_id uuid;
  v_village uuid;
begin
  if uid is null then
    raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001';
  end if;
  if p_area is null then
    raise exception 'اختار منطقتك الأول.' using errcode = 'P0001';
  end if;

  select a.id into v_area_id from public.svc_areas a where a.id = p_area;
  if v_area_id is null then
    -- ممكن تكون قرية/عزبة
    select x.area_id, x.id into v_area_id, v_village from public.svc_villages x where x.id = p_area;
    if v_area_id is null then
      raise exception 'المنطقة مش موجودة. اختار منطقة تانية.' using errcode = 'P0001';
    end if;
  end if;
  select * into v_area from public.svc_areas where id = v_area_id;

  insert into public.svc_profiles(user_id, area_id, village_id, governorate_id, updated_at)
  values (uid, v_area.id, v_village, v_area.governorate_id, now())
  on conflict (user_id) do update
     set area_id = excluded.area_id,
         village_id = coalesce(excluded.village_id, public.svc_profiles.village_id),
         governorate_id = excluded.governorate_id,
         updated_at = now();

  return jsonb_build_object(
    'ok', true,
    'home_area_id', v_area.id,
    'home_area_name', v_area.name_ar,
    'governorate_id', v_area.governorate_id,
    'village_id', v_village,
    'is_open', v_area.is_open);
end $function$

-- ##############################################################
-- svc_provider_categories_set(uuid[])
-- قبل:
--  1. مفيش ملف مزوّد
-- بعد:
--  1. الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_provider_categories_set(p_category_ids uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := svc_my_provider_id();
begin
  if pid is null then raise exception 'الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.' using errcode = 'P0001'; end if;
  delete from svc_provider_categories where provider_id = pid;
  insert into svc_provider_categories(provider_id, category_id)
  select pid, unnest(p_category_ids) on conflict do nothing;
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_provider_detail(uuid)
-- قبل:
--  1. اختار منطقتك الأول عشان تشوف المزوّدين
--  2. المزوّد ده مش شغال في منطقتك
--  3. المزّود مش موجود أو لسه مش موثّق
-- بعد:
--  1. اختار منطقتك الأول عشان تشوف المزوّدين.
--  2. المزوّد ده مش شغال في منطقتك.
--  3. المزوّد مش موجود أو لسه مش موثّق.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_provider_detail(p_provider uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  res jsonb;
  uid uuid := auth.uid();
  agreed boolean;
  v_area uuid := public.svc_scope_area(null);
begin
  if uid is not null and not public.svc_is_admin() then
    if v_area is null then
      raise exception 'اختار منطقتك الأول عشان تشوف المزوّدين.' using errcode = 'P0001';
    end if;
    if not public.svc_provider_in_area(p_provider, v_area) then
      raise exception 'المزوّد ده مش شغال في منطقتك.' using errcode = 'P0001';
    end if;
  end if;

  select exists (select 1 from public.svc_orders o
                  where o.resident_id = uid and o.provider_id = p_provider
                    and public.svc_contact_revealed(o.status)) into agreed;

  select jsonb_build_object(
    'provider', to_jsonb(pp),
    'services', coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'name',s.name_ar,'price_min',ps.price_min,'price_max',ps.price_max))
                 from public.svc_provider_services ps join public.svc_services s on s.id = ps.service_id
                 where ps.provider_id = pp.id and ps.is_active), '[]'::jsonb),
    'hours', coalesce((select jsonb_agg(jsonb_build_object('weekday',h.weekday,'from',h.from_time,'to',h.to_time,'is_off',h.is_off) order by h.weekday)
                 from public.svc_provider_hours h where h.provider_id = pp.id), '[]'::jsonb),
    'reviews', coalesce((select jsonb_agg(jsonb_build_object('id',r.id,'stars',r.stars,'tags',r.tags,'comment',r.comment,
                 'reply',r.provider_reply,'created_at',r.created_at,'resident',r.resident_name) order by r.created_at desc)
                 from public.svc_public_reviews r where r.provider_id = pp.id limit 10), '[]'::jsonb),
    'offers', coalesce((select jsonb_agg(jsonb_build_object('id',of.id,'title',of.title,'body',of.body,'type',of.discount_type,'value',of.value,'ends_at',of.ends_at))
                 from public.svc_offers of where of.provider_id = pp.id and of.is_active
                   and (of.ends_at is null or of.ends_at > now())), '[]'::jsonb),
    'phone', case when agreed then (select phone from public.svc_providers where id = p_provider) else null end,
    -- نطاق العمل: كل القرى اللي المزوّد شغال فيها + قريته الأساسية (من غير تكرار)
    'village_ids', coalesce((
        select jsonb_agg(x.id order by x.id) from (
          select pa.village_id as id from public.svc_provider_areas pa where pa.provider_id = pp.id
          union
          select pp.village_id where pp.village_id is not null
        ) x), '[]'::jsonb),
    'villages', coalesce((
        select jsonb_agg(jsonb_build_object('id', v.id, 'name_ar', v.name_ar, 'is_primary', (v.id = pp.village_id))
                         order by v.name_ar) from (
          select pa.village_id as id from public.svc_provider_areas pa where pa.provider_id = pp.id
          union
          select pp.village_id where pp.village_id is not null
        ) x join public.svc_villages v on v.id = x.id), '[]'::jsonb)
  ) into res
  from public.svc_public_providers pp where pp.id = p_provider;

  if res is null then raise exception 'المزوّد مش موجود أو لسه مش موثّق.' using errcode = 'P0001'; end if;
  return res;
end $function$

-- ##############################################################
-- svc_provider_doc_add(text,text)
-- قبل:
--  1. مالكش ملف مزّود
--  2. نوع المستند غير معروف
-- بعد:
--  1. الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.
--  2. نوع المستند مش معروف. اختار نوع من القايمة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_provider_doc_add(p_kind text, p_path text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); d public.svc_provider_docs;
begin
  if pid is null then raise exception 'الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.' using errcode = 'P0001'; end if;
  if p_kind not in ('id_front','id_back','selfie','reference','license') then
    raise exception 'نوع المستند مش معروف. اختار نوع من القايمة.' using errcode = 'P0001';
  end if;
  insert into public.svc_provider_docs(provider_id, kind, file_path) values (pid, p_kind, p_path) returning * into d;
  update public.svc_providers set verification_status = 'pending', updated_at = now()
   where id = pid and verification_status in ('draft','rejected');
  return to_jsonb(d);
end $function$

-- ##############################################################
-- svc_provider_doc_history_list(uuid,integer)
-- قبل:
--  1. المستند مش موجود
--  2. مالكش صلاحية
--  3. مفيش ملف مزوّد
-- بعد:
--  1. المستند مش موجود.
--  2. مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.
--  3. الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_provider_doc_history_list(p_doc uuid DEFAULT NULL::uuid, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid; ev jsonb; n int; lim int := least(greatest(coalesce(p_limit, 100), 1), 500);
begin
  if p_doc is not null then
    select d.provider_id into pid from public.svc_provider_docs d where d.id = p_doc;
    if pid is null then raise exception 'المستند مش موجود.' using errcode = 'P0001'; end if;
    if not public.svc_provider_doc_visible(pid) then raise exception 'مش مسموح لك بالإجراء ده. كلّم الدعم لو المفروض يبقى معاك.' using errcode = 'P0001'; end if;
  else
    pid := public.svc_my_provider_id();
    if pid is null then raise exception 'الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.' using errcode = 'P0001'; end if;
  end if;

  select count(*) into n from public.svc_provider_doc_history h
   where h.provider_id = pid and (p_doc is null or h.doc_id = p_doc);

  select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc), '[]'::jsonb) into ev
    from (select * from public.svc_provider_doc_history h
           where h.provider_id = pid and (p_doc is null or h.doc_id = p_doc)
           order by h.created_at desc limit lim) x;

  return jsonb_build_object('ok', true, 'count', n, 'events', ev);
end $function$

-- ##############################################################
-- svc_provider_portfolio_add(text,text)
-- قبل:
--  1. مفيش ملف مزوّد
--  2. مسار صورة الشغل لازم يبدأ بـ<user-id>/portfolio/ — مثال: %/portfolio/work1.webp
--  3. أقصى عدد صور شغل 12 صورة — امسح واحدة الأول
-- بعد:
--  1. الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.
--  2. مسار الصورة غلط (%/portfolio/). ارفعها من التطبيق تاني.
--  3. أقصى عدد صور شغل 12. امسح صورة الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_provider_portfolio_add(p_path text, p_caption text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); rid uuid; chk jsonb; n int;
begin
  if pid is null then raise exception 'الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.' using errcode = 'P0001'; end if;
  if btrim(coalesce(p_path,'')) not like (auth.uid()::text || '/portfolio/%') then
    raise exception 'مسار الصورة غلط (%/portfolio/). ارفعها من التطبيق تاني.', auth.uid()
      using errcode = 'P0001';
  end if;

  chk := public.svc_storage_file_check('svc-local-media', p_path, 10485760,
            array['image/jpeg','image/png','image/webp']);

  select count(*) into n from public.svc_provider_portfolio where provider_id = pid;
  if n >= 12 then raise exception 'أقصى عدد صور شغل 12. امسح صورة الأول.' using errcode = 'P0001'; end if;

  insert into svc_provider_portfolio(provider_id, file_path, caption)
  values (pid, chk->>'path', nullif(btrim(coalesce(p_caption,'')), ''))
  returning id into rid;

  return jsonb_build_object('ok', true, 'id', rid);
end $function$

-- ##############################################################
-- svc_provider_portfolio_attach(text,text)
-- قبل:
--  1. مفيش ملف مزوّد
--  2. مسار صورة الشغل لازم يبدأ بـ<user-id>/portfolio/ — مثال: %/portfolio/work1.webp
--  3. أقصى عدد صور شغل 12 صورة — امسح واحدة الأول
-- بعد:
--  1. الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.
--  2. مسار الصورة غلط (%/portfolio/). ارفعها من التطبيق تاني.
--  3. أقصى عدد صور شغل 12. امسح صورة الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_provider_portfolio_attach(p_path text, p_caption text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); p text := btrim(coalesce(p_path,'')); n int; rid uuid; chk jsonb;
begin
  if pid is null then raise exception 'الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.' using errcode = 'P0001'; end if;
  if p not like (auth.uid()::text || '/portfolio/%') then
    raise exception 'مسار الصورة غلط (%/portfolio/). ارفعها من التطبيق تاني.', auth.uid()
      using errcode = 'P0001';
  end if;

  chk := public.svc_storage_file_check('svc-local-media', p, 10485760,
            array['image/jpeg','image/png','image/webp']);

  select count(*) into n from public.svc_provider_portfolio where provider_id = pid;
  if n >= 12 then raise exception 'أقصى عدد صور شغل 12. امسح صورة الأول.' using errcode = 'P0001'; end if;

  insert into public.svc_provider_portfolio(provider_id, file_path, caption)
  values (pid, p, nullif(btrim(coalesce(p_caption,'')), ''))
  returning id into rid;

  return jsonb_build_object('ok', true, 'id', rid, 'path', p, 'count', n + 1, 'check', chk);
end $function$

-- ##############################################################
-- svc_provider_set_availability(jsonb,numeric,boolean)
-- قبل:
--  1. مالكش ملف مزّود
-- بعد:
--  1. الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_provider_set_availability(p_hours jsonb DEFAULT NULL::jsonb, p_travel_fee numeric DEFAULT NULL::numeric, p_available boolean DEFAULT NULL::boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); h jsonb;
begin
  if pid is null then raise exception 'الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.' using errcode = 'P0001'; end if;
  if p_hours is not null then
    delete from public.svc_provider_hours where provider_id = pid;
    for h in select * from jsonb_array_elements(p_hours) loop
      insert into public.svc_provider_hours(provider_id, weekday, from_time, to_time, is_off)
      values (pid, (h->>'weekday')::int, nullif(h->>'from','')::time, nullif(h->>'to','')::time,
              coalesce((h->>'is_off')::boolean, false))
      on conflict (provider_id, weekday) do update set from_time = excluded.from_time,
        to_time = excluded.to_time, is_off = excluded.is_off;
    end loop;
  end if;
  update public.svc_providers set travel_fee = coalesce(p_travel_fee, travel_fee),
         is_available = coalesce(p_available, is_available), updated_at = now() where id = pid;
  return (select to_jsonb(x) from public.svc_providers x where id = pid);
end $function$

-- ##############################################################
-- svc_provider_status(uuid,text,numeric,numeric,text)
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
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_provider_status(p_order uuid, p_status text, p_final numeric DEFAULT NULL::numeric, p_collected numeric DEFAULT NULL::numeric, p_method text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); o public.svc_orders; coll numeric; meth text;
begin
  if pid is null then raise exception 'الحساب ده مش مسجّل كمزوّد. كمّل بيانات المزوّد الأول.' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.provider_id <> pid then raise exception 'الطلب ده مش بتاعك. افتح طلباتك.' using errcode = 'P0001'; end if;
  if p_status = 'provider_done' then
    if o.status not in ('agreed','on_way','arrived','started') then
      raise exception 'الطلب مش في مرحلة التنفيذ لسه.' using errcode = 'P0001';
    end if;
    if p_final is null or p_final <= 0 then raise exception 'اكتب السعر النهائي.' using errcode = 'P0001'; end if;
    coll := coalesce(p_collected, p_final);
    if coll <= 0 then raise exception 'اكتب المبلغ اللي حصّلته.' using errcode = 'P0001'; end if;
    meth := public.svc_collection_method_ok(coalesce(p_method, 'cash'));
    update public.svc_orders set status = 'provider_done', final_price = p_final,
           collected_amount = coll, collection_method = meth,
           collected_at = now(), collected_by = auth.uid(),
           provider_confirmed_at = now(),
           increase_requested = case when p_final > coalesce(agreed_price,0) then p_final else null end,
           updated_at = now() where id = o.id;
    insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
    values (o.id, auth.uid(), 'provider',
      'المزّود أكد إن الشغل خلص. السعر النهائي ' || p_final || ' ج. والمبلغ اللي حصّله ' || coll || ' ج.', 'system');
    perform public.svc_notify(o.resident_id, 'order', 'المزوّد خلص الشغل',
      'أكد إتمام الطلب ' || o.code || '. المبلغ المحصّل ' || coll || ' ج — راجعه وأكد أو اعترض.', o.id);
  elsif p_status in ('on_way','arrived','started') then
    if o.status not in ('agreed','on_way','arrived','started') then
      raise exception 'الطلب مش في مرحلة التنفيذ لسه.' using errcode = 'P0001';
    end if;
    update public.svc_orders set status = p_status, updated_at = now() where id = o.id;
    insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
    values (o.id, auth.uid(), 'provider',
      case p_status when 'on_way' then 'المزّود في الطريق إليك'
                    when 'arrived' then 'المزّود وصل'
                    else 'المزّود بدأ الشغل' end, 'system');
    perform public.svc_notify(o.resident_id, 'order', 'تحديث على طلبك',
      case p_status when 'on_way' then 'المزّود في الطريق' when 'arrived' then 'المزّود وصل'
                    else 'المزّود بدأ الشغل' end, o.id);
  else
    raise exception 'مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.' using errcode = 'P0001';
  end if;
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$

-- ##############################################################
-- svc_receivables_guard()
-- قبل:
--  1. المستحقات مابتتمسحش
--  2. قيمة المستحق مابتتعدلش
--  3. المستحق اتقفل خلاص
-- بعد:
--  1. المستحقات مابتتمسحش. اعمل قيد عكسي.
--  2. قيمة المستحق مابتتعدلش.
--  3. المستحق اتقفل خلاص.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_receivables_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if tg_op = 'DELETE' then raise exception 'المستحقات مابتتمسحش. اعمل قيد عكسي.' using errcode='P0001'; end if;
  if (new.provider_id, new.order_id, new.refund_id, new.amount, new.reason) is distinct from
     (old.provider_id, old.order_id, old.refund_id, old.amount, old.reason) then
    raise exception 'قيمة المستحق مابتتعدلش.' using errcode='P0001'; end if;
  if old.status <> 'open' and new.status is distinct from old.status then
    raise exception 'المستحق اتقفل خلاص.' using errcode='P0001'; end if;
  return new;
end $function$

-- ##############################################################
-- svc_refresh_fair_prices()
-- قبل:
--  1. للإدارة بس
-- بعد:
--  1. الإجراء ده للإدارة بس.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_refresh_fair_prices()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare n int;
begin
  if not (public.svc_is_admin() or auth.uid() is null) then
    raise exception 'الإجراء ده للإدارة بس.' using errcode = 'P0001';
  end if;
  delete from public.svc_fair_prices;
  insert into public.svc_fair_prices(service_id, area_id, p05, p50, p95, sample_count, updated_at)
  select o.service_id, v.area_id,
         round(percentile_cont(0.05) within group (order by o.final_price)::numeric, 2),
         round(percentile_cont(0.50) within group (order by o.final_price)::numeric, 2),
         round(percentile_cont(0.95) within group (order by o.final_price)::numeric, 2),
         count(*), now()
    from public.svc_orders o join public.svc_villages v on v.id = o.village_id
   where o.status = 'completed' and o.final_price is not null and o.created_at > now() - interval '90 days'
   group by 1,2 having count(*) >= 20;
  get diagnostics n = row_count;
  return n;
end $function$

-- ##############################################################
-- svc_register_provider(uuid,text,integer,text,uuid[],uuid[],text,text,numeric)
-- قبل:
--  1. لازم تسجل دخول
--  2. اعمل حساب الأول
--  3. سجّل رقم موبايلك في حسابك الأول (الحساب ده معمول بجوجل ومفيهوش رقم) وبعدين قدّم كمزوّد
--  4. القسم ده لسه قريبًا ومش بنسجل فيه مزّودين دلوقتي
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. اعمل حساب الأول.
--  3. سجّل رقم موبايلك في حسابك الأول، وبعدين قدّم كمزوّد.
--  4. القسم ده لسه مش بيسجّل مزوّدين. هنبلغك أول ما يفتح.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_register_provider(p_category uuid, p_headline text, p_years integer DEFAULT 0, p_bio text DEFAULT NULL::text, p_service_ids uuid[] DEFAULT '{}'::uuid[], p_village_ids uuid[] DEFAULT '{}'::uuid[], p_display_name text DEFAULT NULL::text, p_phone text DEFAULT NULL::text, p_travel_fee numeric DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); pid uuid; sids uuid[]; vids uuid[]; p public.svc_profiles;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  select * into p from public.svc_profiles where user_id = uid;
  if p.user_id is null then raise exception 'اعمل حساب الأول.' using errcode = 'P0001'; end if;
  if coalesce(nullif(btrim(coalesce(p_phone, '')), ''), nullif(btrim(coalesce(p.phone, '')), '')) is null then
    raise exception 'سجّل رقم موبايلك في حسابك الأول، وبعدين قدّم كمزوّد.' using errcode = 'P0001';
  end if;
  if (select status from public.svc_categories where id = p_category) is distinct from 'active' then
    raise exception 'القسم ده لسه مش بيسجّل مزوّدين. هنبلغك أول ما يفتح.' using errcode = 'P0001';
  end if;
  select id into pid from public.svc_providers where user_id = uid;
  if pid is null then
    insert into public.svc_providers(user_id, display_name, category_id, headline, bio, years_experience,
             phone, travel_fee, village_id, area_id, governorate_id, verification_status)
    values (uid, coalesce(nullif(p_display_name,''), p.full_name, 'مزّود'), p_category, p_headline, p_bio,
             coalesce(p_years,0), coalesce(p_phone, p.phone), coalesce(p_travel_fee,0),
             p.village_id, p.area_id, p.governorate_id, 'pending')
    returning id into pid;
  else
    update public.svc_providers
       set category_id = p_category, headline = p_headline, bio = p_bio,
           years_experience = coalesce(p_years, years_experience),
           display_name = coalesce(nullif(p_display_name,''), display_name),
           phone = coalesce(p_phone, phone), travel_fee = coalesce(p_travel_fee, travel_fee),
           verification_status = case when verification_status = 'approved' then 'approved' else 'pending' end,
           updated_at = now()
     where id = pid;
  end if;
  select coalesce(array_agg(x), '{}') into sids from unnest(coalesce(p_service_ids, '{}')) x
    where exists (select 1 from public.svc_services s where s.id = x);
  delete from public.svc_provider_services where provider_id = pid and p_service_ids is not null;
  insert into public.svc_provider_services(provider_id, service_id) select pid, x from unnest(sids) x on conflict do nothing;
  select coalesce(array_agg(x), '{}') into vids from unnest(coalesce(p_village_ids, '{}')) x
    where exists (select 1 from public.svc_villages v where v.id = x);
  if array_length(vids,1) is not null then
    insert into public.svc_provider_areas(provider_id, village_id) select pid, x from unnest(vids) x on conflict do nothing;
  end if;
  update public.svc_profiles set role = case when role = 'admin' then 'admin' else 'provider' end, updated_at = now()
   where user_id = uid;
  return (select to_jsonb(x) from public.svc_providers x where id = pid);
end $function$

-- ##############################################################
-- svc_report_attach(uuid,text[])
-- قبل:
--  1. البلاغ مش موجود
--  2. مالكش صلاحية على البلاغ ده
--  3. البلاغ مقفول (%) — مينفعش يتضاف له دليل
--  4. مفيش ملفات
--  5. أقصى عدد مرفقات للبلاغ 5 ملفات (عندك %)
--  6. مسار المرفق لازم يبدأ بـ<user-id>/reports/<report-id>/ — مثال: %/reports/%/1.jpg
-- بعد:
--  1. البلاغ مش موجود.
--  2. البلاغ ده مش بتاعك.
--  3. البلاغ مقفول (%). مينفعش يتضاف له دليل.
--  4. مفيش ملفات مرفوعة لسه. ارفع ملف.
--  5. أقصى عدد مرفقات للبلاغ 5 (عندك %). امسح واحد.
--  6. مسار المرفق غلط (%/reports/%). ارفع الملف من التطبيق تاني.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_report_attach(p_report uuid, p_paths text[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_reports; p text; chk jsonb; n int; out_paths jsonb := '[]'::jsonb; cnt int;
begin
  select * into r from public.svc_reports where id = p_report for update;
  if r.id is null then raise exception 'البلاغ مش موجود.' using errcode = 'P0001'; end if;
  if r.reporter_id <> auth.uid() and not public.svc_is_admin() then
    raise exception 'البلاغ ده مش بتاعك.' using errcode = 'P0001';
  end if;
  if r.status not in ('open','in_review','reviewing','escalated') then
    raise exception 'البلاغ مقفول (%). مينفعش يتضاف له دليل.', r.status using errcode = 'P0001';
  end if;
  if coalesce(array_length(p_paths, 1), 0) = 0 then raise exception 'مفيش ملفات مرفوعة لسه. ارفع ملف.' using errcode = 'P0001'; end if;

  select count(*) into cnt from public.svc_report_attachments where report_id = r.id;
  if cnt + array_length(p_paths, 1) > 5 then
    raise exception 'أقصى عدد مرفقات للبلاغ 5 (عندك %). امسح واحد.', cnt using errcode = 'P0001';
  end if;

  foreach p in array p_paths loop
    if btrim(p) not like (auth.uid()::text || '/reports/' || r.id::text || '/%') then
      raise exception 'مسار المرفق غلط (%/reports/%). ارفع الملف من التطبيق تاني.', auth.uid(), r.id
        using errcode = 'P0001';
    end if;
    chk := public.svc_storage_file_check('svc-report-attachments', p, 10485760,
              array['image/jpeg','image/png','image/webp','application/pdf']);
    insert into public.svc_report_attachments(report_id, uploader_id, file_path, mime_type, byte_size)
    values (r.id, auth.uid(), chk->>'path', chk->>'mimetype', (chk->>'size')::bigint);
    out_paths := out_paths || to_jsonb(chk->>'path');
  end loop;

  select count(*) into n from public.svc_report_attachments where report_id = r.id;
  perform public.svc_audit_write('report_attach', 'report', r.id::text, null,
                                 jsonb_build_object('count', array_length(p_paths, 1), 'total', n), null);
  return jsonb_build_object('ok', true, 'count', array_length(p_paths, 1), 'total', n, 'paths', out_paths);
end $function$

-- ##############################################################
-- svc_report_attachments_list(uuid)
-- قبل:
--  1. مالكش صلاحية على البلاغ ده
-- بعد:
--  1. البلاغ ده مش بتاعك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_report_attachments_list(p_report uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare att jsonb; n int;
begin
  if not public.svc_report_visible(p_report) then
    raise exception 'البلاغ ده مش بتاعك.' using errcode = 'P0001';
  end if;
  select count(*) into n from public.svc_report_attachments where report_id = p_report;
  select coalesce(jsonb_agg(to_jsonb(a) order by a.created_at), '[]'::jsonb) into att
    from public.svc_report_attachments a where a.report_id = p_report;
  return jsonb_build_object('ok', true, 'count', n, 'attachments', att);
end $function$

-- ##############################################################
-- svc_report_content(text,uuid,text,text)
-- قبل:
--  1. لازم تسجل دخول
--  2. نوع غير معروف
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. النوع مش معروف. اختار نوع من القايمة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_report_content(p_target_type text, p_target_id uuid, p_reason_code text, p_body text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare rid uuid; tst boolean;
begin
  if auth.uid() is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  if p_target_type not in ('provider','order','job','review','post','comment','user','message','job_listing') then
    raise exception 'النوع مش معروف. اختار نوع من القايمة.' using errcode = 'P0001';
  end if;
  select coalesce(p.is_test, false) into tst from public.svc_profiles p where p.user_id = auth.uid();
  insert into public.svc_reports(reporter_id, target_type, target_id, reason_code, body, is_test)
  values (auth.uid(), p_target_type, p_target_id, p_reason_code, p_body, coalesce(tst, false))
  returning id into rid;
  perform public.svc_audit_write('report_create', 'svc_reports', rid::text, null,
    jsonb_build_object('target_type', p_target_type, 'target_id', p_target_id, 'reason_code', p_reason_code, 'is_test', coalesce(tst,false)), null);
  return jsonb_build_object('ok', true, 'report_id', rid, 'is_test', coalesce(tst, false));
end $function$

-- ##############################################################
-- svc_require_active_account()
-- قبل:
--  1. لازم تسجل دخول
--  2. مفيش ملف حساب — كمّل التسجيل الأول
--  3. حسابك لسه مش مفعّل (%). فعّله بالكود اللي وصلك الأول.
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
--  2. مفيش ملف حساب لسه. كمّل التسجيل الأول.
--  3. حسابك مش مفعّل (%). فعّله بالكود اللي وصلك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_require_active_account()
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_status text;
begin
  if auth.uid() is null then
    raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001';
  end if;
  select p.account_status into v_status from public.svc_profiles p where p.user_id = auth.uid();
  if v_status is null then
    raise exception 'مفيش ملف حساب لسه. كمّل التسجيل الأول.' using errcode = 'P0001';
  end if;
  if v_status <> 'active' then
    raise exception 'حسابك مش مفعّل (%). فعّله بالكود اللي وصلك.', v_status using errcode = 'P0001';
  end if;
end $function$

-- ##############################################################
-- svc_require_admin()
-- قبل:
--  1. للإدارة بس
-- بعد:
--  1. الإجراء ده للإدارة بس.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_require_admin()
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if not public.svc_is_admin() then
    raise exception 'الإجراء ده للإدارة بس.' using errcode = 'P0001';
  end if;
end $function$

-- ##############################################################
-- svc_require_admin(text)
-- قبل:
--  1. للإدارة بس
--  2. مستوى الصلاحية مطلوب
--  3. مستوى صلاحية غير معروف: %
--  4. محتاج صلاحية «%» — مستواك «%»
-- بعد:
--  1. الإجراء ده للإدارة بس.
--  2. حدّد مستوى الصلاحية.
--  3. مستوى الصلاحية % مش معروف. اختار مستوى من القايمة.
--  4. الإجراء ده محتاج صلاحية «%». مستواك «%».
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_require_admin(p_min_level text)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_level text;
  v_ok    boolean := false;
begin
  v_level := public.svc_admin_level();
  if v_level is null then
    raise exception 'الإجراء ده للإدارة بس.' using errcode = 'P0001';
  end if;

  if p_min_level is null or btrim(p_min_level) = '' then
    raise exception 'حدّد مستوى الصلاحية.' using errcode = 'P0001';
  end if;

  if p_min_level = 'ops' then
    -- الأساسي: ops و finance و super
    v_ok := v_level in ('ops','finance','super');
  elsif p_min_level = 'finance' then
    v_ok := v_level in ('finance','super');
  elsif p_min_level = 'super' then
    v_ok := v_level = 'super';
  else
    raise exception 'مستوى الصلاحية % مش معروف. اختار مستوى من القايمة.', p_min_level using errcode = 'P0001';
  end if;

  if not v_ok then
    raise exception 'الإجراء ده محتاج صلاحية «%». مستواك «%».', p_min_level, v_level using errcode = 'P0001';
  end if;
end $function$

-- ##############################################################
-- svc_require_internal_or_admin()
-- قبل:
--  1. دالة داخلية — مش متاحة للحسابات العادية
-- بعد:
--  1. الإجراء ده داخلي. مش متاح للحسابات العادية.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_require_internal_or_admin()
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  -- مفيش مستخدم: كرون / service_role / SQL Editor / استدعاء داخلي
  if auth.uid() is null then
    return;
  end if;
  if public.svc_is_admin() then
    return;
  end if;
  raise exception 'الإجراء ده داخلي. مش متاح للحسابات العادية.' using errcode = 'P0001';
end $function$

-- ##############################################################
-- svc_require_permission(text)
-- قبل:
--  1. مش عندك صلاحية: %
-- بعد:
--  1. مش عندك صلاحية: %.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_require_permission(p_code text)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if not svc_has_permission(p_code) then
    raise exception 'مش عندك صلاحية: %.', p_code using errcode = 'P0001';
  end if;
end $function$

-- ##############################################################
-- svc_respond_counter(uuid,text,numeric,text)
-- قبل:
--  1. العرض مش موجود
--  2. مالكش صلاحية على العرض ده
--  3. الطلب مابقاش في مرحلة التفاوض
--  4. اكتب سعر صحيح
--  5. الإجراء غير معروف
-- بعد:
--  1. العرض مش موجود. حدّث الصفحة وشوف العروض.
--  2. العرض ده مش بتاعك.
--  3. الطلب خلص مرحلة التفاوض.
--  4. اكتب سعر صحيح.
--  5. الإجراء مش معروف. حدّث الصفحة وجرّب.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_respond_counter(p_quote uuid, p_action text, p_price numeric DEFAULT NULL::numeric, p_body text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); q public.svc_quotes; o public.svc_orders; newprice numeric;
begin
  select * into q from public.svc_quotes where id = p_quote for update;
  if q.id is null then raise exception 'العرض مش موجود. حدّث الصفحة وشوف العروض.' using errcode = 'P0001'; end if;
  if q.provider_id <> pid then raise exception 'العرض ده مش بتاعك.' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = q.order_id for update;
  if o.status not in ('sent','quoted') then raise exception 'الطلب خلص مرحلة التفاوض.' using errcode = 'P0001'; end if;
  if p_action = 'reject' then
    update public.svc_quotes set status = 'rejected', updated_at = now() where id = q.id;
    insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, body)
    values (o.id, q.id, 'provider', auth.uid(), 'reject', coalesce(p_body,'تم رفض العرض'));
    return jsonb_build_object('ok', true, 'status', 'rejected');
  elsif p_action = 'counter' then
    if p_price is null or p_price <= 0 then raise exception 'اكتب سعر صحيح.' using errcode = 'P0001'; end if;
    update public.svc_quotes set price = p_price, status = 'sent', updated_at = now() where id = q.id;
    insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
    values (o.id, q.id, 'provider', auth.uid(), 'offer', p_price, p_body);
    return jsonb_build_object('ok', true, 'status', 'sent', 'price', p_price);
  elsif p_action = 'accept' then
    newprice := coalesce((select price from public.svc_quote_events e
                           where e.order_id = o.id and e.kind = 'counter' and e.actor = 'resident'
                           order by e.created_at desc limit 1), q.price);
    update public.svc_quotes set price = newprice, updated_at = now() where id = q.id;
    return public.svc_agree(o.id, q.id, newprice);
  else
    raise exception 'الإجراء مش معروف. حدّث الصفحة وجرّب.' using errcode = 'P0001';
  end if;
end $function$

-- ##############################################################
-- svc_set_place(uuid,uuid,uuid)
-- قبل:
--  1. لازم تسجل دخول
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_set_place(p_governorate uuid DEFAULT NULL::uuid, p_area uuid DEFAULT NULL::uuid, p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  update public.svc_profiles
     set governorate_id = coalesce(p_governorate, governorate_id),
         area_id = coalesce(p_area, area_id),
         village_id = coalesce(p_village, village_id), updated_at = now()
   where user_id = uid;
  return (select to_jsonb(x) from public.svc_profiles x where user_id = uid);
end $function$

-- ##############################################################
-- svc_sports_tournament_get(uuid)
-- قبل:
--  1. البطولة مش موجودة
--  2. البطولة مش منشورة
-- بعد:
--  1. البطولة مش موجودة.
--  2. البطولة مش منشورة لسه.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_sports_tournament_get(p_tournament uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare t public.svc_sports_tournaments;
begin
  select * into t from public.svc_sports_tournaments where id = p_tournament;
  if t.id is null then raise exception 'البطولة مش موجودة.' using errcode = 'P0001'; end if;
  if t.status = 'draft' and not public.svc_is_admin() then raise exception 'البطولة مش منشورة لسه.' using errcode = 'P0001'; end if;
  return jsonb_build_object('tournament', to_jsonb(t), 'standings',
    coalesce((select jsonb_agg(jsonb_build_object('team_id', s.team_id, 'team', tm.name, 'played', s.played,
              'won', s.won, 'drawn', s.drawn, 'lost', s.lost, 'goals_for', s.goals_for,
              'goals_against', s.goals_against, 'points', s.points) order by s.points desc, (s.goals_for - s.goals_against) desc)
      from public.svc_sports_standings s join public.svc_sports_teams tm on tm.id = s.team_id
      where s.tournament_id = t.id), '[]'::jsonb));
end $function$

-- ##############################################################
-- svc_storage_file_check(text,text,bigint,text[])
-- قبل:
--  1. مسار الملف فاضي
--  2. مسار غير صالح
--  3. مسار الملف لازم يبدأ بـ<user-id>/ — مثال: %/portfolio/img1.webp
--  4. الملف % مش مرفوع في % — ارفع الملف الأول وبعدين اربطه
--  5. نوع الملف غير مسموح (%) — المسموح: %
--  6. حجم الملف أكبر من الحد (% بايت)
-- بعد:
--  1. مسار الملف فاضي.
--  2. المسار غلط. جرّب تاني من التطبيق.
--  3. مسار الملف غلط (%/). ارفع الملف من التطبيق.
--  4. الملف % مش مرفوع في %. ارفعه الأول وبعدين اربطه.
--  5. نوع الملف % مش مسموح. المسموح: %.
--  6. الملف أكبر من الحد (% بايت). صغّره.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_storage_file_check(p_bucket text, p_path text, p_max_bytes bigint, p_mimes text[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p text := btrim(coalesce(p_path,'')); o storage.objects; mt text; sz bigint;
begin
  if p = '' then raise exception 'مسار الملف فاضي.' using errcode = 'P0001'; end if;
  if p like '%..%' then raise exception 'المسار غلط. جرّب تاني من التطبيق.' using errcode = 'P0001'; end if;
  p := ltrim(p, '/');
  if p not like (auth.uid()::text || '/%') then
    raise exception 'مسار الملف غلط (%/). ارفع الملف من التطبيق.', auth.uid()
      using errcode = 'P0001';
  end if;

  select * into o from storage.objects where bucket_id = p_bucket and name = p;
  if o.id is null then
    raise exception 'الملف % مش مرفوع في %. ارفعه الأول وبعدين اربطه.', p, p_bucket
      using errcode = 'P0001';
  end if;

  mt := lower(coalesce(o.metadata->>'mimetype', o.metadata->>'contentType', ''));
  if p_mimes is not null and array_length(p_mimes,1) > 0 and mt <> all (p_mimes) then
    raise exception 'نوع الملف % مش مسموح. المسموح: %.', coalesce(nullif(mt,''),'غير معروف'), array_to_string(p_mimes, ', ')
      using errcode = 'P0001';
  end if;

  sz := coalesce((o.metadata->>'size')::bigint, 0);
  if p_max_bytes is not null and sz > p_max_bytes then
    raise exception 'الملف أكبر من الحد (% بايت). صغّره.', p_max_bytes using errcode = 'P0001';
  end if;

  return jsonb_build_object('ok', true, 'bucket', p_bucket, 'path', p, 'size', sz, 'mimetype', mt);
end $function$

-- ##############################################################
-- svc_trg_require_active()
-- قبل:
--  1. حسابك لسه مش مفعّل — فعّله بالكود اللي وصلك الأول.
-- بعد:
--  1. حسابك مش مفعّل. فعّله بالكود اللي وصلك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_trg_require_active()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  -- استدعاء داخلي/نظامي بدون مستخدم: مايتحجبش
  if auth.uid() is null then return new; end if;
  if public.svc_is_admin() then return new; end if;
  if not public.svc_account_active() then
    raise exception 'حسابك مش مفعّل. فعّله بالكود اللي وصلك.' using errcode = 'P0001';
  end if;
  return new;
end $function$

-- ##############################################################
-- svc_wallet_apply(uuid,text,text,numeric,text,text,uuid,text)
-- قبل:
--  1. مستخدم غير محدد
--  2. المبلغ لازم يكون أكبر من صفر
--  3. اتجاه غير معروف
--  4. مفتاح التكرار مطلوب
--  5. المحفظة مش موجودة
--  6. المحفظة متجمدة
--  7. الرصيد مش كافي — اشحن الأول
-- بعد:
--  1. حدّد المستخدم.
--  2. المبلغ لازم يبقى أكبر من صفر.
--  3. الاتجاه مش معروف. اختار داخل أو خارج.
--  4. مفتاح التكرار ناقص. حدّث الصفحة وجرّب تاني.
--  5. المحفظة مش موجودة. كلّم الدعم.
--  6. المحفظة متجمدة. كلّم الدعم.
--  7. الرصيد مش كافي. اشحن الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_wallet_apply(p_user uuid, p_kind text, p_direction text, p_amount numeric, p_idem text, p_ref_type text DEFAULT NULL::text, p_ref_id uuid DEFAULT NULL::uuid, p_note text DEFAULT NULL::text)
 RETURNS numeric
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare w public.svc_wallets; bal numeric;
begin
  if p_user is null then raise exception 'حدّد المستخدم.' using errcode = 'P0001'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'المبلغ لازم يبقى أكبر من صفر.' using errcode = 'P0001'; end if;
  if p_direction not in ('credit','debit') then raise exception 'الاتجاه مش معروف. اختار داخل أو خارج.' using errcode = 'P0001'; end if;
  if coalesce(btrim(p_idem), '') = '' then raise exception 'مفتاح التكرار ناقص. حدّث الصفحة وجرّب تاني.' using errcode = 'P0001'; end if;

  insert into public.svc_wallets(user_id) values (p_user) on conflict (user_id) do nothing;
  select * into w from public.svc_wallets where user_id = p_user for update;
  if w.user_id is null then raise exception 'المحفظة مش موجودة. كلّم الدعم.' using errcode = 'P0001'; end if;

  -- حركة بنفس المفتاح اتعملت قبل كده؟ مفيش أي تغيير
  if exists (select 1 from public.svc_wallet_txns where idempotency_key = p_idem) then
    return w.balance;
  end if;

  if w.is_frozen then raise exception 'المحفظة متجمدة. كلّم الدعم.' using errcode = 'P0001'; end if;

  bal := case when p_direction = 'credit' then w.balance + p_amount else w.balance - p_amount end;
  if bal < 0 then raise exception 'الرصيد مش كافي. اشحن الأول.' using errcode = 'P0001'; end if;

  update public.svc_wallets set balance = bal, updated_at = now() where user_id = p_user;

  insert into public.svc_wallet_txns(user_id, kind, direction, amount, balance_after, ref_type, ref_id, idempotency_key, note, created_by)
  values (p_user, p_kind, p_direction, p_amount, bal, p_ref_type, p_ref_id, p_idem, p_note, auth.uid());

  return bal;
end $function$

-- ##############################################################
-- svc_wallet_guard()
-- قبل:
--  1. المحفظة مش مفعّلة
-- بعد:
--  1. المحفظة مش مفعّلة. كلّم الدعم.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_wallet_guard()
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if not public.svc_wallet_enabled() then
    raise exception 'المحفظة مش مفعّلة. كلّم الدعم.' using errcode = 'P0001';
  end if;
end $function$

-- ##############################################################
-- svc_wallet_guard_user()
-- قبل:
--  1. المحفظة للمزوّدين بس دلوقتي
-- بعد:
--  1. المحفظة للمزوّدين بس دلوقتي.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_wallet_guard_user()
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_wallet_guard();
  if public.svc_my_provider_id() is null then
    raise exception 'المحفظة للمزوّدين بس دلوقتي.' using errcode = 'P0001';
  end if;
end $function$

-- ##############################################################
-- svc_wallet_penalty_guard()
-- قبل:
--  1. الغرامة محتاجة أساس تعاقدي (إصدار اتفاقية) وسبب مكتوب
--  2. الغرامة (%) أعلى من السقف المعتمد (%)
-- بعد:
--  1. الغرامة محتاجة اتفاقية سارية وسبب مكتوب.
--  2. الغرامة % أعلى من السقف المعتمد %.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_wallet_penalty_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare cap numeric;
begin
  if new.kind = 'penalty' then
    if not (new.ref_type = 'agreement_version' and new.ref_id is not null
            and exists (select 1 from public.svc_agreement_versions v where v.id = new.ref_id)
            and coalesce(btrim(new.note),'') <> '') then
      raise exception 'الغرامة محتاجة اتفاقية سارية وسبب مكتوب.' using errcode='P0001';
    end if;
    select penalty_cap into cap from public.svc_settings where id = 1;
    if new.amount > coalesce(cap, 0) then
      raise exception 'الغرامة % أعلى من السقف المعتمد %.', new.amount, coalesce(cap,0) using errcode='P0001';
    end if;
  end if;
  return new;
end $function$

-- ##############################################################
-- svc_wallet_request_deposit(numeric,text,text,text)
-- قبل:
--  1. أقل مبلغ للشحن ١٠٠ جنيه
--  2. وسيلة دفع غير معروفة
--  3. رقم العملية مطلوب
--  4. صورة الإيصال مطلوبة
--  5. رقم العملية ده مستخدم قبل كده
-- بعد:
--  1. أقل مبلغ للشحن ١٠٠ جنيه.
--  2. وسيلة الدفع مش معروفة. اختار من القايمة.
--  3. اكتب رقم العملية.
--  4. ارفع صورة الإيصال.
--  5. رقم العملية ده مستخدم قبل كده. راجع الرقم.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_wallet_request_deposit(p_amount numeric, p_method text, p_reference text, p_proof_path text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); d public.svc_wallet_deposits;
begin
  perform public.svc_wallet_guard_user();
  if p_amount is null or p_amount < 100 then
    raise exception 'أقل مبلغ للشحن ١٠٠ جنيه.' using errcode = 'P0001';
  end if;
  if p_method is null or p_method not in ('vodafone_cash','instapay','bank_transfer') then
    raise exception 'وسيلة الدفع مش معروفة. اختار من القايمة.' using errcode = 'P0001';
  end if;
  if coalesce(btrim(p_reference), '') = '' then raise exception 'اكتب رقم العملية.' using errcode = 'P0001'; end if;
  if coalesce(btrim(p_proof_path), '') = '' then raise exception 'ارفع صورة الإيصال.' using errcode = 'P0001'; end if;

  begin
    insert into public.svc_wallet_deposits(user_id, amount, method, reference, proof_path)
    values (uid, p_amount, p_method, btrim(p_reference), p_proof_path)
    returning * into d;
  exception when unique_violation then
    raise exception 'رقم العملية ده مستخدم قبل كده. راجع الرقم.' using errcode = 'P0001';
  end;

  return jsonb_build_object('ok', true, 'deposit_id', d.id, 'status', d.status, 'amount', d.amount);
end $function$

-- ##############################################################
-- svc_wallet_request_withdrawal(numeric,text,text)
-- قبل:
--  1. أقل مبلغ للسحب ١٠٠ جنيه
--  2. وسيلة استلام غير معروفة
--  3. الرصيد مش كافي — رصيدك % جنيه
--  4. المحفظة متجمدة
--  5. مسموح بطلب سحب واحد كل أسبوع — آخر طلب كان %
-- بعد:
--  1. أقل مبلغ للسحب ١٠٠ جنيه.
--  2. وسيلة الاستلام مش معروفة. اختار من القايمة.
--  3. الرصيد مش كافي. رصيدك % جنيه.
--  4. المحفظة متجمدة. كلّم الدعم.
--  5. سحب واحد كل أسبوع. آخر طلب كان %.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_wallet_request_withdrawal(p_amount numeric, p_method text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); w public.svc_wallets; wd public.svc_wallet_withdrawals; last_at timestamptz;
begin
  perform public.svc_wallet_guard_user();
  if p_amount is null or p_amount < 100 then
    raise exception 'أقل مبلغ للسحب ١٠٠ جنيه.' using errcode = 'P0001';
  end if;
  if p_method is null or p_method not in ('vodafone_cash','instapay','bank_transfer') then
    raise exception 'وسيلة الاستلام مش معروفة. اختار من القايمة.' using errcode = 'P0001';
  end if;

  select * into w from public.svc_wallets where user_id = uid;
  if coalesce(w.balance, 0) < p_amount then
    raise exception 'الرصيد مش كافي. رصيدك % جنيه.', coalesce(w.balance, 0) using errcode = 'P0001';
  end if;
  if coalesce(w.is_frozen, false) then raise exception 'المحفظة متجمدة. كلّم الدعم.' using errcode = 'P0001'; end if;

  -- طلب سحب واحد كل أسبوع
  select max(created_at) into last_at
    from public.svc_wallet_withdrawals
   where user_id = uid and status in ('pending','approved','paid');
  if last_at is not null and last_at > now() - interval '7 days' then
    raise exception 'سحب واحد كل أسبوع. آخر طلب كان %.', to_char(last_at, 'YYYY-MM-DD')
      using errcode = 'P0001';
  end if;

  insert into public.svc_wallet_withdrawals(user_id, amount, method, note)
  values (uid, p_amount, p_method, p_note)
  returning * into wd;

  return jsonb_build_object('ok', true, 'withdrawal_id', wd.id, 'status', wd.status, 'amount', wd.amount);
end $function$

-- ##############################################################
-- svc_watch_service(uuid,uuid)
-- قبل:
--  1. لازم تسجل دخول
-- بعد:
--  1. سجّل دخولك الأول عشان تكمّل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_watch_service(p_service uuid, p_village uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); has boolean;
begin
  if uid is null then raise exception 'سجّل دخولك الأول عشان تكمّل.' using errcode = 'P0001'; end if;
  select exists(select 1 from public.svc_service_watch w where w.user_id = uid and w.service_id = p_service) into has;
  if has then
    delete from public.svc_service_watch w where w.user_id = uid and w.service_id = p_service;
    return false;
  end if;
  insert into public.svc_service_watch(user_id, service_id, village_id)
  values (uid, p_service, p_village) on conflict (user_id, service_id) do nothing;
  return true;
end $function$

-- ##############################################################
-- svc_webhook_guard()
-- قبل:
--  1. أحداث الويبهوك مابتتمسحش
--  2. حدث اتعالج خلاص
--  3. محتوى الحدث مابيتعدلش
-- بعد:
--  1. أحداث الويبهوك مابتتمسحش.
--  2. الحدث اتعالج خلاص.
--  3. محتوى الحدث مابيتعدلش.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_webhook_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if tg_op = 'DELETE' then raise exception 'أحداث الويبهوك مابتتمسحش.' using errcode='P0001'; end if;
  if old.status in ('processed','ignored') and new.status is distinct from old.status then
    raise exception 'الحدث اتعالج خلاص.' using errcode='P0001'; end if;
  if (new.gateway, new.event_id, new.payload) is distinct from (old.gateway, old.event_id, old.payload) then
    raise exception 'محتوى الحدث مابيتعدلش.' using errcode='P0001'; end if;
  return new;
end $function$
