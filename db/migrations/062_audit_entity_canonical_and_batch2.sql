-- 062_audit_entity_canonical_and_batch2.sql
-- الغرض:
--   أ) توحيد اسم الكيان في سجل التدقيق على اسم الجدول الكامل (svc_orders, svc_jobs, ...).
--      قبل كده: صفوف الـtrigger بتسجّل svc_orders، وصفوف الدوال بتسجّل order.
--      الحل: دالة svc_audit_canonical(text) بتحوّل أي اسم قصير لاسم الجدول،
--      و svc_audit_write بقت تمرّر عليها، و svc_admin_audit_list بتفلتر وتخرج بالاسم الموحّد
--      (فالصفوف القديمة كمان بتظهر بنفس الاسم في اللوحة من غير ما نعدّل السجل نفسه).
--   ب) الدفعة التانية من توحيد التدقيق: 7 دوال بقت تسجّل قبل/بعد في صف «القصد».
--      (provider_review, doc_review, dispute_resolve, open_dispute,
--       dispute_attach_evidence, settings_set, set_test_mode)
--   نفس التوقيعات وأشكال الردود.

-- ============================================================
-- أ-1) svc_audit_canonical
-- ============================================================
create or replace function public.svc_audit_canonical(p text)
returns text
language sql
stable
set search_path to 'public', 'pg_temp'
as $function$
  select case lower(btrim(coalesce(p, '')))
    when '' then null
    when 'category' then 'svc_categories'
    when 'service' then 'svc_services'
    when 'provider' then 'svc_providers'
    when 'provider_doc' then 'svc_provider_docs'
    when 'dispute' then 'svc_disputes'
    when 'settings' then 'svc_settings'
    when 'field' then 'svc_category_fields'
    when 'category_field' then 'svc_category_fields'
    when 'specialization' then 'svc_specializations'
    when 'notification' then 'svc_notifications'
    when 'order' then 'svc_orders'
    when 'job' then 'svc_jobs'
    when 'profile' then 'svc_profiles'
    when 'service_requirement' then 'svc_service_requirements'
    when 'service_area' then 'svc_service_areas'
    when 'commission' then 'svc_commissions'
    when 'commission_settlement' then 'svc_commission_settlements'
    when 'report' then 'svc_reports'
    when 'collection' then 'svc_collections'
    when 'local_post' then 'svc_local_posts'
    when 'banner' then 'svc_banners'
    when 'faq' then 'svc_faqs'
    when 'provider_specialization' then 'svc_provider_specializations'
    when 'offer' then 'svc_offers'
    when 'review' then 'svc_reviews'
    when 'job_listing' then 'svc_job_listings'
    when 'user_role' then 'svc_user_roles'
    when 'admin' then 'svc_admins'
    else case
           when to_regclass('public.' || lower(btrim(coalesce(p, '')))) is not null
             then lower(btrim(coalesce(p, '')))
           else p
         end
  end
$function$;

-- ============================================================
-- أ-2) svc_audit_write — بيمرّر الكيان على svc_audit_canonical
-- ============================================================
create or replace function public.svc_audit_write(
  p_action text, p_entity text, p_entity_id text,
  p_before jsonb default null, p_after jsonb default null, p_reason text default null
) returns void
language sql
security definer
set search_path to 'public', 'pg_temp'
as $function$
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), p_action, public.svc_audit_canonical(p_entity), p_entity_id,
          jsonb_strip_nulls(jsonb_build_object(
            'before', public.svc_mask_pii(p_before),
            'after',  public.svc_mask_pii(p_after),
            'reason', nullif(btrim(coalesce(p_reason, '')), ''))));
$function$;

-- ============================================================
-- أ-3) svc_admin_audit_list — فلترة وإخراج بالاسم الموحّد
-- ============================================================
create or replace function public.svc_admin_audit_list(
  p_entity text default null,
  p_entity_id text default null,
  p_from timestamptz default null,
  p_to timestamptz default null,
  p_limit integer default 50,
  p_offset integer default 0
) returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  lim int := least(greatest(coalesce(p_limit, 50), 1), 200);
  off int := greatest(coalesce(p_offset, 0), 0);
  ent text := public.svc_audit_canonical(p_entity);
  eid text := nullif(btrim(coalesce(p_entity_id, '')), '');
  total bigint;
begin
  perform public.svc_require_permission('audit.read');

  select count(*) into total
    from public.svc_audit a
   where (ent is null or public.svc_audit_canonical(a.entity) = ent)
     and (eid is null or a.entity_id = eid)
     and (p_from is null or a.created_at >= p_from)
     and (p_to   is null or a.created_at <= p_to);

  return jsonb_build_object(
    'total', total, 'limit', lim, 'offset', off,
    'rows', coalesce((
      select jsonb_agg(t) from (
        select a.id, a.actor, pf.full_name as actor_name, a.action,
               public.svc_audit_canonical(a.entity) as entity, a.entity as entity_raw,
               a.entity_id, a.meta->'before' as before, a.meta->'after' as after,
               a.meta->>'reason' as reason, a.meta, a.created_at
          from public.svc_audit a
          left join public.svc_profiles pf on pf.user_id = a.actor
         where (ent is null or public.svc_audit_canonical(a.entity) = ent)
           and (eid is null or a.entity_id = eid)
           and (p_from is null or a.created_at >= p_from)
           and (p_to   is null or a.created_at <= p_to)
         order by a.created_at desc, a.id desc
         limit lim offset off
      ) t), '[]'::jsonb));
end $function$;

-- ============================================================
-- ب-1) svc_admin_provider_review
-- ============================================================
create or replace function public.svc_admin_provider_review(
  p_provider uuid, p_ok boolean, p_note text default null, p_reason text default null
) returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare p public.svc_providers; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_admin();
  if p_ok then
    if not coalesce((public.svc_provider_requirements_status(p_provider) ->> 'ok')::boolean, true) then
      raise exception 'مستندات ناقصة: %',
        (select string_agg(distinct (x->>'doc_kind') || ' (' || (x->>'service') || ')', '، ')
           from jsonb_array_elements(public.svc_provider_requirements_status(p_provider) -> 'missing') x)
        using errcode = 'P0001';
    end if;
  end if;

  select to_jsonb(x) into before_row from public.svc_providers x where x.id = p_provider;

  update public.svc_providers
     set verification_status = case when p_ok then 'approved' else 'rejected' end,
         verification_note = p_note,
         verified_at = now(), verified_by = auth.uid(), updated_at = now()
   where id = p_provider returning * into p;
  if p.id is null then raise exception 'المزّود مش موجود' using errcode = 'P0001'; end if;

  perform public.svc_audit_write(case when p_ok then 'provider_approve' else 'provider_reject' end,
    'svc_providers', p_provider::text, before_row, to_jsonb(p), p_reason);
  return to_jsonb(p);
end $function$;

-- ============================================================
-- ب-2) svc_admin_doc_review
-- ============================================================
create or replace function public.svc_admin_doc_review(
  p_doc uuid, p_ok boolean, p_note text default null, p_reason text default null
) returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions'
as $function$
declare d public.svc_provider_docs; before_row jsonb;
begin
  perform public.svc_require_permission('users.verify');
  perform set_config('app.reason', coalesce(p_reason, p_note, ''), true);
  select * into d from public.svc_provider_docs where id = p_doc for update;
  if d.id is null then raise exception 'المستند مش موجود' using errcode = 'P0001'; end if;
  if p_ok is null then raise exception 'حدد القبول أو الرفض' using errcode = 'P0001'; end if;
  before_row := to_jsonb(d);
  update public.svc_provider_docs
     set status = case when p_ok then 'approved' else 'rejected' end,
         note = coalesce(p_note, note),
         reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_doc returning * into d;
  perform public.svc_audit_write(case when p_ok then 'provider_doc_approve' else 'provider_doc_reject' end,
    'svc_provider_docs', p_doc::text, before_row, to_jsonb(d), coalesce(p_reason, p_note));
  return jsonb_build_object('ok', true, 'doc_id', d.id, 'status', d.status);
end $function$;

-- ============================================================
-- ب-3) svc_admin_dispute_resolve
-- ============================================================
create or replace function public.svc_admin_dispute_resolve(
  p_id uuid, p_status text, p_decision text default null, p_reason text default null
) returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare d public.svc_disputes; o public.svc_orders; jid2 uuid; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_admin();
  if p_status not in ('resolved_refund','resolved_repair','resolved_reject') then
    raise exception 'قرار غير معروف' using errcode = 'P0001';
  end if;
  select * into d from public.svc_disputes where id = p_id for update;
  if d.id is null then raise exception 'النزاع مش موجود' using errcode = 'P0001'; end if;
  if d.status <> 'open' then
    raise exception 'النزاع ده محسوم قبل كده (%)', d.status using errcode = 'P0001';
  end if;
  before_row := to_jsonb(d);
  select * into o from public.svc_orders where id = d.order_id for update;
  -- النواة: القرار بيغيّر حالة الطلب بس. أي تسوية فلوس بتتحدد بعد مراجعة موديل الدفع.
  if p_status = 'resolved_refund' then
    update public.svc_orders set status = 'cancelled', cancelled_by = 'admin',
           cancel_reason = 'قرار الإدارة: إلغاء', updated_at = now() where id = o.id;
  elsif p_status = 'resolved_reject' then
    update public.svc_orders set status = 'completed', updated_at = now() where id = o.id;
  else
    update public.svc_orders set status = 'agreed', updated_at = now() where id = o.id;
  end if;
  if p_status = 'resolved_repair' then
    update public.svc_jobs set status = 'in_progress', updated_at = now()
     where order_id = o.id and status = 'scheduled' and started_at is not null
     returning id into jid2;
    if jid2 is not null then
      insert into public.svc_job_events(job_id, status, actor, actor_id, note)
      values (jid2, 'in_progress', 'admin', auth.uid(), 'رجوع للتنفيذ بعد قرار النزاع');
    end if;
  end if;
  update public.svc_disputes set status = p_status, decision = p_decision,
         decided_by = auth.uid(), decided_at = now() where id = d.id returning * into d;
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, auth.uid(), 'admin', 'قرار الإدارة: ' || coalesce(p_decision, p_status), 'system');
  perform public.svc_audit_write('dispute_resolve', 'svc_disputes', p_id::text,
    before_row, to_jsonb(d), p_reason);
  return to_jsonb(d);
end $function$;

-- ============================================================
-- ب-4) svc_open_dispute
-- ============================================================
create or replace function public.svc_open_dispute(p_order uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); o public.svc_orders;
        d public.svc_disputes; jid uuid; other uuid;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if not (o.resident_id = uid or (pid is not null and o.provider_id = pid)) then
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  if p_reason is null or btrim(p_reason) = '' then
    raise exception 'سبب الشكوى مطلوب' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.svc_disputes where order_id = o.id and status = 'open') then
    raise exception 'فيه نزاع مفتوح على الطلب ده بالفعل' using errcode = 'P0001';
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
end $function$;

-- ============================================================
-- ب-5) svc_dispute_attach_evidence
-- ============================================================
create or replace function public.svc_dispute_attach_evidence(p_dispute uuid, p_files jsonb)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare d public.svc_disputes; o public.svc_orders; uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id();
        item jsonb; norm jsonb := '[]'::jsonb; n int := 0; before_row jsonb;
begin
  select * into d from public.svc_disputes where id = p_dispute for update;
  if d.id is null then raise exception 'النزاع مش موجود' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = d.order_id;
  if not (public.svc_is_admin() or d.opened_by = uid or o.resident_id = uid
          or (pid is not null and o.provider_id = pid)) then
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  if d.status <> 'open' then
    raise exception 'النزاع مقفول — مينفعش تضيف أدلة' using errcode = 'P0001';
  end if;
  if p_files is null or jsonb_typeof(p_files) <> 'array' or jsonb_array_length(p_files) = 0 then
    raise exception 'لازم مرفق واحد على الأقل' using errcode = 'P0001';
  end if;
  before_row := to_jsonb(d);
  for item in select * from jsonb_array_elements(p_files) loop
    if jsonb_typeof(item) = 'string' then
      norm := norm || jsonb_build_object('path', btrim(item #>> '{}'), 'by', uid, 'at', now());
    elsif jsonb_typeof(item) = 'object' then
      norm := norm || (item || jsonb_build_object('by', uid, 'at', now()));
    else
      raise exception 'صيغة المرفق غير صحيحة' using errcode = 'P0001';
    end if;
    n := n + 1;
  end loop;
  update public.svc_disputes set evidence = coalesce(evidence, '[]'::jsonb) || norm where id = d.id;
  perform public.svc_audit_write('dispute_evidence', 'svc_disputes', d.id::text,
    before_row, jsonb_build_object('evidence', coalesce((select evidence from public.svc_disputes where id = d.id), '[]'::jsonb)),
    null);
  return jsonb_build_object('ok', true, 'added', n,
    'evidence_count', jsonb_array_length(coalesce((select evidence from public.svc_disputes where id = d.id), '[]'::jsonb)));
end $function$;

-- ============================================================
-- ب-6) svc_admin_settings_set — إصلاح: كان بيشير لأعمدة مش موجودة في svc_settings
--      (min_topup, min_payout, daily_topup_limit, max_balance, app_instapay)،
--      يعني الدالة كانت بتفشل على أي نداء. بقت بتحدّث الأعمدة الحقيقية بس.
-- ============================================================
create or replace function public.svc_admin_settings_set(p jsonb, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare s public.svc_settings; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_admin();
  select to_jsonb(x) into before_row from public.svc_settings x where x.id = 1;
  update public.svc_settings set
    provider_response_min = coalesce((p->>'provider_response_min')::int, provider_response_min),
    max_quote_targets     = coalesce((p->>'max_quote_targets')::int, max_quote_targets),
    max_counters          = coalesce((p->>'max_counters')::int, max_counters),
    auto_review_hours     = coalesce((p->>'auto_review_hours')::int, auto_review_hours),
    min_order_amount      = coalesce((p->>'min_order_amount')::numeric, min_order_amount),
    max_orders_per_day    = coalesce((p->>'max_orders_per_day')::int, max_orders_per_day),
    hide_test_data        = coalesce((p->>'hide_test_data')::boolean, hide_test_data),
    marketplace_enabled   = coalesce((p->>'marketplace_enabled')::boolean, marketplace_enabled),
    support_phone         = coalesce(p->>'support_phone', support_phone),
    updated_at = now()
  where id = 1 returning * into s;
  perform public.svc_audit_write('settings_update', 'svc_settings', '1', before_row, to_jsonb(s), p_reason);
  return to_jsonb(s);
end $function$;

-- ب-7) svc_admin_set_test_mode
-- ============================================================
create or replace function public.svc_admin_set_test_mode(p_hide boolean, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare before_row jsonb; after_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_admin();
  select to_jsonb(x) into before_row from public.svc_settings x where x.id = 1;
  update public.svc_settings set hide_test_data = p_hide, updated_at = now() where id = 1
   returning to_jsonb(svc_settings) into after_row;
  perform public.svc_audit_write('test_mode', 'svc_settings', '1', before_row, after_row, p_reason);
  return jsonb_build_object('ok', true, 'hide_test_data', p_hide);
end $function$;
