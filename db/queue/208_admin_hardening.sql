-- =====================================================================
-- 208_admin_hardening.sql
--
--   (١) svc_require_admin(p_min_level text) — نسخة جديدة بدون default،
--       عشان مايبقاش فيه غموض مع svc_require_admin() الموجودة.
--       الترتيب المتفق عليه: super = كل حاجة · ops = كل حاجة ما عدا
--       الفلوس والإعدادات والأدوار · finance = الفلوس + الأساسي.
--   (٢) svc_require_internal_or_admin() — للدوال الداخلية/الإدارية اللي
--       بتتنادى كمان من الكرون أو service_role (بدون مستخدم).
--   (٣) حراسة svc_admin_category_stats و svc_admin_push_outbox.
--   (٤) فحص ملكية في svc_agree و svc_issue_receipt (كانوا بيقبلوا أي
--       حساب مسجّل).
--   (٥) حراسة svc_payment_paid و svc_publish_due_posts.
--   (٦) سحب EXECUTE من public و anon عن كل دالة بتكتب ما عدا الدوال
--       العامة المقصودة، وإعادة المنح لـauthenticated صريح.
-- =====================================================================

begin;

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (٠) قبل
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 5, '(٠) قبل', 'دوال بتكتب ومكشوفة لـanon',
       count(*)::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prokind='f' and p.prorettype <> 'trigger'::regtype
   and has_function_privilege('anon', p.oid, 'EXECUTE')
   and p.prosrc ~* '(insert\s+into|update\s+public\.|update\s+svc_|delete\s+from)';

insert into _r (ord, sec, item, detail)
select 6, '(٠) قبل', 'svc_require_admin(p_min_level text)',
       case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                          where n.nspname='public' and p.proname='svc_require_admin' and p.pronargs=1)
            then 'موجودة بالفعل' else 'مش موجودة — هتتعمل' end;

-- ---------------------------------------------------------------------
-- (١) svc_require_admin(p_min_level text)
-- ---------------------------------------------------------------------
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
    raise exception 'للإدارة بس' using errcode = 'P0001';
  end if;

  if p_min_level is null or btrim(p_min_level) = '' then
    raise exception 'مستوى الصلاحية مطلوب' using errcode = 'P0001';
  end if;

  if p_min_level = 'ops' then
    -- الأساسي: ops و finance و super
    v_ok := v_level in ('ops','finance','super');
  elsif p_min_level = 'finance' then
    v_ok := v_level in ('finance','super');
  elsif p_min_level = 'super' then
    v_ok := v_level = 'super';
  else
    raise exception 'مستوى صلاحية غير معروف: %', p_min_level using errcode = 'P0001';
  end if;

  if not v_ok then
    raise exception 'محتاج صلاحية «%» — مستواك «%»', p_min_level, v_level using errcode = 'P0001';
  end if;
end $function$;

-- ---------------------------------------------------------------------
-- (٢) svc_require_internal_or_admin()
-- ---------------------------------------------------------------------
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
  raise exception 'دالة داخلية — مش متاحة للحسابات العادية' using errcode = 'P0001';
end $function$;

-- ---------------------------------------------------------------------
-- (٣) حراسة الدالتين الإداريتين المكشوفتين
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_admin_category_stats()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_admin('ops');
  return (
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', c.id, 'slug', c.slug, 'name', c.name_ar, 'level', c.level,
      'parent', p.name_ar, 'status', c.status, 'is_active', c.is_active, 'is_hidden', c.is_hidden,
      'services', (select count(*) from public.svc_services s where s.category_id = c.id or s.category_id in (select id from public.svc_categories x where x.parent_id = c.id)),
      'providers', (select count(distinct ps.provider_id) from public.svc_provider_services ps
                     join public.svc_services s on s.id = ps.service_id
                    where s.category_id = c.id or s.category_id in (select id from public.svc_categories x where x.parent_id = c.id)),
      'orders', (select count(*) from public.svc_orders o where o.category_id = c.id or o.category_id in (select id from public.svc_categories x where x.parent_id = c.id))
    ) order by c.level, c.sort), '[]'::jsonb)
  from public.svc_categories c left join public.svc_categories p on p.id = c.parent_id
  );
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_push_outbox(p_status text DEFAULT 'queued'::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_admin('ops');
  return (
    select coalesce(jsonb_agg(t order by t.created_at desc), '[]'::jsonb)
      from (select b.id, b.user_id, b.kind, b.title, b.body, b.status, b.attempts, b.last_error,
                   b.is_test, b.sent_at, b.created_at
              from public.svc_push_outbox b order by b.created_at desc limit 200) t
  );
end $function$;

-- ---------------------------------------------------------------------
-- (٤) فحص ملكية: svc_agree
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_agree(p_order uuid, p_quote uuid, p_price numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; q public.svc_quotes;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  -- 208: كان أي حساب مسجّل يقدر يقبل عرض على طلب حد تاني
  if o.resident_id is distinct from uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status not in ('sent','quoted') then raise exception 'الطلب مش في مرحلة الاتفاق' using errcode = 'P0001'; end if;
  if p_price < (select min_order_amount from public.svc_settings where id = 1) then
    raise exception 'أقل مبلغ للطلب % ج.', (select min_order_amount from public.svc_settings where id = 1) using errcode = 'P0001';
  end if;
  select * into q from public.svc_quotes where id = p_quote;
  if q.id is null or q.order_id <> o.id then raise exception 'العرض مش تابع للطلب' using errcode = 'P0001'; end if;
  -- 107: العرض لازم يكون قايم. المرفوض/المسحوب مايتقبلش (acceptance_100 S14).
  if q.status not in ('sent','countered') then
    raise exception 'العرض ده مش متاح للقبول — حالته «%». اختار عرض قايم.', q.status using errcode = 'P0001';
  end if;
  update public.svc_orders set provider_id = q.provider_id, agreed_price = p_price,
         status = 'agreed', updated_at = now() where id = o.id;
  update public.svc_quotes set status = 'accepted', updated_at = now() where id = q.id;
  update public.svc_quotes set status = 'rejected', updated_at = now()
   where order_id = o.id and id <> q.id and status in ('sent','countered');
  update public.svc_order_targets
     set status = case when provider_id = q.provider_id then 'accepted' else 'declined' end,
         responded_at = coalesce(responded_at, now())
   where order_id = o.id;
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (o.id, q.id, 'resident', uid, 'accept', p_price, 'تم الاتفاق');
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, uid, 'resident', 'تم الاتفاق على السعر. الطلب اتأكد.', 'system');
  perform public.svc_notify((select user_id from public.svc_providers where id = q.provider_id), 'order',
    'تم قبول عرضك', 'الطلب ' || o.code || ' اتفق على ' || p_price || ' ج.', o.id);
  return jsonb_build_object('ok', true, 'order_id', o.id, 'agreed_price', p_price);
end $function$;

-- ---------------------------------------------------------------------
-- (٥) فحص ملكية: svc_issue_receipt
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_issue_receipt(p_order uuid)
 RETURNS public.svc_receipts
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; r public.svc_receipts; rate numeric; amt numeric; base numeric; v_comm numeric; jid uuid; meth text;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  -- 208: كان أي حساب مسجّل يقدر يصدر إيصال على أي طلب مكتمل
  if auth.uid() is not null
     and not (o.resident_id = auth.uid()
              or exists (select 1 from public.svc_providers p where p.id = o.provider_id and p.user_id = auth.uid())
              or public.svc_is_admin()) then
    raise exception 'مالكش صلاحية على الطلب ده' using errcode = 'P0001';
  end if;
  if o.status <> 'completed' then raise exception 'الإيصال بيتصدر بعد إتمام الطلب' using errcode = 'P0001'; end if;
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
end $function$;

-- ---------------------------------------------------------------------
-- (٦) حراسة الدوال النظامية
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_payment_paid(p_payment uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pay public.svc_payments; o public.svc_orders;
begin
  -- 208: كانت مكشوفة لـPUBLIC — أي حد يقدر يسجّل حركة دفع
  perform public.svc_require_internal_or_admin();
  select * into pay from public.svc_payments where id = p_payment;
  if pay.id is null then raise exception 'عملية الدفع مش موجودة' using errcode = 'P0001'; end if;
  if pay.status <> 'paid' then raise exception 'العملية مش مدفوعة' using errcode = 'P0001'; end if;

  select * into o from public.svc_orders where id = pay.order_id;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;

  insert into public.svc_transactions(kind, order_id, provider_id, user_id, amount, direction, method, idempotency_key)
  values ('payment', pay.order_id, o.provider_id, o.resident_id, pay.amount, 'in', 'paymob',
          'pay:' || pay.id::text)
  on conflict (idempotency_key) do nothing;

  return jsonb_build_object('ok', true, 'payment', pay.id, 'order', o.id, 'amount', pay.amount);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_publish_due_posts(p_limit integer DEFAULT 200)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p public.svc_local_posts; ids uuid[]; n int := 0; posts int := 0; total int := 0;
begin
  -- 208: كانت مكشوفة لـPUBLIC — أي حد يقدر يشغّل النشر المجدول ويولّد إشعارات
  perform public.svc_require_internal_or_admin();
  for p in select * from public.svc_local_posts
            where status = 'published' and notified_at is null
              and coalesce(publish_at, created_at) <= now()
              and (expires_at is null or expires_at > now())
            order by coalesce(publish_at, created_at) limit greatest(1, least(500, p_limit))
  loop
    select coalesce(array_agg(pr.user_id), '{}') into ids
      from public.svc_profiles pr
     where pr.role <> 'admin'
       and (p.audience_scope = 'country'
            or (p.audience_scope = 'governorate' and pr.governorate_id = p.governorate_id)
            or (p.audience_scope = 'area' and pr.area_id = p.area_id)
            or (p.audience_scope = 'village' and pr.village_id = p.village_id));
    if coalesce(array_length(ids,1),0) > 0 then
      insert into public.svc_notifications(user_id, kind, title, body, link, is_test)
      select u, 'community', p.title, left(coalesce(p.body,''), 180), '/posts/' || p.id::text, p.is_test
        from unnest(ids) u;
      get diagnostics n = row_count;
      total := total + n;
    end if;
    update public.svc_local_posts set notified_at = now() where id = p.id;
    posts := posts + 1;
  end loop;
  if posts > 0 then
    perform public.svc_audit_write('publish_due_posts', 'local_post', null, null,
      jsonb_build_object('posts', posts, 'notified', total), 'نشر مجدول');
  end if;
  return jsonb_build_object('ok', true, 'posts', posts, 'notified', total);
end $function$;

-- ---------------------------------------------------------------------
-- (٧) سحب EXECUTE من public و anon + منح صريح
--     الدوال العامة المقصودة تفضل متاحة لـanon:
--     svc_deletion_request_public · svc_log_error · svc_mkt_* ·
--     svc_area_interest_register · svc_place_suggest · svc_local_post_get
-- ---------------------------------------------------------------------
revoke execute on function public.svc_admin_approve_deposit(p_id uuid, p_note text) from public, anon;
grant execute on function public.svc_admin_approve_deposit(p_id uuid, p_note text) to authenticated;
revoke execute on function public.svc_admin_approve_withdrawal(p_id uuid, p_note text) from public, anon;
grant execute on function public.svc_admin_approve_withdrawal(p_id uuid, p_note text) to authenticated;
revoke execute on function public.svc_admin_banner_save(p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_banner_save(p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_admin_category_media_clear(p_category uuid, p_kind text, p_reason text) from public, anon;
grant execute on function public.svc_admin_category_media_clear(p_category uuid, p_kind text, p_reason text) to authenticated;
revoke execute on function public.svc_admin_cms_page_save(p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_cms_page_save(p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_admin_collection_record(p_job uuid, p_amount numeric, p_method text, p_reference text, p_collected_at timestamp with time zone, p_note text) from public, anon;
grant execute on function public.svc_admin_collection_record(p_job uuid, p_amount numeric, p_method text, p_reference text, p_collected_at timestamp with time zone, p_note text) to authenticated;
revoke execute on function public.svc_admin_collection_reverse(p_collection uuid, p_reason text) from public, anon;
grant execute on function public.svc_admin_collection_reverse(p_collection uuid, p_reason text) to authenticated;
revoke execute on function public.svc_admin_commission_settle(p_provider uuid, p_commission_ids uuid[], p_method text, p_reference text, p_note text, p_reason text) from public, anon;
grant execute on function public.svc_admin_commission_settle(p_provider uuid, p_commission_ids uuid[], p_method text, p_reference text, p_note text, p_reason text) to authenticated;
revoke execute on function public.svc_admin_commission_settlement_reverse(p_settlement uuid, p_reason text) from public, anon;
grant execute on function public.svc_admin_commission_settlement_reverse(p_settlement uuid, p_reason text) to authenticated;
revoke execute on function public.svc_admin_commission_status(p_id uuid, p_status text, p_note text) from public, anon;
grant execute on function public.svc_admin_commission_status(p_id uuid, p_status text, p_note text) to authenticated;
revoke execute on function public.svc_admin_doc_request(p_provider uuid, p_kind text, p_note text, p_reason text) from public, anon;
grant execute on function public.svc_admin_doc_request(p_provider uuid, p_kind text, p_note text, p_reason text) to authenticated;
revoke execute on function public.svc_admin_event_save(p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_event_save(p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_admin_faq_save(p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_faq_save(p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_admin_feature_flag_set(p_key text, p_enabled boolean, p_reason text) from public, anon;
grant execute on function public.svc_admin_feature_flag_set(p_key text, p_enabled boolean, p_reason text) to authenticated;
revoke execute on function public.svc_admin_field_delete(p_id uuid, p_reason text) from public, anon;
grant execute on function public.svc_admin_field_delete(p_id uuid, p_reason text) to authenticated;
revoke execute on function public.svc_admin_field_save(p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_field_save(p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_admin_local_post_save_v2(p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_local_post_save_v2(p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_admin_mkt_category_save(p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_mkt_category_save(p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_admin_mkt_listing_set_status(p_listing uuid, p_status text, p_note text, p_reason text) from public, anon;
grant execute on function public.svc_admin_mkt_listing_set_status(p_listing uuid, p_status text, p_note text, p_reason text) to authenticated;
revoke execute on function public.svc_admin_mkt_seller_set(p_seller uuid, p_status text, p_reason text) from public, anon;
grant execute on function public.svc_admin_mkt_seller_set(p_seller uuid, p_status text, p_reason text) to authenticated;
revoke execute on function public.svc_admin_place_suggestion_review(p_id uuid, p_approve boolean, p_reason text) from public, anon;
grant execute on function public.svc_admin_place_suggestion_review(p_id uuid, p_approve boolean, p_reason text) to authenticated;
revoke execute on function public.svc_admin_provider_specializations(p_provider uuid, p_ids uuid[], p_reason text) from public, anon;
grant execute on function public.svc_admin_provider_specializations(p_provider uuid, p_ids uuid[], p_reason text) to authenticated;
revoke execute on function public.svc_admin_purge_test_content(p_confirm boolean, p_dry_run boolean) from public, anon;
grant execute on function public.svc_admin_purge_test_content(p_confirm boolean, p_dry_run boolean) to authenticated;
revoke execute on function public.svc_admin_reject_deposit(p_id uuid, p_reason text) from public, anon;
grant execute on function public.svc_admin_reject_deposit(p_id uuid, p_reason text) to authenticated;
revoke execute on function public.svc_admin_reject_withdrawal(p_id uuid, p_reason text) from public, anon;
grant execute on function public.svc_admin_reject_withdrawal(p_id uuid, p_reason text) to authenticated;
revoke execute on function public.svc_admin_report_escalate(p_id uuid, p_note text) from public, anon;
grant execute on function public.svc_admin_report_escalate(p_id uuid, p_note text) to authenticated;
revoke execute on function public.svc_admin_report_reply(p_id uuid, p_body text) from public, anon;
grant execute on function public.svc_admin_report_reply(p_id uuid, p_body text) to authenticated;
revoke execute on function public.svc_admin_retention_run(p_dry_run boolean) from public, anon;
grant execute on function public.svc_admin_retention_run(p_dry_run boolean) to authenticated;
revoke execute on function public.svc_admin_service_area_set(p_service uuid, p_village uuid, p_state text, p_note text, p_reason text) from public, anon;
grant execute on function public.svc_admin_service_area_set(p_service uuid, p_village uuid, p_state text, p_note text, p_reason text) to authenticated;
revoke execute on function public.svc_admin_service_media_clear(p_service uuid, p_kind text, p_reason text) from public, anon;
grant execute on function public.svc_admin_service_media_clear(p_service uuid, p_kind text, p_reason text) to authenticated;
revoke execute on function public.svc_admin_service_requirement_save(p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_service_requirement_save(p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_admin_specialization_save(p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_specialization_save(p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_admin_standing_set(p_tournament uuid, p_team uuid, p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_standing_set(p_tournament uuid, p_team uuid, p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_admin_template_save(p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_template_save(p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_admin_tournament_save(p jsonb, p_reason text) from public, anon;
grant execute on function public.svc_admin_tournament_save(p jsonb, p_reason text) to authenticated;
revoke execute on function public.svc_area_interest_register(p_area uuid, p_note text) from public;
grant execute on function public.svc_area_interest_register(p_area uuid, p_note text) to anon, authenticated;
revoke execute on function public.svc_audit_write(p_action text, p_entity text, p_entity_id text, p_before jsonb, p_after jsonb, p_reason text) from public, anon, authenticated;
grant execute on function public.svc_audit_write(p_action text, p_entity text, p_entity_id text, p_before jsonb, p_after jsonb, p_reason text) to service_role;
revoke execute on function public.svc_chat_send_quote_message(p_order uuid, p_quote uuid, p_note text) from public, anon;
grant execute on function public.svc_chat_send_quote_message(p_order uuid, p_quote uuid, p_note text) to authenticated;
revoke execute on function public.svc_collection_submit(p_job uuid, p_amount numeric, p_method text, p_reference text, p_proof_path text, p_note text, p_collected_amount numeric) from public, anon;
grant execute on function public.svc_collection_submit(p_job uuid, p_amount numeric, p_method text, p_reference text, p_proof_path text, p_note text, p_collected_amount numeric) to authenticated;
revoke execute on function public.svc_create_order_draft(p_service uuid, p_description text, p_village uuid, p_address text, p_lat numeric, p_lng numeric, p_scheduled timestamp with time zone, p_targets uuid[], p_estimate numeric, p_mode text, p_photos jsonb) from public, anon;
grant execute on function public.svc_create_order_draft(p_service uuid, p_description text, p_village uuid, p_address text, p_lat numeric, p_lng numeric, p_scheduled timestamp with time zone, p_targets uuid[], p_estimate numeric, p_mode text, p_photos jsonb) to authenticated;
revoke execute on function public.svc_deletion_request_public(p_phone text, p_note text) from public;
grant execute on function public.svc_deletion_request_public(p_phone text, p_note text) to anon, authenticated;
revoke execute on function public.svc_device_token_delete(p_token text) from public, anon;
grant execute on function public.svc_device_token_delete(p_token text) to authenticated;
revoke execute on function public.svc_discard_order_draft(p_order uuid) from public, anon;
grant execute on function public.svc_discard_order_draft(p_order uuid) to authenticated;
revoke execute on function public.svc_dispute_attach_evidence(p_dispute uuid, p_files jsonb) from public, anon;
grant execute on function public.svc_dispute_attach_evidence(p_dispute uuid, p_files jsonb) to authenticated;
revoke execute on function public.svc_favorite_toggle(p_provider uuid) from public, anon;
grant execute on function public.svc_favorite_toggle(p_provider uuid) to authenticated;
revoke execute on function public.svc_job_completion_note(p_job uuid, p_note text) from public, anon;
grant execute on function public.svc_job_completion_note(p_job uuid, p_note text) to authenticated;
revoke execute on function public.svc_job_completion_proofs(p_job uuid, p_paths text[]) from public, anon;
grant execute on function public.svc_job_completion_proofs(p_job uuid, p_paths text[]) to authenticated;
revoke execute on function public.svc_local_post_get(p_id uuid) from public;
grant execute on function public.svc_local_post_get(p_id uuid) to anon, authenticated;
revoke execute on function public.svc_log_error(p_rpc text, p_code text, p_message text, p_payload jsonb, p_app_version text, p_platform text) from public;
grant execute on function public.svc_log_error(p_rpc text, p_code text, p_message text, p_payload jsonb, p_app_version text, p_platform text) to anon, authenticated;
revoke execute on function public.svc_mkt_inquiry_send(p_listing uuid, p_body text, p_contact_phone text) from public;
grant execute on function public.svc_mkt_inquiry_send(p_listing uuid, p_body text, p_contact_phone text) to anon, authenticated;
revoke execute on function public.svc_mkt_listing_get(p_listing uuid) from public;
grant execute on function public.svc_mkt_listing_get(p_listing uuid) to anon, authenticated;
revoke execute on function public.svc_mkt_listing_publish(p_listing uuid) from public, anon;
grant execute on function public.svc_mkt_listing_publish(p_listing uuid) to authenticated;
revoke execute on function public.svc_mkt_listing_save(p jsonb) from public, anon;
grant execute on function public.svc_mkt_listing_save(p jsonb) to authenticated;
revoke execute on function public.svc_mkt_report(p_listing uuid, p_reason_code text, p_body text) from public;
grant execute on function public.svc_mkt_report(p_listing uuid, p_reason_code text, p_body text) to anon, authenticated;
revoke execute on function public.svc_mkt_seller_upsert(p_display_name text, p_phone text, p_village uuid) from public;
grant execute on function public.svc_mkt_seller_upsert(p_display_name text, p_phone text, p_village uuid) to anon, authenticated;
revoke execute on function public.svc_order_media_add(p_order uuid, p_path text, p_mime text, p_bytes bigint, p_kind text) from public, anon;
grant execute on function public.svc_order_media_add(p_order uuid, p_path text, p_mime text, p_bytes bigint, p_kind text) to authenticated;
revoke execute on function public.svc_order_media_remove(p_id uuid) from public, anon;
grant execute on function public.svc_order_media_remove(p_id uuid) to authenticated;
revoke execute on function public.svc_order_messages_mark_read(p_order uuid) from public, anon;
grant execute on function public.svc_order_messages_mark_read(p_order uuid) to authenticated;
revoke execute on function public.svc_order_snapshot_capture(p_order uuid) from public, anon;
grant execute on function public.svc_order_snapshot_capture(p_order uuid) to authenticated;
revoke execute on function public.svc_payment_paid(p_payment uuid) from public, anon;
grant execute on function public.svc_payment_paid(p_payment uuid) to authenticated;
revoke execute on function public.svc_place_suggest(p_governorate uuid, p_markaz uuid, p_kind text, p_name text, p_note text) from public;
grant execute on function public.svc_place_suggest(p_governorate uuid, p_markaz uuid, p_kind text, p_name text, p_note text) to anon, authenticated;
revoke execute on function public.svc_profile_set_home_area(p_area uuid) from public, anon;
grant execute on function public.svc_profile_set_home_area(p_area uuid) to authenticated;
revoke execute on function public.svc_provider_status(p_order uuid, p_status text, p_final numeric, p_collected numeric, p_method text) from public, anon;
grant execute on function public.svc_provider_status(p_order uuid, p_status text, p_final numeric, p_collected numeric, p_method text) to authenticated;
revoke execute on function public.svc_publish_due_posts(p_limit integer) from public, anon;
grant execute on function public.svc_publish_due_posts(p_limit integer) to authenticated;
revoke execute on function public.svc_publish_order(p_order uuid, p_targets uuid[]) from public, anon;
grant execute on function public.svc_publish_order(p_order uuid, p_targets uuid[]) to authenticated;
revoke execute on function public.svc_report_content(p_target_type text, p_target_id uuid, p_reason_code text, p_body text) from public, anon;
grant execute on function public.svc_report_content(p_target_type text, p_target_id uuid, p_reason_code text, p_body text) to authenticated;
revoke execute on function public.svc_update_order_draft(p_order uuid, p_description text, p_address text, p_lat numeric, p_lng numeric, p_scheduled timestamp with time zone, p_targets uuid[], p_estimate numeric, p_mode text, p_photos jsonb) from public, anon;
grant execute on function public.svc_update_order_draft(p_order uuid, p_description text, p_address text, p_lat numeric, p_lng numeric, p_scheduled timestamp with time zone, p_targets uuid[], p_estimate numeric, p_mode text, p_photos jsonb) to authenticated;
revoke execute on function public.svc_wallet_request_deposit(p_amount numeric, p_method text, p_reference text, p_proof_path text) from public, anon;
grant execute on function public.svc_wallet_request_deposit(p_amount numeric, p_method text, p_reference text, p_proof_path text) to authenticated;
revoke execute on function public.svc_wallet_request_withdrawal(p_amount numeric, p_method text, p_note text) from public, anon;
grant execute on function public.svc_wallet_request_withdrawal(p_amount numeric, p_method text, p_note text) to authenticated;
revoke execute on function public.svc_watch_service(p_service uuid, p_village uuid) from public, anon;
grant execute on function public.svc_watch_service(p_service uuid, p_village uuid) to authenticated;
revoke execute on function public.svc_withdraw_quote(p_quote uuid) from public, anon;
grant execute on function public.svc_withdraw_quote(p_quote uuid) to authenticated;
-- ---------------------------------------------------------------------
-- (٨) حراسة قراءة الإدارة (دوال قراءة مش في قايمة الكتابة)
-- ---------------------------------------------------------------------
revoke execute on function public.svc_admin_category_stats() from public, anon;
grant execute on function public.svc_admin_category_stats() to authenticated;
revoke execute on function public.svc_admin_push_outbox(p_status text, p_limit integer) from public, anon;
grant execute on function public.svc_admin_push_outbox(p_status text, p_limit integer) to authenticated;

-- ---------------------------------------------------------------------
-- (٩) بعد
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 90, '(٩) بعد', 'دوال بتكتب ومكشوفة لـanon',
       count(*)::text || ' · ' ||
       case when count(*) <= 9 then 'PASS — الدوال العامة المقصودة بس'
            else 'راجع القايمة' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prokind='f' and p.prorettype <> 'trigger'::regtype
   and has_function_privilege('anon', p.oid, 'EXECUTE')
   and p.prosrc ~* '(insert\s+into|update\s+public\.|update\s+svc_|delete\s+from)';

insert into _r (ord, sec, item, detail)
select 91, '(٩) بعد', 'الدوال اللي لسه متاحة لـanon',
       coalesce(string_agg(p.proname, ' · ' order by p.proname), 'مفيش')
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prokind='f' and p.prorettype <> 'trigger'::regtype
   and has_function_privilege('anon', p.oid, 'EXECUTE')
   and p.prosrc ~* '(insert\s+into|update\s+public\.|update\s+svc_|delete\s+from)';

insert into _r (ord, sec, item, detail)
select 92, '(٩) بعد', 'دوال بلا EXECUTE لـauthenticated (لازم تكون داخلية بس)',
       coalesce(string_agg(p.proname, ' · ' order by p.proname), 'مفيش')
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prokind='f' and p.prorettype <> 'trigger'::regtype
   and not has_function_privilege('authenticated', p.oid, 'EXECUTE');

insert into _r (ord, sec, item, detail)
select 93, '(٩) الكتالوج', 'الحراس في الأجسام المنشورة',
       string_agg(p.proname || '=' ||
         case when p.prosrc like '%svc_require_admin%' or p.prosrc like '%svc_require_internal_or_admin%'
                   or p.prosrc like '%is distinct from uid%' or p.prosrc like '%مالكش صلاحية على الطلب ده%'
              then 'PASS' else 'FAIL' end, ' · ' order by p.proname)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public'
   and p.proname in ('svc_admin_category_stats','svc_admin_push_outbox','svc_agree',
                     'svc_issue_receipt','svc_payment_paid','svc_publish_due_posts');

insert into _r (ord, sec, item, detail)
select 94, '(٩) الكتالوج', 'توقيعات الحراس الجديدة',
       coalesce(string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ') → ' ||
                           pg_get_function_result(p.oid), ' · ' order by p.proname), 'مفيش')
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname in ('svc_require_admin','svc_require_internal_or_admin');

insert into _r (ord, sec, item, detail)
select 95, '(٩) الكتالوج', 'svc_require_admin() القديمة زي ما هي',
       case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                          where n.nspname='public' and p.proname='svc_require_admin' and p.pronargs=0)
            then 'PASS — موجودة' else 'FAIL' end;

insert into _r (ord, sec, item, detail)
select 96, '(٩) الكتالوج', 'النسختين مع بعض',
       (select count(*)::text from pg_proc p join pg_namespace n on n.oid=p.pronamespace
         where n.nspname='public' and p.proname='svc_require_admin') || ' نسخة (المتوقع 2)';

select sec, item, detail from _r order by ord, item;

commit;
