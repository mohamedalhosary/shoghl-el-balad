-- ================================================================
-- 230c_messages_admin.sql — نصوص لوحة الإدارة (كل svc_admin_* و svc_ops_*)
-- المصدر: تعريفات الإنتاج الحيّة (286 دالة) — pg_get_functiondef حرفي.
-- القاعدة: نص بس. مفيش منطق ولا توقيع ولا errcode اتغيّر. مفيش مفتاح ولا معرّف اتغيّر.
-- كل دالة: قايمة قبل/بعد، وبعدها التعريف الكامل.
-- الدوال اللي في ملفات الإصدار مش هنا — قايمتها في آخر 230d_messages_chat.sql.
-- ================================================================

-- القايمة:
--   1. svc_admin_account_activate(uuid,text)  (1 رسالة)
--   2. svc_admin_account_regenerate_code(uuid)  (2 رسالة)
--   3. svc_admin_agreement_publish(text,text,text)  (1 رسالة)
--   4. svc_admin_analytics(timestamp with time zone,timestamp with time zone)  (1 رسالة)
--   5. svc_admin_approve_deposit(uuid,text)  (2 رسالة)
--   6. svc_admin_approve_withdrawal(uuid,text)  (2 رسالة)
--   7. svc_admin_area_set_open(uuid,boolean,text)  (2 رسالة)
--   8. svc_admin_areas_autoclose(boolean)  (1 رسالة)
--   9. svc_admin_areas_autoclose_v2(boolean,text)  (2 رسالة)
--  10. svc_admin_banner_save(jsonb,text)  (2 رسالة)
--  11. svc_admin_category_media_clear(uuid,text,text)  (2 رسالة)
--  12. svc_admin_category_media_set(uuid,text,text,text)  (3 رسالة)
--  13. svc_admin_category_save(jsonb,text)  (2 رسالة)
--  14. svc_admin_cms_page_save(jsonb,text)  (2 رسالة)
--  15. svc_admin_collection_record(uuid,numeric,text,text,timestamp with time zone,text)  (10 رسالة)
--  16. svc_admin_collection_reverse(uuid,text)  (4 رسالة)
--  17. svc_admin_collection_review(uuid,boolean,text,text)  (3 رسالة)
--  18. svc_admin_commission_rule_publish(numeric,boolean,boolean,boolean,boolean,text,text)  (1 رسالة)
--  19. svc_admin_commission_set(numeric,numeric,timestamp with time zone,text)  (2 رسالة)
--  20. svc_admin_commission_settle(uuid,uuid[],text,text,text,text)  (5 رسالة)
--  21. svc_admin_commission_settlement_reverse(uuid,text)  (3 رسالة)
--  22. svc_admin_commission_status(uuid,text,text)  (6 رسالة)
--  23. svc_admin_commission_waive(uuid,text)  (3 رسالة)
--  24. svc_admin_contact_reveal_set(text,text)  (1 رسالة)
--  25. svc_admin_debt_exempt(uuid,integer,text)  (1 رسالة)
--  26. svc_admin_debt_policy_set(boolean,numeric,text,text)  (3 رسالة)
--  27. svc_admin_delete_test_row(text,uuid,text)  (11 رسالة)
--  28. svc_admin_dispute_resolve(uuid,text,text,text)  (3 رسالة)
--  29. svc_admin_doc_request(uuid,text,text,text)  (3 رسالة)
--  30. svc_admin_doc_review(uuid,boolean,text,text)  (2 رسالة)
--  31. svc_admin_event_save(jsonb,text)  (3 رسالة)
--  32. svc_admin_export(text,date,date)  (1 رسالة)
--  33. svc_admin_faq_save(jsonb,text)  (2 رسالة)
--  34. svc_admin_feature_flag_set(text,boolean,text)  (2 رسالة)
--  35. svc_admin_field_delete(uuid,text)  (1 رسالة)
--  36. svc_admin_field_save(jsonb,text)  (3 رسالة)
--  37. svc_admin_job_intervene(uuid,text,text)  (4 رسالة)
--  38. svc_admin_job_listing_save(jsonb)  (2 رسالة)
--  39. svc_admin_job_listing_set_status(uuid,text,text,text)  (1 رسالة)
--  40. svc_admin_ledger_reverse(uuid,text)  (4 رسالة)
--  41. svc_admin_local_post_save_v2(jsonb,text)  (4 رسالة)
--  42. svc_admin_local_post_set_status(uuid,text,text,text)  (1 رسالة)
--  43. svc_admin_mkt_category_save(jsonb,text)  (1 رسالة)
--  44. svc_admin_mkt_listing_set_status(uuid,text,text,text)  (2 رسالة)
--  45. svc_admin_mkt_seller_set(uuid,text,text)  (2 رسالة)
--  46. svc_admin_notify(jsonb,text,text,text)  (4 رسالة)
--  47. svc_admin_notify_template(jsonb,text,jsonb,text)  (2 رسالة)
--  48. svc_admin_objection_decide(uuid,boolean,text,numeric)  (3 رسالة)
--  49. svc_admin_order_intervene(uuid,text,text)  (5 رسالة)
--  50. svc_admin_payout_create(uuid,date,date)  (2 رسالة)
--  51. svc_admin_payout_set(uuid,text,text,text)  (2 رسالة)
--  52. svc_admin_penalty_cap_set(numeric,text)  (1 رسالة)
--  53. svc_admin_place_save(jsonb)  (1 رسالة)
--  54. svc_admin_place_suggestion_review(uuid,boolean,text)  (1 رسالة)
--  55. svc_admin_provider_review(uuid,boolean,text,text)  (2 رسالة)
--  56. svc_admin_purge_test_content(boolean,boolean)  (2 رسالة)
--  57. svc_admin_receivable_settle(uuid,boolean,text)  (2 رسالة)
--  58. svc_admin_refund_decide(uuid,boolean,text)  (2 رسالة)
--  59. svc_admin_refund_mark_paid(uuid,text)  (3 رسالة)
--  60. svc_admin_reject_deposit(uuid,text)  (3 رسالة)
--  61. svc_admin_reject_withdrawal(uuid,text)  (3 رسالة)
--  62. svc_admin_report_escalate(uuid,text)  (3 رسالة)
--  63. svc_admin_report_reply(uuid,text)  (2 رسالة)
--  64. svc_admin_report_resolve(uuid,text,text,text)  (3 رسالة)
--  65. svc_admin_reset_password(uuid)  (5 رسالة)
--  66. svc_admin_retention_extras(boolean)  (1 رسالة)
--  67. svc_admin_retention_run(boolean)  (1 رسالة)
--  68. svc_admin_review_moderate(uuid,boolean,text)  (2 رسالة)
--  69. svc_admin_service_area_set(uuid,uuid,text,text,text)  (1 رسالة)
--  70. svc_admin_service_media_clear(uuid,text,text)  (2 رسالة)
--  71. svc_admin_service_media_set(uuid,text,text,text)  (3 رسالة)
--  72. svc_admin_service_requirement_save(jsonb,text)  (1 رسالة)
--  73. svc_admin_service_save(jsonb,text)  (2 رسالة)
--  74. svc_admin_settings_patch(jsonb,text)  (2 رسالة)
--  75. svc_admin_specialization_save(jsonb,text)  (1 رسالة)
--  76. svc_admin_standing_set(uuid,uuid,jsonb,text)  (1 رسالة)
--  77. svc_admin_template_save(jsonb,text)  (2 رسالة)
--  78. svc_admin_tournament_save(jsonb,text)  (2 رسالة)
--  79. svc_admin_user_set_test(uuid,boolean,text)  (2 رسالة)
--  80. svc_admin_violation_confirm(uuid,text)  (2 رسالة)
--  81. svc_admin_violation_step(uuid,text,text,integer)  (9 رسالة)


-- ##############################################################
-- svc_admin_account_activate(uuid,text)
-- قبل:
--  1. الحساب مش موجود
-- بعد:
--  1. الحساب مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_account_activate(p_user uuid, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p public.svc_profiles;
begin
  perform public.svc_require_admin('ops');
  select * into p from public.svc_profiles where user_id = p_user;
  if p.user_id is null then raise exception 'الحساب مش موجود.' using errcode = 'P0001'; end if;

  update public.svc_profiles
     set account_status = 'active', verified_at = now(), verified_by = auth.uid(),
         verification_method = 'manual', updated_at = now()
   where user_id = p_user;

  delete from public.svc_account_verifications where user_id = p_user;

  perform public.svc_audit_write('account_activate', 'profile', p_user::text, null,
    jsonb_build_object('method', 'manual', 'reason', nullif(btrim(coalesce(p_reason,'')),'')),
    'تفعيل يدوي من الإدارة');

  return jsonb_build_object('ok', true, 'user_id', p_user, 'account_status', 'active',
                            'verification_method', 'manual');
end $function$

-- ##############################################################
-- svc_admin_account_regenerate_code(uuid)
-- قبل:
--  1. الحساب مش موجود
--  2. الحساب مفعّل بالفعل
-- بعد:
--  1. الحساب مش موجود.
--  2. الحساب مفعّل خلاص.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_account_regenerate_code(p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_code text; v_exp timestamptz; p public.svc_profiles;
begin
  perform public.svc_require_admin('ops');
  select * into p from public.svc_profiles where user_id = p_user;
  if p.user_id is null then raise exception 'الحساب مش موجود.' using errcode = 'P0001'; end if;
  if p.account_status = 'active' then
    raise exception 'الحساب مفعّل خلاص.' using errcode = 'P0001';
  end if;

  v_code := lpad((floor(random() * 1000000))::int::text, 6, '0');
  v_exp  := now() + interval '15 minutes';

  insert into public.svc_account_verifications(user_id, code, expires_at, attempts, created_at, created_by)
  values (p_user, v_code, v_exp, 0, now(), auth.uid())
  on conflict (user_id) do update
    set code = excluded.code, expires_at = excluded.expires_at,
        attempts = 0, created_at = now(), created_by = excluded.created_by;

  return jsonb_build_object('ok', true, 'user_id', p_user, 'verify_code', v_code,
                            'expires_at', v_exp, 'attempts', 0);
end $function$

-- ##############################################################
-- svc_admin_agreement_publish(text,text,text)
-- قبل:
--  1. نص الاتفاقية قصير
-- بعد:
--  1. نص الاتفاقية قصير. اكتبه كامل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_agreement_publish(p_kind text, p_version text, p_body text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_id uuid;
begin
  perform public.svc_require_permission('finance.settings');
  if length(btrim(coalesce(p_body,''))) < 20 then raise exception 'نص الاتفاقية قصير. اكتبه كامل.' using errcode='P0001'; end if;
  update public.svc_agreement_versions set is_current = false where kind = p_kind and is_current;
  insert into public.svc_agreement_versions(kind, version, body, body_hash, is_current, published_by)
  values (p_kind, p_version, p_body, md5(p_body), true, auth.uid()) returning svc_agreement_versions.id into v_id;
  perform public.svc_audit_write('agreement_publish','agreement', v_id::text, null, jsonb_build_object('kind', p_kind, 'version', p_version), null);
  return jsonb_build_object('ok', true, 'version_id', v_id);
end $function$

-- ##############################################################
-- svc_admin_analytics(timestamp with time zone,timestamp with time zone)
-- قبل:
--  1. الفترة غلط: البداية بعد النهاية
-- بعد:
--  1. الفترة غلط: البداية بعد النهاية.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_analytics(p_from timestamp with time zone DEFAULT NULL::timestamp with time zone, p_to timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_from timestamptz := coalesce(p_from, now() - interval '30 days');
  v_to   timestamptz := coalesce(p_to, now());
  hide boolean;
  n_orders int; n_cancelled int; n_completed int; n_open int;
  n_jobs int; n_jobs_done int; n_jobs_cancelled int;
  n_disputes int; n_disputes_open int;
  n_offers int; n_orders_with_offers int; n_accepted int;
  avg_first numeric; avg_done numeric;
  c_total numeric; c_due numeric; c_settled numeric; c_waived numeric; collected numeric;
  active_prov int; prov_with_offers int; prov_with_jobs int;
begin
  perform public.svc_require_permission('dashboard.read');
  if v_from > v_to then
    raise exception 'الفترة غلط: البداية بعد النهاية.' using errcode = 'P0001';
  end if;
  select hide_test_data into hide from public.svc_settings where id = 1;

  -- الطلبات
  select count(*),
         count(*) filter (where o.status = 'cancelled'),
         count(*) filter (where o.status = 'completed'),
         count(*) filter (where o.status not in ('draft','completed','cancelled'))
    into n_orders, n_cancelled, n_completed, n_open
    from public.svc_orders o
   where o.created_at between v_from and v_to and (not hide or not o.is_test);

  -- الشغلانات
  select count(*),
         count(*) filter (where j.status = 'completed'),
         count(*) filter (where j.status = 'cancelled')
    into n_jobs, n_jobs_done, n_jobs_cancelled
    from public.svc_jobs j
   where j.created_at between v_from and v_to and (not hide or not j.is_test);

  -- النزاعات
  select count(*), count(*) filter (where d.status = 'open')
    into n_disputes, n_disputes_open
    from public.svc_disputes d
   where d.created_at between v_from and v_to and (not hide or not d.is_test);

  -- العروض والتحويل
  select count(*), count(distinct q.order_id), count(*) filter (where q.status = 'accepted')
    into n_offers, n_orders_with_offers, n_accepted
    from public.svc_quotes q join public.svc_orders o2 on o2.id = q.order_id
   where q.created_at between v_from and v_to and (not hide or not o2.is_test);

  -- زمن أول عرض
  select round(avg(extract(epoch from (f.first_at - o.created_at)) / 60.0)::numeric, 1)
    into avg_first
    from (select order_id, min(created_at) as first_at from public.svc_quotes group by 1) f
    join public.svc_orders o on o.id = f.order_id
   where o.created_at between v_from and v_to;

  -- زمن الإتمام
  select round(avg(extract(epoch from (j.completed_at - j.created_at)) / 3600.0)::numeric, 1)
    into avg_done
    from public.svc_jobs j
   where j.status = 'completed' and j.completed_at between v_from and v_to;

  -- الفلوس
  select coalesce(sum(c.amount) filter (where c.status <> 'waived'), 0),
         coalesce(sum(c.amount) filter (where c.status in ('pending','invoiced')), 0),
         coalesce(sum(case when c.status = 'collected' then coalesce(c.settled_amount, c.amount) else 0 end), 0),
         coalesce(sum(c.amount) filter (where c.status = 'waived'), 0)
    into c_total, c_due, c_settled, c_waived
    from public.svc_commissions c
   where c.created_at between v_from and v_to;

  select coalesce(sum(r.amount), 0) into collected
    from public.svc_receipts r
   where r.issued_at between v_from and v_to and (not hide or not r.is_test);

  -- نشاط المزوّدين (أرقام مجمّعة بس)
  select count(*) into active_prov from public.svc_providers p
   where p.verification_status = 'approved' and p.is_available and (not hide or not p.is_test);
  select count(distinct q.provider_id) into prov_with_offers
    from public.svc_quotes q where q.created_at between v_from and v_to;
  select count(distinct j.provider_id) into prov_with_jobs
    from public.svc_jobs j where j.created_at between v_from and v_to;

  return jsonb_build_object(
    'ok', true,
    'from', v_from,
    'to', v_to,
    'hide_test_data', hide,

    'users', jsonb_build_object(
      'customers', (select count(*) from public.svc_profiles where role = 'resident' and (not hide or not is_test)),
      'providers', (select count(*) from public.svc_providers where (not hide or not is_test)),
      'providers_verified', (select count(*) from public.svc_providers where verification_status = 'approved' and (not hide or not is_test)),
      'new_customers', (select count(*) from public.svc_profiles where role = 'resident' and created_at between v_from and v_to),
      'new_providers', (select count(*) from public.svc_providers where created_at between v_from and v_to)
    ),

    'providers_by_area', coalesce((
      select jsonb_agg(jsonb_build_object('area', t.area, 'providers', t.cnt) order by t.cnt desc, t.area)
        from (select v.name_ar as area, count(distinct pa.provider_id) as cnt
                from public.svc_provider_areas pa
                join public.svc_villages v on v.id = pa.village_id
                join public.svc_providers p on p.id = pa.provider_id
               where p.verification_status = 'approved' and (not hide or not p.is_test)
               group by v.name_ar
               order by count(distinct pa.provider_id) desc, v.name_ar
               limit 20) t), '[]'::jsonb),

    'requests', jsonb_build_object(
      'total', n_orders,
      'open', n_open,
      'completed', n_completed,
      'cancelled', n_cancelled,
      'cancellation_rate', case when n_orders = 0 then 0 else round(n_cancelled::numeric / n_orders, 3) end,
      'by_status', coalesce((
        select jsonb_object_agg(s.status, s.cnt)
          from (select o.status, count(*) as cnt from public.svc_orders o
                 where o.created_at between v_from and v_to and (not hide or not o.is_test)
                 group by o.status) s), '{}'::jsonb),
      'by_category', coalesce((
        select jsonb_agg(jsonb_build_object('category', t.name, 'requests', t.cnt) order by t.cnt desc, t.name)
          from (select c.name_ar as name, count(*) as cnt
                  from public.svc_orders o join public.svc_categories c on c.id = o.category_id
                 where o.created_at between v_from and v_to and (not hide or not o.is_test)
                 group by c.name_ar order by count(*) desc, c.name_ar limit 15) t), '[]'::jsonb),
      'by_place', coalesce((
        select jsonb_agg(jsonb_build_object('place', t.name, 'requests', t.cnt) order by t.cnt desc, t.name)
          from (select v.name_ar as name, count(*) as cnt
                  from public.svc_orders o join public.svc_villages v on v.id = o.village_id
                 where o.created_at between v_from and v_to and (not hide or not o.is_test)
                 group by v.name_ar order by count(*) desc, v.name_ar limit 15) t), '[]'::jsonb)
    ),

    'offers', jsonb_build_object(
      'total', n_offers,
      'orders_with_offers', n_orders_with_offers,
      'accepted', n_accepted,
      'conversion_rate', case when n_orders = 0 then 0 else round(n_orders_with_offers::numeric / n_orders, 3) end,
      'acceptance_rate', case when n_offers = 0 then 0 else round(n_accepted::numeric / n_offers, 3) end,
      'avg_per_order', case when n_orders_with_offers = 0 then 0
                            else round(n_offers::numeric / n_orders_with_offers, 2) end
    ),

    'jobs', jsonb_build_object(
      'total', n_jobs,
      'completed', n_jobs_done,
      'cancelled', n_jobs_cancelled,
      'completion_rate', case when n_jobs = 0 then 0 else round(n_jobs_done::numeric / n_jobs, 3) end
    ),

    'disputes', jsonb_build_object(
      'total', n_disputes,
      'open_now', n_disputes_open,
      'rate', case when n_jobs = 0 then 0 else round(n_disputes::numeric / n_jobs, 3) end
    ),

    'timing', jsonb_build_object(
      'avg_first_offer_minutes', coalesce(avg_first, 0),
      'avg_completion_hours', coalesce(avg_done, 0)
    ),

    'money', jsonb_build_object(
      'collected_service_value', collected,
      'commission_charged', c_total,
      'commission_due', c_due,
      'commission_settled', c_settled,
      'commission_outstanding', greatest(c_due - c_settled, 0),
      'commission_waived', c_waived,
      'commission_rate_now', public.svc_commission_rate()
    ),

    'provider_activity', jsonb_build_object(
      'active_providers', active_prov,
      'providers_with_offers', prov_with_offers,
      'providers_with_jobs', prov_with_jobs,
      'avg_jobs_per_active_provider', case when active_prov = 0 then 0
                                           else round(n_jobs::numeric / active_prov, 2) end
    )
  );
end $function$

-- ##############################################################
-- svc_admin_approve_deposit(uuid,text)
-- قبل:
--  1. طلب الشحن مش موجود
--  2. الطلب ده اتراجع قبل كده (%)
-- بعد:
--  1. طلب الشحن مش موجود.
--  2. الطلب ده اتراجع قبل كده (%).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_approve_deposit(p_id uuid, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare d public.svc_wallet_deposits; bal numeric;
begin
  perform public.svc_wallet_guard();
  perform public.svc_require_permission('finance.collect_review');
  select * into d from public.svc_wallet_deposits where id = p_id for update;
  if d.id is null then raise exception 'طلب الشحن مش موجود.' using errcode = 'P0001'; end if;
  if d.status <> 'pending' then raise exception 'الطلب ده اتراجع قبل كده (%).', d.status using errcode = 'P0001'; end if;

  update public.svc_wallet_deposits
     set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
   where id = d.id;

  bal := public.svc_wallet_apply(d.user_id, 'deposit', 'credit', d.amount,
           'dep:' || d.id::text, 'deposit', d.id, coalesce(p_note, 'اعتماد شحن'));

  return jsonb_build_object('ok', true, 'deposit_id', d.id, 'balance', bal);
end $function$

-- ##############################################################
-- svc_admin_approve_withdrawal(uuid,text)
-- قبل:
--  1. طلب السحب مش موجود
--  2. الطلب ده اتراجع قبل كده (%)
-- بعد:
--  1. طلب السحب مش موجود.
--  2. الطلب ده اتراجع قبل كده (%).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_approve_withdrawal(p_id uuid, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare w public.svc_wallet_withdrawals; bal numeric;
begin
  perform public.svc_wallet_guard();
  perform public.svc_require_permission('finance.payouts');
  select * into w from public.svc_wallet_withdrawals where id = p_id for update;
  if w.id is null then raise exception 'طلب السحب مش موجود.' using errcode = 'P0001'; end if;
  if w.status <> 'pending' then raise exception 'الطلب ده اتراجع قبل كده (%).', w.status using errcode = 'P0001'; end if;

  -- الخصم الأول: لو الرصيد مش كافي بيفشل والطلب يفضل pending
  bal := public.svc_wallet_apply(w.user_id, 'withdrawal', 'debit', w.amount,
           'wd:' || w.id::text, 'withdrawal', w.id, coalesce(p_note, 'سحب معتمد'));

  update public.svc_wallet_withdrawals
     set status = 'paid', reviewed_by = auth.uid(), reviewed_at = now()
   where id = w.id;

  return jsonb_build_object('ok', true, 'withdrawal_id', w.id, 'balance', bal);
end $function$

-- ##############################################################
-- svc_admin_area_set_open(uuid,boolean,text)
-- قبل:
--  1. المنطقة مش موجودة
--  2. لازم تحدد الحالة: فتح ولا قفل
-- بعد:
--  1. المنطقة مش موجودة. اختار منطقة تانية.
--  2. حدّد الحالة: فتح ولا قفل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_area_set_open(p_area uuid, p_open boolean, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  a public.svc_areas;
  v_before jsonb;
  v_villages int := 0;
begin
  perform public.svc_require_permission('places.write');

  select * into a from public.svc_areas where id = p_area;
  if a is null then
    raise exception 'المنطقة مش موجودة. اختار منطقة تانية.' using errcode = 'P0001';
  end if;
  if p_open is null then
    raise exception 'حدّد الحالة: فتح ولا قفل.' using errcode = 'P0001';
  end if;

  v_before := jsonb_build_object('is_open', a.is_open);

  update public.svc_areas set is_open = p_open where id = a.id;

  -- القرى بتتبع مركزها: قفل المركز بيقفل قراه، وفتحه بيفتحها
  update public.svc_villages set is_open = p_open where area_id = a.id;
  get diagnostics v_villages = row_count;

  perform public.svc_audit_write('area_set_open', 'svc_areas', a.id::text, v_before,
    jsonb_build_object('is_open', p_open, 'villages_updated', v_villages),
    nullif(btrim(coalesce(p_reason, '')), ''));

  return jsonb_build_object(
    'ok', true,
    'area_id', a.id,
    'name_ar', a.name_ar,
    'is_open', p_open,
    'villages_updated', v_villages);
end $function$

-- ##############################################################
-- svc_admin_areas_autoclose(boolean)
-- قبل:
--  1. الغلق الحقيقي مقفول من الدالة دي — استخدم svc_admin_areas_autoclose_v2 مع نص التأكيد
-- بعد:
--  1. الغلق الحقيقي مش من هنا. استخدم الإغلاق الجماعي بنص التأكيد.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_areas_autoclose(p_dry_run boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  r record;
  v_rows jsonb := '[]'::jsonb;
  v_closed int := 0;
begin
  perform public.svc_require_permission('places.write');
  if p_dry_run is not true then
    raise exception 'الغلق الحقيقي مش من هنا. استخدم الإغلاق الجماعي بنص التأكيد.'
      using errcode = 'P0001';
  end if;

  for r in
    select a.id, a.name_ar, a.is_open, g.name_ar as gov,
           coalesce(pc.n, 0) as providers,
           greatest(pc.last_seen, oc.last_seen) as last_seen
      from public.svc_areas a
      left join public.svc_governorates g on g.id = a.governorate_id
      left join lateral (
        select count(*) as n, max(p.updated_at) as last_seen
          from public.svc_providers p
         where p.verification_status = 'approved' and not p.is_test
           and (p.area_id = a.id
                or p.village_id in (select v.id from public.svc_villages v where v.area_id = a.id))) pc on true
      left join lateral (
        select max(o.created_at) as last_seen
          from public.svc_orders o
         where o.area_id = a.id
            or o.village_id in (select v.id from public.svc_villages v where v.area_id = a.id)) oc on true
     where not a.is_test and a.kind in ('markaz', 'city')
     order by g.sort, g.name_ar, a.sort, a.name_ar
  loop
    v_rows := v_rows || jsonb_build_object(
      'area_id', r.id,
      'name_ar', r.name_ar,
      'governorate_name', r.gov,
      'providers_count', r.providers,
      'last_seen', r.last_seen,
      'will_close', (r.is_open and r.providers = 0),
      'message', case
                   when not r.is_open then 'مقفولة بالفعل'
                   when r.providers > 0 then null
                   else 'هتتقفل: مفيهاش ولا مزوّد نشط'
                 end);
  end loop;

  return v_rows;
end $function$

-- ##############################################################
-- svc_admin_areas_autoclose_v2(boolean,text)
-- قبل:
--  1. الدالة دي للمدير العام بس
--  2. التأكيد مطلوب: ابعت النص «أقفل المناطق» في p_confirm عشان الغلق ينفّذ
-- بعد:
--  1. الإجراء ده للمدير العام بس.
--  2. اكتب نص التأكيد «أقفل المناطق» في خانة التأكيد.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_areas_autoclose_v2(p_dry_run boolean DEFAULT true, p_confirm text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  r record;
  v_rows jsonb := '[]'::jsonb;
  v_closed int := 0;
begin
  perform public.svc_require_permission('places.write');
  if coalesce(public.svc_admin_level(), '') <> 'super' then
    raise exception 'الإجراء ده للمدير العام بس.' using errcode = 'P0001';
  end if;
  if p_dry_run is not true and coalesce(btrim(p_confirm), '') <> 'أقفل المناطق' then
    raise exception 'اكتب نص التأكيد «أقفل المناطق» في خانة التأكيد.'
      using errcode = 'P0001';
  end if;

  for r in
    select a.id, a.name_ar, a.is_open, g.name_ar as gov,
           coalesce(pc.n, 0) as providers,
           greatest(pc.last_seen, oc.last_seen) as last_seen
      from public.svc_areas a
      left join public.svc_governorates g on g.id = a.governorate_id
      left join lateral (
        select count(*) as n, max(p.updated_at) as last_seen
          from public.svc_providers p
         where p.verification_status = 'approved' and not p.is_test
           and (p.area_id = a.id
                or p.village_id in (select v.id from public.svc_villages v where v.area_id = a.id))) pc on true
      left join lateral (
        select max(o.created_at) as last_seen
          from public.svc_orders o
         where o.area_id = a.id
            or o.village_id in (select v.id from public.svc_villages v where v.area_id = a.id)) oc on true
     where not a.is_test and a.kind in ('markaz', 'city')
     order by g.sort, g.name_ar, a.sort, a.name_ar
  loop
    v_rows := v_rows || jsonb_build_object(
      'area_id', r.id,
      'name_ar', r.name_ar,
      'governorate_name', r.gov,
      'providers_count', r.providers,
      'last_seen', r.last_seen,
      'will_close', (r.is_open and r.providers = 0),
      'message', case
                   when not r.is_open then 'مقفولة بالفعل'
                   when r.providers > 0 then null
                   else 'هتتقفل: مفيهاش ولا مزوّد نشط'
                 end);

    if r.is_open and r.providers = 0 and not p_dry_run then
      update public.svc_areas set is_open = false where id = r.id;
      update public.svc_villages set is_open = false where area_id = r.id;
      v_closed := v_closed + 1;
    end if;
  end loop;

  if not p_dry_run and v_closed > 0 then
    perform public.svc_audit_write('areas_autoclose', 'svc_areas', null, null,
      jsonb_build_object('closed', v_closed), null);
  end if;

  return v_rows;
end $function$

-- ##############################################################
-- svc_admin_banner_save(jsonb,text)
-- قبل:
--  1. عنوان البانر مطلوب
--  2. البانر مش موجود
-- بعد:
--  1. اكتب عنوان البانر.
--  2. البانر مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_banner_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare bid uuid; old public.svc_banners;
begin
  perform public.svc_require_permission('cms.write');
  if coalesce(btrim(p->>'title'), '') = '' then raise exception 'اكتب عنوان البانر.' using errcode = 'P0001'; end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(p->>'id','') = '' then
    insert into public.svc_banners(title, image_path, link, placement, starts_at, ends_at, is_active, sort, created_by)
    values (p->>'title', p->>'image_path', p->>'link', coalesce(p->>'placement','home_top'),
            nullif(p->>'starts_at','')::timestamptz, nullif(p->>'ends_at','')::timestamptz,
            coalesce((p->>'is_active')::boolean, false), coalesce((p->>'sort')::int, 0), auth.uid())
    returning id into bid;
  else
    bid := (p->>'id')::uuid;
    select * into old from public.svc_banners where id = bid for update;
    if old.id is null then raise exception 'البانر مش موجود.' using errcode = 'P0001'; end if;
    update public.svc_banners set
      title = coalesce(p->>'title', title), image_path = coalesce(p->>'image_path', image_path),
      link = coalesce(p->>'link', link), placement = coalesce(p->>'placement', placement),
      starts_at = coalesce(nullif(p->>'starts_at','')::timestamptz, starts_at),
      ends_at = coalesce(nullif(p->>'ends_at','')::timestamptz, ends_at),
      is_active = coalesce((p->>'is_active')::boolean, is_active),
      sort = coalesce((p->>'sort')::int, sort)
     where id = bid;
  end if;
  perform public.svc_audit_write('banner_save', 'banner', bid::text,
    case when old.id is null then null else jsonb_build_object('is_active', old.is_active) end,
    jsonb_build_object('title', p->>'title', 'is_active', coalesce((p->>'is_active')::boolean, false)), p_reason);
  return jsonb_build_object('ok', true, 'id', bid);
end $function$

-- ##############################################################
-- svc_admin_category_media_clear(uuid,text,text)
-- قبل:
--  1. النوع لازم icon أو image
--  2. القسم مش موجود
-- بعد:
--  1. النوع لازم أيقونة أو صورة.
--  2. القسم مش موجود. اختار قسم تاني.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_category_media_clear(p_category uuid, p_kind text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c public.svc_categories; before jsonb; prev text;
begin
  perform public.svc_require_permission('catalog.write');
  if p_kind not in ('icon','image') then raise exception 'النوع لازم أيقونة أو صورة.' using errcode='P0001'; end if;
  select * into c from public.svc_categories where id = p_category for update;
  if c.id is null then raise exception 'القسم مش موجود. اختار قسم تاني.' using errcode='P0001'; end if;
  before := jsonb_build_object('icon', c.icon, 'image_url', c.image_url);

  if p_kind = 'image' then
    prev := c.image_url;
    update public.svc_categories set image_url = null where id = c.id;
  else
    prev := c.icon;
    update public.svc_categories set icon = null where id = c.id;
  end if;

  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_audit_write('category_media_clear', 'category', c.id::text, before,
    jsonb_build_object('kind', p_kind, 'cleared', prev), p_reason);
  return jsonb_build_object('ok', true, 'id', c.id, 'kind', p_kind, 'cleared', prev);
end $function$

-- ##############################################################
-- svc_admin_category_media_set(uuid,text,text,text)
-- قبل:
--  1. النوع لازم icon أو image
--  2. القسم مش موجود
--  3. الأيقونة فاضية
-- بعد:
--  1. النوع لازم أيقونة أو صورة.
--  2. القسم مش موجود. اختار قسم تاني.
--  3. الأيقونة فاضية. اختار أيقونة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_category_media_set(p_category uuid, p_kind text, p_value text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c public.svc_categories; before jsonb;
begin
  perform public.svc_require_permission('catalog.write');
  if p_kind not in ('icon','image') then raise exception 'النوع لازم أيقونة أو صورة.' using errcode='P0001'; end if;
  select * into c from public.svc_categories where id = p_category for update;
  if c.id is null then raise exception 'القسم مش موجود. اختار قسم تاني.' using errcode='P0001'; end if;
  before := jsonb_build_object('icon', c.icon, 'image_url', c.image_url);

  if p_kind = 'image' then
    perform public.svc_catalog_image_check(p_value);
    update public.svc_categories set image_url = btrim(p_value) where id = c.id;
  else
    if coalesce(btrim(p_value),'') = '' then raise exception 'الأيقونة فاضية. اختار أيقونة.' using errcode='P0001'; end if;
    if p_value like 'http%' or position('/' in p_value) > 0 then
      perform public.svc_catalog_image_check(p_value);
    end if;
    update public.svc_categories set icon = btrim(p_value) where id = c.id;
  end if;

  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_audit_write('category_media_set', 'category', c.id::text, before,
    jsonb_build_object('kind', p_kind, 'value', btrim(p_value)), p_reason);
  return jsonb_build_object('ok', true, 'id', c.id, 'kind', p_kind, 'value', btrim(p_value));
end $function$

-- ##############################################################
-- svc_admin_category_save(jsonb,text)
-- قبل:
--  1. القسم مش موجود
-- بعد:
--  1. القسم مش موجود. اختار قسم تاني.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_category_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c public.svc_categories; before_row jsonb; lbl text; st text; hid boolean; act boolean;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  lbl := lower(btrim(coalesce(p->>'status','')));

  if coalesce(p->>'id','') <> '' then
    select * into c from public.svc_categories where id = (p->>'id')::uuid;
    if c.id is null then raise exception 'القسم مش موجود. اختار قسم تاني.' using errcode='P0001'; end if;
    before_row := to_jsonb(c);
    st  := case when lbl in ('hidden','archived') then c.status else coalesce(p->>'status', c.status) end;
    hid := case when lbl = 'hidden'   then true
                when lbl = 'archived' then true
                else coalesce((p->>'is_hidden')::boolean, c.is_hidden) end;
    act := case when lbl = 'archived' then false
                else coalesce((p->>'is_active')::boolean, c.is_active) end;
    update public.svc_categories set
      name_ar = coalesce(p->>'name', name_ar),
      icon = coalesce(p->>'icon', icon),
      color = coalesce(p->>'color', color),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = act,
      status = st,
      description_ar = coalesce(p->>'description', description_ar),
      image_url = coalesce(p->>'image_url', image_url),
      is_hidden = hid,
      is_test = coalesce((p->>'is_test')::boolean, is_test),
      requires_verification = coalesce((p->>'requires_verification')::boolean, requires_verification),
      parent_id = case when p ? 'parent_id' then nullif(p->>'parent_id','')::uuid else parent_id end
     where id = (p->>'id')::uuid returning * into c;
  else
    st  := case when lbl in ('hidden','archived','') then 'coming_soon' else p->>'status' end;
    hid := case when lbl in ('hidden','archived') then true
                else coalesce((p->>'is_hidden')::boolean, false) end;
    act := case when lbl = 'archived' then false
                else coalesce((p->>'is_active')::boolean, true) end;
    insert into public.svc_categories(slug, name_ar, icon, color, sort, status, parent_id, description_ar,
                                     image_url, is_hidden, is_active, is_test)
    values (coalesce(p->>'slug','cat-'||substr(gen_random_uuid()::text,1,6)), p->>'name', p->>'icon', p->>'color',
            coalesce((p->>'sort')::int,100), st,
            nullif(p->>'parent_id','')::uuid, p->>'description', p->>'image_url', hid, act,
            coalesce((p->>'is_test')::boolean, false))
    returning * into c;
  end if;
  if c.id is null then raise exception 'القسم مش موجود. اختار قسم تاني.' using errcode='P0001'; end if;
  perform public.svc_audit_write('category_save', 'category', c.id::text, before_row, to_jsonb(c), p_reason);
  return to_jsonb(c);
end $function$

-- ##############################################################
-- svc_admin_cms_page_save(jsonb,text)
-- قبل:
--  1. الslug والعنوان مطلوبين
--  2. الصفحة مش موجودة
-- بعد:
--  1. اكتب العنوان والـslug.
--  2. الصفحة مش موجودة. ارجع للرئيسية.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_cms_page_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid; old public.svc_cms_pages; v_slug text := nullif(btrim(coalesce(p->>'slug','')), '');
begin
  perform public.svc_require_permission('cms.write');
  if v_slug is null or coalesce(btrim(p->>'title_ar'), '') = '' then
    raise exception 'اكتب العنوان والـslug.' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(p->>'id','') = '' then
    insert into public.svc_cms_pages(slug, title_ar, body, locale, status, publish_at, updated_by)
    values (v_slug, p->>'title_ar', coalesce(p->>'body',''), coalesce(p->>'locale','ar'),
            coalesce(p->>'status','draft'), nullif(p->>'publish_at','')::timestamptz, auth.uid())
    returning id into pid;
  else
    pid := (p->>'id')::uuid;
    select * into old from public.svc_cms_pages where id = pid for update;
    if old.id is null then raise exception 'الصفحة مش موجودة. ارجع للرئيسية.' using errcode = 'P0001'; end if;
    update public.svc_cms_pages set slug = v_slug, title_ar = coalesce(p->>'title_ar', title_ar),
      body = coalesce(p->>'body', body), status = coalesce(p->>'status', status),
      publish_at = coalesce(nullif(p->>'publish_at','')::timestamptz, publish_at),
      updated_by = auth.uid(), updated_at = now()
     where id = pid;
  end if;
  perform public.svc_audit_write('cms_page_save', 'cms_page', pid::text,
    case when old.id is null then null else jsonb_build_object('slug', old.slug, 'status', old.status) end,
    jsonb_build_object('slug', v_slug, 'status', coalesce(p->>'status','draft')), p_reason);
  return jsonb_build_object('ok', true, 'id', pid);
end $function$

-- ##############################################################
-- svc_admin_collection_record(uuid,numeric,text,text,timestamp with time zone,text)
-- قبل:
--  1. الشغلانة مش موجودة
--  2. مفيش عمولة مسجلة على الشغلانة دي
--  3. تسجيل التحصيل بعد إتمام الشغلانة
--  4. فيه نزاع مفتوح على الشغلانة — التحصيل موقوف لحد قرار الإدارة
--  5. العمولة مسجلة كمحصّلة بالفعل (%)
--  6. العمولة حالتها % — رجّعها لمستحقة الأول
--  7. طريقة دفع غير معروفة: %
--  8. المبلغ لازم يكون أكبر من صفر
--  9. الرقم لازم يكون قيمة العمولة المستحقة (%) مش المبلغ المحصّل من العميل. مبلغ العميل بيتسجل في تحصيل المزوّد.
--  10. تاريخ التحصيل مش ممكن يكون في المستقبل
-- بعد:
--  1. الشغلانة مش موجودة. ارجع لشغلاناتك.
--  2. مفيش عمولة على الشغلانة دي.
--  3. التحصيل بيتسجل بعد إتمام الشغلانة.
--  4. فيه نزاع مفتوح على الشغلانة. التحصيل موقوف لحد قرار الإدارة.
--  5. العمولة محصّلة خلاص (%).
--  6. العمولة حالتها %. رجّعها لمستحقة الأول.
--  7. طريقة الدفع % مش معروفة.
--  8. المبلغ لازم يبقى أكبر من صفر.
--  9. الرقم لازم يبقى العمولة المستحقة (%)، مش مبلغ العميل.
--  10. تاريخ التحصيل مينفعش يبقى في المستقبل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_collection_record(p_job uuid, p_amount numeric, p_method text, p_reference text DEFAULT NULL::text, p_collected_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j public.svc_jobs; c public.svc_commissions; cid uuid; amt numeric; at timestamptz; m text;
begin
  perform public.svc_require_permission('finance.collect_review');
  perform set_config('app.reason', coalesce(p_note, ''), true);

  select * into j from public.svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة. ارجع لشغلاناتك.' using errcode = 'P0001'; end if;
  select * into c from public.svc_commissions where job_id = j.id for update;
  if c.id is null then raise exception 'مفيش عمولة على الشغلانة دي.' using errcode = 'P0001'; end if;
  if j.status <> 'completed' then raise exception 'التحصيل بيتسجل بعد إتمام الشغلانة.' using errcode = 'P0001'; end if;
  if public.svc_dispute_open_for(j.id, j.order_id) then
    raise exception 'فيه نزاع مفتوح على الشغلانة. التحصيل موقوف لحد قرار الإدارة.' using errcode = 'P0001';
  end if;
  if c.status in ('collected','settled','partially_settled') then
    raise exception 'العمولة محصّلة خلاص (%).', c.status using errcode = 'P0001';
  end if;
  if c.status in ('waived','refunded') then
    raise exception 'العمولة حالتها %. رجّعها لمستحقة الأول.', c.status using errcode = 'P0001';
  end if;

  m := case when p_method in ('cash','instapay','vodafone_cash','bank_transfer','wallet','other')
            then p_method else null end;
  if m is null then raise exception 'طريقة الدفع % مش معروفة.', coalesce(p_method,'-') using errcode = 'P0001'; end if;

  amt := coalesce(p_amount, c.amount);
  if amt <= 0 then raise exception 'المبلغ لازم يبقى أكبر من صفر.' using errcode = 'P0001'; end if;
  if amt > c.amount then
    raise exception 'الرقم لازم يبقى العمولة المستحقة (%)، مش مبلغ العميل.',
      c.amount using errcode = 'P0001';
  end if;
  at := coalesce(p_collected_at, now());
  if at > now() then raise exception 'تاريخ التحصيل مينفعش يبقى في المستقبل.' using errcode = 'P0001'; end if;

  insert into public.svc_collections(job_id, order_id, provider_id, commission_id, amount, method, reference,
      proof_note, submitted_by, status, reviewed_by, reviewed_at, review_note, is_test, collected_at, source, recorded_by)
  values (j.id, j.order_id, j.provider_id, c.id, amt, m, p_reference, p_note, auth.uid(), 'approved',
          auth.uid(), now(), p_note, j.is_test, at, 'admin', auth.uid())
  returning id into cid;

  update public.svc_commissions set status = 'collected', collected_at = at where id = c.id;

  insert into public.svc_transactions(kind, job_id, order_id, provider_id, amount, direction, method, reference,
      idempotency_key, created_by)
  values ('commission', j.id, j.order_id, j.provider_id, amt, 'in', m, p_reference,
          'collection:' || cid, auth.uid())
  on conflict (idempotency_key) do nothing;

  perform public.svc_audit_write('collection_record', 'commission', c.id::text,
    jsonb_build_object('status', c.status, 'collected_at', c.collected_at),
    jsonb_build_object('status', 'collected', 'collected_at', at, 'amount', amt, 'method', m,
                       'reference', p_reference, 'collection_id', cid), p_note);

  perform public.svc_notify((select p.user_id from public.svc_providers p where p.id = j.provider_id),
    'finance', 'تم تسجيل تحصيل العمولة',
    'الإدارة سجّلت تحصيل عمولة ' || amt || ' جنيه على الشغلانة ' || j.code || '.', j.order_id);

  return jsonb_build_object('ok', true, 'collection_id', cid, 'commission_id', c.id,
    'status', 'collected', 'amount', amt, 'commission_amount', c.amount,
    'collected_at', at, 'job_code', j.code);
end $function$

-- ##############################################################
-- svc_admin_collection_reverse(uuid,text)
-- قبل:
--  1. سبب العكس مطلوب
--  2. التحصيل مش موجود
--  3. التحصيل مش قابل للعكس — حالته الحالية: %
--  4. العمولة اتسوّت بالفعل — لازم تعكس التسوية الأول
-- بعد:
--  1. اكتب سبب العكس.
--  2. التحصيل مش موجود.
--  3. التحصيل مش قابل للعكس (حالته: %).
--  4. العمولة اتسوّت. اعكس التسوية الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_collection_reverse(p_collection uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare col public.svc_collections; com public.svc_commissions;
begin
  perform public.svc_require_permission('finance.settlements');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'اكتب سبب العكس.' using errcode='P0001'; end if;
  select * into col from public.svc_collections where id = p_collection for update;
  if col.id is null then raise exception 'التحصيل مش موجود.' using errcode='P0001'; end if;
  if col.status not in ('pending','approved', 'void') then
    raise exception 'التحصيل مش قابل للعكس (حالته: %).', col.status using errcode='P0001';
  end if;
  if col.commission_id is not null then
    select * into com from public.svc_commissions where id = col.commission_id for update;
    if com.id is not null then
      if coalesce(com.settled_amount,0) > 0 or com.status in ('settled','partially_settled') then
        raise exception 'العمولة اتسوّت. اعكس التسوية الأول.' using errcode='P0001';
      end if;
      update public.svc_commissions set status = 'pending', collected_at = null where id = com.id;
    end if;
  end if;
  update public.svc_collections
     set status = 'reversed',
         review_note = coalesce(nullif(review_note,'') || ' | ', '') || 'عكس: ' || p_reason,
         reviewed_by = auth.uid(), reviewed_at = now()
   where id = col.id;
  perform set_config('app.reason', p_reason, true);
  perform public.svc_audit_write('collection_reverse', 'collection', col.id::text,
    jsonb_build_object('status', col.status, 'amount', col.amount),
    jsonb_build_object('status', 'reversed'), p_reason);
  return jsonb_build_object('ok', true, 'collection_id', col.id, 'status', 'reversed',
    'commission_id', col.commission_id, 'commission_status', 'pending');
end $function$

-- ##############################################################
-- svc_admin_collection_review(uuid,boolean,text,text)
-- قبل:
--  1. التحصيل مش موجود
--  2. التحصيل ده اتراجع قبل كده (%)
--  3. فيه نزاع مفتوح على الشغلانة — اعتماد التحصيل موقوف لحد قرار الإدارة
-- بعد:
--  1. التحصيل مش موجود.
--  2. التحصيل ده اتراجع قبل كده (%).
--  3. فيه نزاع مفتوح. اعتماد التحصيل موقوف لحد قرار الإدارة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_collection_review(p_id uuid, p_approve boolean, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c svc_collections;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('finance.collect_review');
  select * into c from svc_collections where id = p_id for update;
  if c.id is null then raise exception 'التحصيل مش موجود.' using errcode = 'P0001'; end if;
  if c.status <> 'pending' then raise exception 'التحصيل ده اتراجع قبل كده (%).', c.status using errcode = 'P0001'; end if;
  if p_approve and public.svc_dispute_open_for(c.job_id, c.order_id) then
    raise exception 'فيه نزاع مفتوح. اعتماد التحصيل موقوف لحد قرار الإدارة.' using errcode = 'P0001';
  end if;
  if p_approve then
    update svc_collections set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(), review_note = p_note where id = c.id;
    update svc_commissions set status = 'collected', collected_at = now()
     where id = c.commission_id and status <> 'collected';
    insert into svc_transactions(kind, job_id, order_id, provider_id, amount, direction, method, reference, idempotency_key, created_by)
    values ('commission', c.job_id, c.order_id, c.provider_id, c.amount, 'in', c.method, c.reference,
            'collection:' || c.id, auth.uid())
    on conflict (idempotency_key) do nothing;
    perform svc_notify(c.submitted_by, 'finance', 'تم اعتماد تحصيل العمولة', 'التحصيل بقيمة ' || c.amount || ' جنيه اتعتمد.', c.order_id);
  else
    update svc_collections set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(), review_note = p_note where id = c.id;
    perform svc_notify(c.submitted_by, 'finance', 'التحصيل اترفض', coalesce(p_note, 'راجع الإدارة.'), c.order_id);
  end if;
  return jsonb_build_object('ok', true, 'status', case when p_approve then 'approved' else 'rejected' end);
end $function$

-- ##############################################################
-- svc_admin_commission_rule_publish(numeric,boolean,boolean,boolean,boolean,text,text)
-- قبل:
--  1. اكتب سبب التغيير
-- بعد:
--  1. اكتب سبب التغيير.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_commission_rule_publish(p_rate numeric, p_include_travel boolean DEFAULT false, p_include_materials boolean DEFAULT false, p_include_taxes boolean DEFAULT false, p_include_payment_fees boolean DEFAULT false, p_payment_fee_bearer text DEFAULT 'platform'::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v int; nid uuid;
begin
  perform public.svc_require_permission('finance.settings');
  if coalesce(btrim(p_reason),'') = '' then raise exception 'اكتب سبب التغيير.' using errcode='P0001'; end if;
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
end $function$

-- ##############################################################
-- svc_admin_commission_set(numeric,numeric,timestamp with time zone,text)
-- قبل:
--  1. نسبة العمولة لازم تكون بين 0 و 1
--  2. نسبة ما بعد الفترة لازم بين 0 و 1
-- بعد:
--  1. نسبة العمولة من 0 لـ1.
--  2. نسبة ما بعد الفترة من 0 لـ1.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_commission_set(p_rate numeric, p_after numeric DEFAULT NULL::numeric, p_promo_until timestamp with time zone DEFAULT NULL::timestamp with time zone, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('finance.settings');
  if p_rate is null or p_rate < 0 or p_rate > 1 then raise exception 'نسبة العمولة من 0 لـ1.' using errcode = 'P0001'; end if;
  if p_after is not null and (p_after < 0 or p_after > 1) then raise exception 'نسبة ما بعد الفترة من 0 لـ1.' using errcode = 'P0001'; end if;
  update svc_settings set commission_rate = p_rate,
    commission_rate_after = coalesce(p_after, commission_rate_after),
    commission_promo_until = coalesce(p_promo_until, commission_promo_until), updated_at = now()
   where id = 1;
  return jsonb_build_object('ok', true, 'rate', svc_commission_rate());
end $function$

-- ##############################################################
-- svc_admin_commission_settle(uuid,uuid[],text,text,text,text)
-- قبل:
--  1. نوع الدفع لازم manual أو gateway
--  2. تسوية البوابة لازم يكون معاها مرجع العملية
--  3. المزوّد مش موجود
--  4. كل العمولات المستحقة موقوفة بسبب نزاع مفتوح — التسوية بتتفك بعد قرار الإدارة
--  5. مفيش عمولات محصّلة مستحقة للمزوّد ده
-- بعد:
--  1. نوع الدفع لازم يدوي أو بوابة.
--  2. تسوية البوابة محتاجة مرجع العملية.
--  3. المزوّد مش موجود.
--  4. كل المستحقات موقوفة بنزاع مفتوح. التسوية بعد قرار الإدارة.
--  5. مفيش عمولات محصّلة مستحقة للمزوّد ده.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_commission_settle(p_provider uuid, p_commission_ids uuid[] DEFAULT NULL::uuid[], p_method text DEFAULT 'manual'::text, p_reference text DEFAULT NULL::text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare sid uuid; sno text; total numeric := 0; cnt int := 0; ids uuid[] := '{}'; r record; pr public.svc_providers;
begin
  perform public.svc_require_permission('finance.settlements');
  if p_method not in ('manual','gateway') then raise exception 'نوع الدفع لازم يدوي أو بوابة.' using errcode = 'P0001'; end if;
  if p_method = 'gateway' and coalesce(btrim(p_reference), '') = '' then
    raise exception 'تسوية البوابة محتاجة مرجع العملية.' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, p_note, ''), true);
  select * into pr from public.svc_providers where id = p_provider;
  if pr.id is null then raise exception 'المزوّد مش موجود.' using errcode = 'P0001'; end if;

  for r in
    select c.* from public.svc_commissions c
     where c.provider_id = p_provider
       and c.status in ('collected','partially_settled')
       and c.amount > c.settled_amount
       and (p_commission_ids is null or c.id = any(p_commission_ids))
       and not exists (select 1 from public.svc_disputes d where d.status = 'open' and (d.job_id = c.job_id or d.order_id = c.order_id))
     order by c.created_at
     for update
  loop
    total := total + (r.amount - r.settled_amount);
    cnt := cnt + 1;
    ids := ids || r.id;
  end loop;
  if cnt = 0 then
    if exists (select 1 from public.svc_commissions c where c.provider_id = p_provider
                and c.status in ('collected','partially_settled') and c.amount > c.settled_amount) then
      raise exception 'كل المستحقات موقوفة بنزاع مفتوح. التسوية بعد قرار الإدارة.' using errcode = 'P0001';
    end if;
    raise exception 'مفيش عمولات محصّلة مستحقة للمزوّد ده.' using errcode = 'P0001';
  end if;

  sno := 'ST-' || to_char(now(), 'YYMMDD') || '-' || substr(md5(random()::text), 1, 6);
  insert into public.svc_commission_settlements(settlement_no, provider_id, amount, method, reference, note, is_test)
  values (sno, p_provider, total, p_method, p_reference, p_note, pr.is_test)
  returning id into sid;

  insert into public.svc_commission_settlement_items(settlement_id, commission_id, amount)
  select sid, c.id, c.amount - c.settled_amount from public.svc_commissions c where c.id = any(ids);

  update public.svc_commissions c
     set settled_amount = c.amount,
         status = 'settled',
         settled_at = now()
   where c.id = any(ids);

  perform public.svc_audit_write('commission_settle', 'commission_settlement', sid::text, null,
    jsonb_build_object('provider_id', p_provider, 'amount', total, 'items', cnt, 'method', p_method,
                       'reference', p_reference, 'settlement_no', sno), coalesce(p_reason, p_note));

  perform public.svc_notify(pr.user_id, 'finance', 'تم تسوية حساب العمولة',
    'اتسجلت تسوية ' || sno || ' بمبلغ ' || total || ' جنيه (' || cnt || ' عمولة).', null);

  return jsonb_build_object('ok', true, 'settlement_id', sid, 'settlement_no', sno, 'amount', total,
    'items', cnt, 'method', p_method, 'status', 'recorded');
end $function$

-- ##############################################################
-- svc_admin_commission_settlement_reverse(uuid,text)
-- قبل:
--  1. السبب مطلوب
--  2. التسوية مش موجودة
--  3. التسوية معكوسة بالفعل
-- بعد:
--  1. اكتب السبب.
--  2. التسوية مش موجودة.
--  3. التسوية معكوسة خلاص.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_commission_settlement_reverse(p_settlement uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_commission_settlements; cnt int := 0;
begin
  perform public.svc_require_permission('finance.settlements');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'اكتب السبب.' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_reason, true);
  select * into s from public.svc_commission_settlements where id = p_settlement for update;
  if s.id is null then raise exception 'التسوية مش موجودة.' using errcode = 'P0001'; end if;
  if s.status = 'reversed' then raise exception 'التسوية معكوسة خلاص.' using errcode = 'P0001'; end if;

  update public.svc_commission_settlement_items set status = 'reversed' where settlement_id = s.id and status = 'active';
  get diagnostics cnt = row_count;

  update public.svc_commissions c
     set settled_amount = 0, status = 'collected', settled_at = null
   where c.id in (select i.commission_id from public.svc_commission_settlement_items i where i.settlement_id = s.id);

  update public.svc_commission_settlements
     set status = 'reversed', updated_at = now(), note = coalesce(note, '') || ' | عكس: ' || p_reason
   where id = s.id;

  perform public.svc_audit_write('commission_settlement_reverse', 'commission_settlement', s.id::text,
    jsonb_build_object('status', s.status, 'amount', s.amount),
    jsonb_build_object('status', 'reversed', 'items', cnt), p_reason);

  return jsonb_build_object('ok', true, 'settlement_id', s.id, 'status', 'reversed', 'items', cnt);
end $function$

-- ##############################################################
-- svc_admin_commission_status(uuid,text,text)
-- قبل:
--  1. السبب مطلوب
--  2. العمولة مش موجودة
--  3. حالة غير مسموحة: % (المسموح: waived / collected / pending)
--  4. العمولة اتسوّت — لازم عكس التسوية الأول
--  5. العمولة معفاة بالفعل
--  6. الإرجاع لمستحقة بيكون للعمولات المعفاة بس (الحالة الحالية %)
-- بعد:
--  1. اكتب السبب.
--  2. مفيش عمولة على الشغلانة دي.
--  3. الحالة % مش مسموحة. المسموح: معفاة أو محصّلة أو مستحقة.
--  4. العمولة اتسوّت. اعكس التسوية الأول.
--  5. العمولة معفاة خلاص.
--  6. الإرجاع للمعفاة بس. الحالة الحالية %.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_commission_status(p_id uuid, p_status text, p_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c public.svc_commissions;
begin
  perform public.svc_require_permission('finance.settings');
  if coalesce(btrim(p_note), '') = '' then raise exception 'اكتب السبب.' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_note, true);
  select * into c from public.svc_commissions where id = p_id for update;
  if c.id is null then raise exception 'مفيش عمولة على الشغلانة دي.' using errcode = 'P0001'; end if;
  if p_status not in ('waived','collected','pending', 'void') then
    raise exception 'الحالة % مش مسموحة. المسموح: معفاة أو محصّلة أو مستحقة.', p_status using errcode = 'P0001';
  end if;
  if c.status in ('settled','partially_settled') and p_status <> 'collected' then
    raise exception 'العمولة اتسوّت. اعكس التسوية الأول.' using errcode = 'P0001';
  end if;
  if p_status = 'waived' and c.status = 'waived' then
    raise exception 'العمولة معفاة خلاص.' using errcode = 'P0001';
  end if;
  if p_status in ('collected','pending') and c.status <> 'waived' then
    raise exception 'الإرجاع للمعفاة بس. الحالة الحالية %.', c.status using errcode = 'P0001';
  end if;

  update public.svc_commissions set status = p_status where id = c.id;

  perform public.svc_audit_write('commission_status', 'commission', c.id::text,
    jsonb_build_object('status', c.status), jsonb_build_object('status', p_status, 'note', p_note), p_note);

  if p_status = 'waived' then
    perform public.svc_notify((select p.user_id from public.svc_providers p where p.id = c.provider_id),
      'finance', 'تم إعفاء عمولة', 'الإدارة أعفت عمولة قيمتها ' || c.amount || ' جنيه.', c.order_id);
  end if;

  return jsonb_build_object('ok', true, 'id', c.id, 'from', c.status, 'status', p_status, 'amount', c.amount);
end $function$

-- ##############################################################
-- svc_admin_commission_waive(uuid,text)
-- قبل:
--  1. السبب مطلوب
--  2. العمولة مش موجودة
--  3. العمولة اتحصلت — اعمل قيد عكسي
-- بعد:
--  1. اكتب السبب.
--  2. مفيش عمولة على الشغلانة دي.
--  3. العمولة اتحصلت. اعمل قيد عكسي.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_commission_waive(p_commission uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare c public.svc_commissions;
begin
  perform public.svc_require_permission('finance.settings');
  if p_reason is null or btrim(p_reason) = '' then raise exception 'اكتب السبب.' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_reason, true);
  select * into c from public.svc_commissions where id = p_commission for update;
  if c.id is null then raise exception 'مفيش عمولة على الشغلانة دي.' using errcode = 'P0001'; end if;
  if c.status = 'collected' then raise exception 'العمولة اتحصلت. اعمل قيد عكسي.' using errcode = 'P0001'; end if;
  update public.svc_commissions set status = 'waived' where id = c.id;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'commission_waive', 'commission', c.id::text,
          jsonb_build_object('before', jsonb_build_object('status', c.status, 'amount', c.amount),
                             'after', jsonb_build_object('status', 'waived')));
  return jsonb_build_object('ok', true, 'status', 'waived');
end $function$

-- ##############################################################
-- svc_admin_contact_reveal_set(text,text)
-- قبل:
--  1. القيمة والسبب مطلوبين
-- بعد:
--  1. اكتب القيمة والسبب.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_contact_reveal_set(p_at text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare b text;
begin
  perform public.svc_require_permission('finance.settings');
  if p_at not in ('confirmed','accepted') or coalesce(btrim(p_reason),'') = '' then raise exception 'اكتب القيمة والسبب.' using errcode='P0001'; end if;
  select contact_reveal_at into b from public.svc_settings where id = 1;
  update public.svc_settings set contact_reveal_at = p_at, updated_at = now() where id = 1;
  perform public.svc_audit_write('contact_reveal','settings','1', jsonb_build_object('at', b), jsonb_build_object('at', p_at), p_reason);
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_admin_debt_exempt(uuid,integer,text)
-- قبل:
--  1. السبب مطلوب والمدة من ١ لـ٩٠ يوم
-- بعد:
--  1. اكتب السبب، والمدة من ١ لـ٩٠ يوم.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_debt_exempt(p_provider uuid, p_days integer, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('finance.settings');
  if coalesce(btrim(p_reason),'') = '' or p_days is null or p_days <= 0 or p_days > 90 then
    raise exception 'اكتب السبب، والمدة من ١ لـ٩٠ يوم.' using errcode='P0001'; end if;
  insert into public.svc_debt_exemptions(provider_id, until_at, reason, created_by)
  values (p_provider, now() + make_interval(days => p_days), p_reason, auth.uid());
  perform public.svc_audit_write('debt_exempt','provider', p_provider::text, null, jsonb_build_object('days', p_days), p_reason);
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_admin_debt_policy_set(boolean,numeric,text,text)
-- قبل:
--  1. اكتب سبب التغيير
--  2. الحد غير صحيح
--  3. السياسة لازم تتكتب وتتعلن قبل التفعيل
-- بعد:
--  1. اكتب سبب التغيير.
--  2. الحد غلط. راجع الرقم.
--  3. اكتب السياسة وأعلنها قبل التفعيل.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_debt_policy_set(p_enabled boolean, p_limit numeric, p_note text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare b jsonb;
begin
  perform public.svc_require_permission('finance.settings');
  if coalesce(btrim(p_reason),'') = '' then raise exception 'اكتب سبب التغيير.' using errcode='P0001'; end if;
  if p_limit is null or p_limit < 0 then raise exception 'الحد غلط. راجع الرقم.' using errcode='P0001'; end if;
  if p_enabled and coalesce(btrim(p_note),'') = '' then
    raise exception 'اكتب السياسة وأعلنها قبل التفعيل.' using errcode='P0001'; end if;
  select jsonb_build_object('enabled', debt_limit_enabled, 'limit', debt_limit, 'note', debt_policy_note) into b from public.svc_settings where id = 1;
  update public.svc_settings set debt_limit_enabled = p_enabled, debt_limit = p_limit, debt_policy_note = p_note, updated_at = now() where id = 1;
  perform public.svc_audit_write('debt_policy','settings','1', b, jsonb_build_object('enabled', p_enabled,'limit', p_limit,'note', p_note), p_reason);
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_admin_delete_test_row(text,uuid,text)
-- قبل:
--  1. النوع لازم category أو service
--  2. المعرّف مطلوب
--  3. القسم مش موجود
--  4. مش مسموح: القسم ده مش صف اختبار (is_test = false)
--  5. مش مسموح: فيه % قسم جوه الشجرة مش صف اختبار
--  6. مش مسموح: % مقدم خدمة مربوطين بالقسم
--  7. مش مسموح: فيه % طلب مربوط، امسح الطلبات الأول
--  8. الخدمة مش موجودة
--  9. مش مسموح: الخدمة دي مش صف اختبار (is_test = false)
--  10. مش مسموح: فيه % طلب مربوط بالخدمة
--  11. مش مسموح: فيه % شغل مربوط بالخدمة
-- بعد:
--  1. النوع لازم قسم أو خدمة.
--  2. المعرّف مطلوب.
--  3. القسم مش موجود. اختار قسم تاني.
--  4. القسم ده مش صف اختبار. المسح للتجريبي بس.
--  5. فيه % قسم جوه الشجرة مش تجريبي. امسحهم الأول.
--  6. فيه % مزوّد مربوطين بالقسم. فكّهم الأول.
--  7. فيه % طلب مربوط. امسح الطلبات الأول.
--  8. الخدمة مش موجودة. اختار خدمة تانية.
--  9. الخدمة دي مش صف اختبار. المسح للتجريبي بس.
--  10. فيه % طلب مربوط بالخدمة. امسحهم الأول.
--  11. فيه % شغلانة مربوطة بالخدمة. امسحهم الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_delete_test_row(p_kind text, p_id uuid, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  k text := lower(btrim(coalesce(p_kind, '')));
  before_row jsonb;
  cats uuid[] := '{}';
  svcs uuid[] := '{}';
  paths text[] := '{}';
  u text;
  n_bad int := 0;
  n_prov int := 0;
  n_orders int := 0;
  n_jobs int := 0;
  n_services int := 0;
  n_cats int := 0;
  n_storage int := 0;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_permission('catalog.write');

  if k not in ('category', 'service') then
    raise exception 'النوع لازم قسم أو خدمة.' using errcode = 'P0001';
  end if;
  if p_id is null then
    raise exception 'المعرّف مطلوب.' using errcode = 'P0001';
  end if;

  if k = 'category' then
    select to_jsonb(c) into before_row from public.svc_categories c where c.id = p_id;
    if before_row is null then raise exception 'القسم مش موجود. اختار قسم تاني.' using errcode = 'P0001'; end if;
    if coalesce((before_row->>'is_test')::boolean, false) is not true then
      raise exception 'القسم ده مش صف اختبار. المسح للتجريبي بس.' using errcode = 'P0001';
    end if;

    with recursive t as (
      select id from public.svc_categories where id = p_id
      union all
      select c.id from public.svc_categories c join t on c.parent_id = t.id
    )
    select coalesce(array_agg(id), '{}') into cats from t;

    select count(*) into n_bad
      from public.svc_categories
     where id = any(cats) and coalesce(is_test, false) = false;
    if n_bad > 0 then
      raise exception 'فيه % قسم جوه الشجرة مش تجريبي. امسحهم الأول.', n_bad using errcode = 'P0001';
    end if;

    select count(*) into n_prov from public.svc_providers where category_id = any(cats);
    if n_prov > 0 then
      raise exception 'فيه % مزوّد مربوطين بالقسم. فكّهم الأول.', n_prov using errcode = 'P0001';
    end if;

    select coalesce(array_agg(id), '{}') into svcs
      from public.svc_services where category_id = any(cats);

    select count(*) into n_orders
      from public.svc_orders
     where category_id = any(cats) or service_id = any(svcs);
    if n_orders > 0 then
      raise exception 'فيه % طلب مربوط. امسح الطلبات الأول.', n_orders using errcode = 'P0001';
    end if;

    for u in select image_url from public.svc_categories
              where id = any(cats) and coalesce(btrim(image_url), '') <> '' loop
      if position('/storage/v1/object/public/svc-catalog-images/' in u) > 0 then
        paths := paths || split_part(u, '/storage/v1/object/public/svc-catalog-images/', 2);
      elsif u not like 'http%' then
        paths := paths || ltrim(u, '/');
      end if;
    end loop;

    if array_length(paths, 1) > 0 then
      perform set_config('storage.allow_delete_query', 'true', true);
      delete from storage.objects
       where bucket_id = 'svc-catalog-images' and name = any(paths);
      get diagnostics n_storage = row_count;
    end if;

    delete from public.svc_services
     where id = any(svcs) and coalesce(is_test, false);
    get diagnostics n_services = row_count;

    delete from public.svc_categories where id = any(cats);
    get diagnostics n_cats = row_count;

    perform public.svc_audit_write('test_row_delete', 'category', p_id::text, before_row,
      jsonb_build_object('deleted_categories', n_cats,
                         'deleted_services', n_services,
                         'deleted_storage_objects', n_storage,
                         'storage_paths', to_jsonb(paths)),
      p_reason);

    return jsonb_build_object('ok', true, 'kind', 'category', 'id', p_id,
      'deleted', jsonb_build_object('categories', n_cats,
                                    'services', n_services,
                                    'storage_objects', n_storage));
  end if;

  -- service
  select to_jsonb(s) into before_row from public.svc_services s where s.id = p_id;
  if before_row is null then raise exception 'الخدمة مش موجودة. اختار خدمة تانية.' using errcode = 'P0001'; end if;
  if coalesce((before_row->>'is_test')::boolean, false) is not true then
    raise exception 'الخدمة دي مش صف اختبار. المسح للتجريبي بس.' using errcode = 'P0001';
  end if;

  select count(*) into n_orders from public.svc_orders where service_id = p_id;
  if n_orders > 0 then
    raise exception 'فيه % طلب مربوط بالخدمة. امسحهم الأول.', n_orders using errcode = 'P0001';
  end if;

  select count(*) into n_jobs from public.svc_jobs where service_id = p_id;
  if n_jobs > 0 then
    raise exception 'فيه % شغلانة مربوطة بالخدمة. امسحهم الأول.', n_jobs using errcode = 'P0001';
  end if;

  for u in select image_url from public.svc_services
            where id = p_id and coalesce(btrim(image_url), '') <> '' loop
    if position('/storage/v1/object/public/svc-catalog-images/' in u) > 0 then
      paths := paths || split_part(u, '/storage/v1/object/public/svc-catalog-images/', 2);
    elsif u not like 'http%' then
      paths := paths || ltrim(u, '/');
    end if;
  end loop;

  if array_length(paths, 1) > 0 then
    perform set_config('storage.allow_delete_query', 'true', true);
    delete from storage.objects
     where bucket_id = 'svc-catalog-images' and name = any(paths);
    get diagnostics n_storage = row_count;
  end if;

  delete from public.svc_services where id = p_id;
  get diagnostics n_services = row_count;

  perform public.svc_audit_write('test_row_delete', 'service', p_id::text, before_row,
    jsonb_build_object('deleted_services', n_services,
                       'deleted_storage_objects', n_storage,
                       'storage_paths', to_jsonb(paths)),
    p_reason);

  return jsonb_build_object('ok', true, 'kind', 'service', 'id', p_id,
    'deleted', jsonb_build_object('categories', 0,
                                  'services', n_services,
                                  'storage_objects', n_storage));
end $function$

-- ##############################################################
-- svc_admin_dispute_resolve(uuid,text,text,text)
-- قبل:
--  1. قرار غير معروف
--  2. النزاع مش موجود
--  3. النزاع ده محسوم قبل كده (%)
-- بعد:
--  1. القرار مش معروف. اختار قرار من القايمة.
--  2. النزاع مش موجود.
--  3. النزاع ده محسوم قبل كده (%).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_dispute_resolve(p_id uuid, p_status text, p_decision text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare d public.svc_disputes; o public.svc_orders; jid2 uuid; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_admin();
  if p_status not in ('resolved_refund','resolved_repair','resolved_reject') then
    raise exception 'القرار مش معروف. اختار قرار من القايمة.' using errcode = 'P0001';
  end if;
  select * into d from public.svc_disputes where id = p_id for update;
  if d.id is null then raise exception 'النزاع مش موجود.' using errcode = 'P0001'; end if;
  if d.status <> 'open' then
    raise exception 'النزاع ده محسوم قبل كده (%).', d.status using errcode = 'P0001';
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
end $function$

-- ##############################################################
-- svc_admin_doc_request(uuid,text,text,text)
-- قبل:
--  1. وضّح المستند المطلوب
--  2. المزوّد مش موجود
--  3. نوع مستند غير معروف: %
-- بعد:
--  1. وضّح المستند المطلوب.
--  2. المزوّد مش موجود.
--  3. نوع المستند % مش معروف.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_doc_request(p_provider uuid, p_kind text, p_note text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pr public.svc_providers; did uuid; old text;
begin
  perform public.svc_require_permission('users.verify');
  if coalesce(btrim(p_note), '') = '' then raise exception 'وضّح المستند المطلوب.' using errcode = 'P0001'; end if;
  perform set_config('app.reason', coalesce(p_reason, p_note), true);
  select * into pr from public.svc_providers where id = p_provider for update;
  if pr.id is null then raise exception 'المزوّد مش موجود.' using errcode = 'P0001'; end if;
  if p_kind not in ('id_front','id_back','selfie','reference','license','certificate','commercial_register',
                    'address_proof','medical_license','lawyer_license','security_license','vet_license') then
    raise exception 'نوع المستند % مش معروف.', p_kind using errcode = 'P0001';
  end if;
  old := pr.verification_status;
  insert into public.svc_provider_docs(provider_id, kind, file_path, status, note, is_test)
  values (pr.id, p_kind, null, 'requested', p_note, pr.is_test)
  returning id into did;
  if pr.verification_status in ('draft','pending','rejected') then
    update public.svc_providers set verification_status = 'needs_docs' where id = pr.id;
  end if;
  perform public.svc_audit_write('provider_doc_request', 'provider', pr.id::text,
    jsonb_build_object('verification_status', old),
    jsonb_build_object('verification_status', 'needs_docs', 'doc_id', did, 'kind', p_kind, 'note', p_note),
    coalesce(p_reason, p_note));
  perform public.svc_notify(pr.user_id, 'admin', 'مستندات إضافية مطلوبة',
    'الإدارة طلبت مستند إضافي (' || p_kind || '): ' || p_note, null);
  return jsonb_build_object('ok', true, 'doc_id', did, 'provider_id', pr.id, 'status', 'requested',
    'verification_status', (select verification_status from public.svc_providers where id = pr.id));
end $function$

-- ##############################################################
-- svc_admin_doc_review(uuid,boolean,text,text)
-- قبل:
--  1. المستند مش موجود
--  2. حدد القبول أو الرفض
-- بعد:
--  1. المستند مش موجود.
--  2. حدّد: قبول ولا رفض.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_doc_review(p_doc uuid, p_ok boolean, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare d public.svc_provider_docs; before_row jsonb;
begin
  perform public.svc_require_permission('users.verify');
  perform set_config('app.reason', coalesce(p_reason, p_note, ''), true);
  select * into d from public.svc_provider_docs where id = p_doc for update;
  if d.id is null then raise exception 'المستند مش موجود.' using errcode = 'P0001'; end if;
  if p_ok is null then raise exception 'حدّد: قبول ولا رفض.' using errcode = 'P0001'; end if;
  before_row := to_jsonb(d);
  update public.svc_provider_docs
     set status = case when p_ok then 'approved' else 'rejected' end,
         note = coalesce(p_note, note),
         reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_doc returning * into d;
  perform public.svc_audit_write(case when p_ok then 'provider_doc_approve' else 'provider_doc_reject' end,
    'svc_provider_docs', p_doc::text, before_row, to_jsonb(d), coalesce(p_reason, p_note));
  return jsonb_build_object('ok', true, 'doc_id', d.id, 'status', d.status);
end $function$

-- ##############################################################
-- svc_admin_event_save(jsonb,text)
-- قبل:
--  1. عنوان الفعالية مطلوب
--  2. موعد الفعالية مطلوب
--  3. الفعالية مش موجودة
-- بعد:
--  1. اكتب عنوان الفعالية.
--  2. حدّد موعد الفعالية.
--  3. الفعالية مش موجودة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_event_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare eid uuid; old public.svc_community_events;
begin
  perform public.svc_require_permission('community.write');
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(btrim(p->>'title'), '') = '' then raise exception 'اكتب عنوان الفعالية.' using errcode = 'P0001'; end if;
  if (p->>'id') is null or p->>'id' = '' then
    if nullif(p->>'starts_at','') is null then raise exception 'حدّد موعد الفعالية.' using errcode = 'P0001'; end if;
    insert into public.svc_community_events(title, body, kind, governorate_id, area_id, village_id, starts_at, ends_at,
        venue, lat, lng, organizer_name, contact_phone, seats, status, created_by)
    values (p->>'title', p->>'body', coalesce(p->>'kind','community'),
            nullif(p->>'governorate_id','')::uuid, nullif(p->>'area_id','')::uuid, nullif(p->>'village_id','')::uuid,
            (p->>'starts_at')::timestamptz, nullif(p->>'ends_at','')::timestamptz, p->>'venue',
            nullif(p->>'lat','')::numeric, nullif(p->>'lng','')::numeric, p->>'organizer_name',
            p->>'contact_phone', nullif(p->>'seats','')::int, coalesce(p->>'status','draft'), auth.uid())
    returning id into eid;
  else
    eid := (p->>'id')::uuid;
    select * into old from public.svc_community_events where id = eid for update;
    if old.id is null then raise exception 'الفعالية مش موجودة.' using errcode = 'P0001'; end if;
    update public.svc_community_events set
      title = coalesce(p->>'title', title), body = coalesce(p->>'body', body), kind = coalesce(p->>'kind', kind),
      village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
      starts_at = coalesce(nullif(p->>'starts_at','')::timestamptz, starts_at),
      ends_at = coalesce(nullif(p->>'ends_at','')::timestamptz, ends_at),
      venue = coalesce(p->>'venue', venue), organizer_name = coalesce(p->>'organizer_name', organizer_name),
      contact_phone = coalesce(p->>'contact_phone', contact_phone),
      seats = coalesce(nullif(p->>'seats','')::int, seats),
      status = coalesce(p->>'status', status), updated_at = now()
     where id = eid;
  end if;
  perform public.svc_audit_write('event_save', 'community_event', eid::text,
    case when old.id is null then null else jsonb_build_object('title', old.title, 'status', old.status) end,
    jsonb_build_object('title', p->>'title', 'status', coalesce(p->>'status','draft')), p_reason);
  return jsonb_build_object('ok', true, 'id', eid);
end $function$

-- ##############################################################
-- svc_admin_export(text,date,date)
-- قبل:
--  1. نوع تصدير غير معروف: % (orders / commissions / settlements / collections)
-- بعد:
--  1. نوع التصدير % مش معروف. المسموح: طلبات، عمولات، تسويات، تحصيلات.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_export(p_kind text, p_from date DEFAULT NULL::date, p_to date DEFAULT NULL::date)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare out text;
begin
  if p_kind = 'orders' then
    perform public.svc_require_permission('orders.read');
    select 'code,status,mode,created_at,village,service,agreed_price,final_price' || chr(10) ||
           coalesce(string_agg(concat_ws(',', code, status, mode, created_at::date::text, coalesce(village_name,''),
             coalesce(service_name,''), coalesce(agreed_price::text,''), coalesce(final_price::text,'')), chr(10)), '')
      into out
      from (select o.code, o.status, o.mode, o.created_at, o.agreed_price, o.final_price,
                   (select name_ar from public.svc_villages where id = o.village_id) as village_name,
                   (select name_ar from public.svc_services where id = o.service_id) as service_name
              from public.svc_orders o
             where (p_from is null or o.created_at::date >= p_from)
               and (p_to is null or o.created_at::date <= p_to)
             order by o.created_at) x;
  elsif p_kind = 'commissions' then
    perform public.svc_require_permission('finance.read');
    select 'job_code,base_amount,rate,amount,settled_amount,status,collected_at' || chr(10) ||
           coalesce(string_agg(concat_ws(',', coalesce(job_code,''), base_amount, rate, amount, settled_amount,
             status, coalesce(collected_at::date::text,'')), chr(10)), '')
      into out
      from (select c.base_amount, c.rate, c.amount, c.settled_amount, c.status, c.collected_at,
                   (select code from public.svc_jobs where id = c.job_id) as job_code
              from public.svc_commissions c
             where (p_from is null or c.created_at::date >= p_from)
               and (p_to is null or c.created_at::date <= p_to)
             order by c.created_at) x;
  elsif p_kind = 'settlements' then
    perform public.svc_require_permission('finance.read');
    select 'settlement_no,provider,amount,method,reference,status,recorded_at' || chr(10) ||
           coalesce(string_agg(concat_ws(',', settlement_no, coalesce(provider_name,''), amount, method,
             coalesce(reference,''), status, recorded_at::date::text), chr(10)), '')
      into out
      from (select s.settlement_no, s.amount, s.method, s.reference, s.status, s.recorded_at,
                   (select display_name from public.svc_providers where id = s.provider_id) as provider_name
              from public.svc_commission_settlements s
             where (p_from is null or s.recorded_at::date >= p_from)
               and (p_to is null or s.recorded_at::date <= p_to)
             order by s.recorded_at) x;
  elsif p_kind = 'collections' then
    perform public.svc_require_permission('finance.read');
    select 'job_code,amount,method,source,status,collected_at' || chr(10) ||
           coalesce(string_agg(concat_ws(',', coalesce(job_code,''), amount, method, source, status,
             coalesce(collected_at::date::text,'')), chr(10)), '')
      into out
      from (select c.amount, c.method, c.source, c.status, c.collected_at,
                   (select code from public.svc_jobs where id = c.job_id) as job_code
              from public.svc_collections c
             where (p_from is null or c.submitted_at::date >= p_from)
               and (p_to is null or c.submitted_at::date <= p_to)
             order by c.submitted_at) x;
  else
    raise exception 'نوع التصدير % مش معروف. المسموح: طلبات، عمولات، تسويات، تحصيلات.', p_kind using errcode = 'P0001';
  end if;
  return out;
end $function$

-- ##############################################################
-- svc_admin_faq_save(jsonb,text)
-- قبل:
--  1. السؤال والجواب مطلوبين
--  2. السؤال مش موجود
-- بعد:
--  1. اكتب السؤال والجواب.
--  2. السؤال مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_faq_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare fid uuid;
begin
  perform public.svc_require_permission('cms.write');
  if coalesce(btrim(p->>'question_ar'), '') = '' or coalesce(btrim(p->>'answer_ar'), '') = '' then
    raise exception 'اكتب السؤال والجواب.' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(p->>'id','') = '' then
    insert into public.svc_faqs(question_ar, answer_ar, category, sort, is_active)
    values (p->>'question_ar', p->>'answer_ar', p->>'category', coalesce((p->>'sort')::int, 0),
            coalesce((p->>'is_active')::boolean, true))
    returning id into fid;
  else
    fid := (p->>'id')::uuid;
    if not exists (select 1 from public.svc_faqs where id = fid) then raise exception 'السؤال مش موجود.' using errcode = 'P0001'; end if;
    update public.svc_faqs set question_ar = coalesce(p->>'question_ar', question_ar),
      answer_ar = coalesce(p->>'answer_ar', answer_ar), category = coalesce(p->>'category', category),
      sort = coalesce((p->>'sort')::int, sort), is_active = coalesce((p->>'is_active')::boolean, is_active)
     where id = fid;
  end if;
  perform public.svc_audit_write('faq_save', 'faq', fid::text, null,
    jsonb_build_object('question', p->>'question_ar', 'is_active', coalesce((p->>'is_active')::boolean, true)), p_reason);
  return jsonb_build_object('ok', true, 'id', fid);
end $function$

-- ##############################################################
-- svc_admin_feature_flag_set(text,boolean,text)
-- قبل:
--  1. سبب تغيير السويتش مطلوب
--  2. سويتش غير معروف: %
-- بعد:
--  1. اكتب سبب تغيير السويتش.
--  2. السويتش % مش معروف.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_feature_flag_set(p_key text, p_enabled boolean, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare f public.svc_feature_flags;
begin
  perform public.svc_require_permission('settings.write');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'اكتب سبب تغيير السويتش.' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_reason, true);
  select * into f from public.svc_feature_flags where key = p_key for update;
  if f.key is null then raise exception 'السويتش % مش معروف.', p_key using errcode = 'P0001'; end if;
  update public.svc_feature_flags set is_enabled = p_enabled, updated_by = auth.uid(), updated_at = now() where key = p_key;
  perform public.svc_audit_write('feature_flag_set', 'feature_flag', p_key,
    jsonb_build_object('is_enabled', f.is_enabled), jsonb_build_object('is_enabled', p_enabled), p_reason);
  return jsonb_build_object('ok', true, 'key', p_key, 'is_enabled', p_enabled);
end $function$

-- ##############################################################
-- svc_admin_field_delete(uuid,text)
-- قبل:
--  1. الحقل مش موجود
-- بعد:
--  1. الحقل مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_field_delete(p_id uuid, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare before_row jsonb; after_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  select to_jsonb(x) into before_row from public.svc_category_fields x where x.id = p_id;
  update public.svc_category_fields set is_active = false where id = p_id returning to_jsonb(svc_category_fields) into after_row;
  if after_row is null then raise exception 'الحقل مش موجود.' using errcode='P0001'; end if;
  perform public.svc_audit_write('field_delete','field',p_id::text,before_row,after_row,p_reason);
  return jsonb_build_object('ok', true, 'id', p_id, 'is_active', false);
end $function$

-- ##############################################################
-- svc_admin_field_save(jsonb,text)
-- قبل:
--  1. نوع الحقل غير معروف: %
--  2. الحقل مش موجود
--  3. حقل الاختيار لازم يكون له اختيارات
-- بعد:
--  1. نوع الحقل % مش معروف.
--  2. الحقل مش موجود.
--  3. حقل الاختيار محتاج اختيارات.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_field_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare f public.svc_category_fields; before_row jsonb; ft text := p->>'field_type';
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if ft is not null and ft not in ('text','number','select','multiselect','boolean','date','photo','location','textarea') then
    raise exception 'نوع الحقل % مش معروف.', ft using errcode='P0001';
  end if;
  if coalesce(p->>'id','') <> '' then
    select to_jsonb(x) into before_row from public.svc_category_fields x where x.id = (p->>'id')::uuid;
    update public.svc_category_fields set
      label_ar = coalesce(p->>'label', label_ar),
      field_type = coalesce(ft, field_type),
      options = coalesce(p->'options', options),
      is_required = coalesce((p->>'is_required')::boolean, is_required),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active),
      help_ar = coalesce(p->>'help', help_ar),
      applies_to = coalesce(p->>'applies_to', applies_to)
     where id = (p->>'id')::uuid returning * into f;
  else
    insert into public.svc_category_fields(category_id, service_id, code, label_ar, field_type, options,
                                           is_required, sort, help_ar, applies_to)
    values (nullif(p->>'category_id','')::uuid, nullif(p->>'service_id','')::uuid, p->>'code', p->>'label',
            coalesce(ft,'text'), coalesce(p->'options','[]'::jsonb), coalesce((p->>'is_required')::boolean,false),
            coalesce((p->>'sort')::int,100), p->>'help', coalesce(p->>'applies_to','order'))
    returning * into f;
  end if;
  if f.id is null then raise exception 'الحقل مش موجود.' using errcode='P0001'; end if;
  if f.field_type in ('select','multiselect') and jsonb_array_length(f.options) = 0 then
    raise exception 'حقل الاختيار محتاج اختيارات.' using errcode='P0001';
  end if;
  perform public.svc_audit_write('field_save','field',f.id::text,before_row,to_jsonb(f),p_reason);
  return to_jsonb(f);
end $function$

-- ##############################################################
-- svc_admin_job_intervene(uuid,text,text)
-- قبل:
--  1. السبب إلزامي للتدخّل الإداري
--  2. الإجراء الوحيد المتاح دلوقتي cancel
--  3. الشغلانة مش موجودة
--  4. الشغلانة مقفولة (%) — مفيش تدخّل عليها
-- بعد:
--  1. السبب إلزامي للتدخّل الإداري.
--  2. الإجراء المتاح دلوقتي: إلغاء.
--  3. الشغلانة مش موجودة. ارجع لشغلاناتك.
--  4. الشغلانة مقفولة (%). مفيش تدخّل عليها.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_job_intervene(p_job uuid, p_action text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  a text := lower(btrim(coalesce(p_action, '')));
  j public.svc_jobs; j2 public.svc_jobs;
  before_row jsonb; after_row jsonb; prev text;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_permission('jobs.intervene');

  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'السبب إلزامي للتدخّل الإداري.' using errcode = 'P0001';
  end if;
  if a <> 'cancel' then
    raise exception 'الإجراء المتاح دلوقتي: إلغاء.' using errcode = 'P0001';
  end if;

  select * into j from public.svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة. ارجع لشغلاناتك.' using errcode = 'P0001'; end if;
  if j.status in ('completed', 'cancelled') then
    raise exception 'الشغلانة مقفولة (%). مفيش تدخّل عليها.', j.status using errcode = 'P0001';
  end if;

  prev := j.status;
  before_row := to_jsonb(j);

  -- التدخّل الإداري بيتخطى تجميد النزاع عن قصد، وده الفرق عن svc_job_set_status
  update public.svc_jobs set
    status = 'cancelled',
    cancelled_at = now(),
    cancel_reason = p_reason,
    cancelled_by = 'admin'
   where id = j.id
   returning * into j2;
  after_row := to_jsonb(j2);

  insert into public.svc_job_events(job_id, status, actor, actor_id, note)
  values (j.id, 'cancelled', 'admin', auth.uid(), p_reason);

  update public.svc_orders set
    status = 'cancelled',
    cancel_reason = p_reason,
    cancelled_by = 'admin',
    updated_at = now()
   where id = j.order_id and status not in ('completed', 'cancelled');

  perform public.svc_audit_write('admin_job_intervene', 'job', j.id::text, before_row, after_row, p_reason);

  return jsonb_build_object('ok', true, 'id', j.id, 'action', a,
                            'previous_status', prev, 'status', 'cancelled');
end $function$

-- ##############################################################
-- svc_admin_job_listing_save(jsonb)
-- قبل:
--  1. حالة غير مسموحة: %
--  2. فرصة العمل مش موجودة
-- بعد:
--  1. الحالة % مش مسموحة.
--  2. فرصة العمل مش موجودة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_job_listing_save(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  j public.svc_job_listings;
  before_row jsonb;
  st text;
  v_employer text := coalesce(p->>'employer', p->>'employer_name');
  v_phone text := coalesce(p->>'contact', p->>'phone');
  v_reason text := nullif(btrim(coalesce(p->>'reason','')), '');
begin
  perform set_config('app.reason', coalesce(v_reason, ''), true);
  perform svc_require_permission('community.publish');

  st := coalesce(nullif(btrim(coalesce(p->>'status','')), ''), 'pending_review');
  if st not in ('pending_review','published','rejected','closed','expired') then
    raise exception 'الحالة % مش مسموحة.', st using errcode = 'P0001';
  end if;

  if coalesce(p->>'id','') <> '' then
    select to_jsonb(x) into before_row from public.svc_job_listings x where x.id = (p->>'id')::uuid;
    if before_row is null then raise exception 'فرصة العمل مش موجودة.' using errcode = 'P0001'; end if;
    update public.svc_job_listings set
      title = coalesce(p->>'title', title),
      employer_name = coalesce(v_employer, employer_name),
      phone = coalesce(v_phone, phone),
      description = coalesce(p->>'description', description),
      wage = coalesce((p->>'wage')::numeric, wage),
      wage_unit = coalesce(p->>'wage_unit', wage_unit),
      governorate_id = coalesce(nullif(p->>'governorate_id','')::uuid, governorate_id),
      area_id = coalesce(nullif(p->>'area_id','')::uuid, area_id),
      village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
      work_date = coalesce(nullif(p->>'work_date','')::date, work_date),
      seats = coalesce((p->>'seats')::int, seats),
      status = st,
      expires_at = coalesce(nullif(p->>'expires_at','')::timestamptz, expires_at),
      is_test = coalesce((p->>'is_test')::boolean, is_test),
      reviewed_by = auth.uid(), reviewed_at = now(),
      review_note = coalesce(p->>'note', review_note)
     where id = (p->>'id')::uuid returning * into j;
  else
    insert into public.svc_job_listings(title, employer_name, phone, description, wage, wage_unit,
      governorate_id, area_id, village_id, work_date, seats, status, posted_by, reviewed_by, reviewed_at,
      review_note, expires_at, is_test)
    values (coalesce(p->>'title','فرصة عمل'), v_employer, v_phone, p->>'description',
      (p->>'wage')::numeric, p->>'wage_unit',
      nullif(p->>'governorate_id','')::uuid, nullif(p->>'area_id','')::uuid, nullif(p->>'village_id','')::uuid,
      nullif(p->>'work_date','')::date, coalesce((p->>'seats')::int, 1), st, auth.uid(), auth.uid(), now(),
      p->>'note', nullif(p->>'expires_at','')::timestamptz, coalesce((p->>'is_test')::boolean, false))
    returning * into j;
  end if;

  perform public.svc_audit_write('job_listing_save', 'svc_job_listings', j.id::text, before_row, to_jsonb(j), v_reason);
  return jsonb_build_object('ok', true, 'id', j.id, 'status', j.status, 'is_test', j.is_test);
end $function$

-- ##############################################################
-- svc_admin_job_listing_set_status(uuid,text,text,text)
-- قبل:
--  1. حالة غير مسموحة
-- بعد:
--  1. مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_job_listing_set_status(p_id uuid, p_status text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('community.publish');
  if p_status not in ('published','rejected','closed','expired','pending_review') then raise exception 'مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.' using errcode='P0001'; end if;
  update svc_job_listings set status = p_status, reviewed_by = auth.uid(), reviewed_at = now(), review_note = p_note where id = p_id;
  return jsonb_build_object('ok', true, 'status', p_status);
end $function$

-- ##############################################################
-- svc_admin_ledger_reverse(uuid,text)
-- قبل:
--  1. سبب العكس مطلوب
--  2. القيد مش موجود
--  3. مينفعش تعكس قيد عكسي
--  4. القيد ده اتعكس قبل كده
-- بعد:
--  1. اكتب سبب العكس.
--  2. القيد مش موجود.
--  3. مينفعش تعكس قيد عكسي.
--  4. القيد ده اتعكس قبل كده.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_ledger_reverse(p_transaction uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare t public.svc_transactions; rid uuid;
begin
  perform public.svc_require_permission('finance.settings');
  if p_reason is null or btrim(p_reason) = '' then raise exception 'اكتب سبب العكس.' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_reason, true);
  select * into t from public.svc_transactions where id = p_transaction for update;
  if t.id is null then raise exception 'القيد مش موجود.' using errcode = 'P0001'; end if;
  if t.idempotency_key like 'reversal:%' then raise exception 'مينفعش تعكس قيد عكسي.' using errcode = 'P0001'; end if;
  insert into public.svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, status, method,
      reference, idempotency_key, created_by)
  values (t.kind, t.job_id, t.order_id, t.provider_id, t.user_id, t.amount,
          case when t.direction = 'in' then 'out' else 'in' end, 'posted', 'reversal',
          'عكس القيد ' || t.id, 'reversal:' || t.id, auth.uid())
  on conflict (idempotency_key) do nothing
  returning id into rid;
  if rid is null then raise exception 'القيد ده اتعكس قبل كده.' using errcode = 'P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'ledger_reverse', 'transaction', rid::text,
          jsonb_build_object('before', jsonb_build_object('id', t.id, 'kind', t.kind, 'amount', t.amount, 'direction', t.direction),
                             'after', jsonb_build_object('id', rid, 'kind', t.kind, 'amount', t.amount,
                                'direction', case when t.direction = 'in' then 'out' else 'in' end)));
  return jsonb_build_object('ok', true, 'reversal_id', rid, 'amount', t.amount);
end $function$

-- ##############################################################
-- svc_admin_local_post_save_v2(jsonb,text)
-- قبل:
--  1. عنوان المنشور مطلوب
--  2. نوع المنشور غير معروف: %
--  3. حالة المنشور غير معروفة: %
--  4. نطاق الجمهور غير معروف: %
-- بعد:
--  1. اكتب عنوان المنشور.
--  2. نوع المنشور % مش معروف.
--  3. حالة المنشور % مش معروفة.
--  4. نطاق الجمهور % مش معروف.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_local_post_save_v2(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  uid uuid := auth.uid();
  v_id uuid := nullif(btrim(coalesce(p->>'id', '')), '')::uuid;
  v_kind text := nullif(btrim(coalesce(p->>'kind', '')), '');
  v_title text := btrim(coalesce(p->>'title', ''));
  v_status text := coalesce(nullif(btrim(coalesce(p->>'status', '')), ''), 'draft');
  v_scope text := coalesce(nullif(btrim(coalesce(p->>'audience_scope', '')), ''), 'area');
  v_before jsonb;
begin
  perform public.svc_require_permission('community.write');

  if v_title = '' then
    raise exception 'اكتب عنوان المنشور.' using errcode = 'P0001';
  end if;
  if v_kind is null or v_kind not in ('news','announcement','event','alert','sports','initiative','match_result') then
    raise exception 'نوع المنشور % مش معروف.', coalesce(v_kind, '(فاضي)') using errcode = 'P0001';
  end if;
  if v_status not in ('draft','pending_review','published','rejected','archived') then
    raise exception 'حالة المنشور % مش معروفة.', v_status using errcode = 'P0001';
  end if;
  if v_scope not in ('country','governorate','area','village') then
    raise exception 'نطاق الجمهور % مش معروف.', v_scope using errcode = 'P0001';
  end if;

  if v_id is not null then
    select to_jsonb(x) into v_before from public.svc_local_posts x where x.id = v_id;
    if v_before is null then
      return jsonb_build_object('ok', false, 'error', 'not_found');
    end if;
    update public.svc_local_posts
       set kind = v_kind,
           title = v_title,
           body = coalesce(nullif(p->>'body', ''), body),
           media = coalesce(p->'media', media),
           governorate_id = coalesce(nullif(p->>'governorate_id','')::uuid, governorate_id),
           area_id = coalesce(nullif(p->>'area_id','')::uuid, area_id),
           village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
           audience_scope = v_scope,
           status = v_status,
           publish_at = coalesce(nullif(p->>'publish_at','')::timestamptz, publish_at),
           expires_at = coalesce(nullif(p->>'expires_at','')::timestamptz, expires_at),
           is_pinned = coalesce((p->>'is_pinned')::boolean, is_pinned),
           comments_enabled = coalesce((p->>'comments_enabled')::boolean, comments_enabled),
           is_test = coalesce((p->>'is_test')::boolean, is_test),
           updated_at = now()
     where id = v_id;
  else
    insert into public.svc_local_posts(kind, title, body, media, governorate_id, area_id, village_id,
                                       audience_scope, status, publish_at, expires_at, is_pinned,
                                       comments_enabled, is_test, author_id, created_by)
    values (v_kind, v_title, nullif(p->>'body',''), coalesce(p->'media','[]'::jsonb),
            nullif(p->>'governorate_id','')::uuid, nullif(p->>'area_id','')::uuid, nullif(p->>'village_id','')::uuid,
            v_scope, v_status,
            nullif(p->>'publish_at','')::timestamptz, nullif(p->>'expires_at','')::timestamptz,
            coalesce((p->>'is_pinned')::boolean, false),
            coalesce((p->>'comments_enabled')::boolean, false),
            coalesce((p->>'is_test')::boolean, false),
            uid, uid)
    returning id into v_id;
  end if;

  perform public.svc_audit_write('local_post_save', 'svc_local_posts', v_id::text, v_before,
    (select to_jsonb(x) from public.svc_local_posts x where x.id = v_id), nullif(btrim(coalesce(p_reason,'')), ''));

  return (select jsonb_build_object('ok', true, 'post_id', x.id, 'status', x.status,
                                    'is_test', x.is_test, 'area_id', x.area_id, 'body', x.body)
            from public.svc_local_posts x where x.id = v_id);
end $function$

-- ##############################################################
-- svc_admin_local_post_set_status(uuid,text,text,text)
-- قبل:
--  1. حالة غير مسموحة
-- بعد:
--  1. مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_local_post_set_status(p_id uuid, p_status text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('community.publish');
  if p_status not in ('pending_review','published','rejected','archived') then raise exception 'مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.' using errcode='P0001'; end if;
  update svc_local_posts set status = p_status, reviewed_by = auth.uid(), reviewed_at = now(), review_note = p_note,
    publish_at = case when p_status = 'published' then coalesce(publish_at, now()) else publish_at end, updated_at = now()
   where id = p_id;
  return jsonb_build_object('ok', true, 'status', p_status);
end $function$

-- ##############################################################
-- svc_admin_mkt_category_save(jsonb,text)
-- قبل:
--  1. الاسم والslug مطلوبين
-- بعد:
--  1. اكتب الاسم والـslug.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_mkt_category_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare cid uuid;
begin
  perform public.svc_require_permission('catalog.write');
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(btrim(p->>'name_ar'), '') = '' or coalesce(btrim(p->>'slug'), '') = '' then
    raise exception 'اكتب الاسم والـslug.' using errcode = 'P0001';
  end if;
  insert into public.svc_mkt_categories(slug, name_ar, parent_id, icon, sort, is_active)
  values (p->>'slug', p->>'name_ar', nullif(p->>'parent_id','')::uuid, p->>'icon',
          coalesce((p->>'sort')::int, 0), coalesce((p->>'is_active')::boolean, true))
  on conflict (slug) do update set name_ar = excluded.name_ar, parent_id = excluded.parent_id,
    icon = excluded.icon, sort = excluded.sort, is_active = excluded.is_active
  returning id into cid;
  return jsonb_build_object('ok', true, 'id', cid);
end $function$

-- ##############################################################
-- svc_admin_mkt_listing_set_status(uuid,text,text,text)
-- قبل:
--  1. حالة غير مسموحة
--  2. الإعلان مش موجود
-- بعد:
--  1. مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.
--  2. الإعلان مش موجود. ارجع لإعلاناتك.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_mkt_listing_set_status(p_listing uuid, p_status text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare l public.svc_mkt_listings;
begin
  perform public.svc_require_permission('moderation.content');
  if p_status not in ('draft','pending_review','published','rejected','sold','expired','hidden') then
    raise exception 'مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, p_note, ''), true);
  select * into l from public.svc_mkt_listings where id = p_listing for update;
  if l.id is null then raise exception 'الإعلان مش موجود. ارجع لإعلاناتك.' using errcode = 'P0001'; end if;
  update public.svc_mkt_listings set status = p_status, updated_at = now() where id = l.id;
  perform public.svc_audit_write('mkt_listing_status', 'mkt_listing', l.id::text,
    jsonb_build_object('status', l.status), jsonb_build_object('status', p_status, 'note', p_note), coalesce(p_reason, p_note));
  perform public.svc_notify((select s.user_id from public.svc_mkt_sellers s where s.id = l.seller_id),
    'marketplace', 'تحديث حالة إعلانك', 'حالة إعلانك بقت: ' || p_status, null);
  return jsonb_build_object('ok', true, 'id', l.id, 'status', p_status);
end $function$

-- ##############################################################
-- svc_admin_mkt_seller_set(uuid,text,text)
-- قبل:
--  1. حالة غير مسموحة
--  2. البائع مش موجود
-- بعد:
--  1. مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.
--  2. البائع مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_mkt_seller_set(p_seller uuid, p_status text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_mkt_sellers;
begin
  perform public.svc_require_permission('moderation.content');
  if p_status not in ('pending','active','suspended') then raise exception 'مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.' using errcode = 'P0001'; end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  select * into s from public.svc_mkt_sellers where id = p_seller for update;
  if s.id is null then raise exception 'البائع مش موجود.' using errcode = 'P0001'; end if;
  update public.svc_mkt_sellers set status = p_status, updated_at = now() where id = s.id;
  perform public.svc_audit_write('mkt_seller_status', 'mkt_seller', s.id::text,
    jsonb_build_object('status', s.status), jsonb_build_object('status', p_status), p_reason);
  return jsonb_build_object('ok', true, 'id', s.id, 'status', p_status);
end $function$

-- ##############################################################
-- svc_admin_notify(jsonb,text,text,text)
-- قبل:
--  1. العنوان ونص الرسالة مطلوبين
--  2. دور غير معروف: %
--  3. حدد الفئة: user_ids أو role أو category_id أو village_id أو all
--  4. مفيش مستخدمين مطابقين للفئة المطلوبة
-- بعد:
--  1. اكتب العنوان ونص الرسالة.
--  2. الدور % مش معروف.
--  3. حدّد الفئة: مستخدمين، دور، قسم، قرية، أو الكل.
--  4. مفيش مستخدمين في الفئة دي.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_notify(p_audience jsonb, p_title text, p_body text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare ids uuid[] := '{}'; n int := 0; a jsonb := coalesce(p_audience, '{}'::jsonb);
begin
  perform public.svc_require_permission('notifications.send');
  if coalesce(btrim(p_title), '') = '' or coalesce(btrim(p_body), '') = '' then
    raise exception 'اكتب العنوان ونص الرسالة.' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);

  if a ? 'user_ids' then
    select coalesce(array_agg(distinct x::uuid), '{}') into ids from jsonb_array_elements_text(a -> 'user_ids') x;
  elsif a ? 'role' then
    if (a ->> 'role') not in ('resident', 'provider', 'admin') then
      raise exception 'الدور % مش معروف.', a ->> 'role' using errcode = 'P0001';
    end if;
    select coalesce(array_agg(user_id), '{}') into ids from public.svc_profiles where role = a ->> 'role';
  elsif a ? 'category_id' then
    select coalesce(array_agg(distinct p.user_id), '{}') into ids
      from public.svc_providers p
     where p.category_id = (a ->> 'category_id')::uuid and p.verification_status = 'approved';
  elsif a ? 'village_id' then
    select coalesce(array_agg(user_id), '{}') into ids
      from public.svc_profiles where village_id = (a ->> 'village_id')::uuid;
  elsif coalesce((a ->> 'all')::boolean, false) then
    select coalesce(array_agg(user_id), '{}') into ids from public.svc_profiles where role <> 'admin';
  else
    raise exception 'حدّد الفئة: مستخدمين، دور، قسم، قرية، أو الكل.' using errcode = 'P0001';
  end if;

  if coalesce(array_length(ids, 1), 0) = 0 then
    raise exception 'مفيش مستخدمين في الفئة دي.' using errcode = 'P0001';
  end if;

  insert into public.svc_notifications(user_id, kind, title, body, link)
  select u, 'admin', p_title, p_body, a ->> 'link' from unnest(ids) u;
  get diagnostics n = row_count;

  perform public.svc_audit_write('notify_send','notification',null,null,
    jsonb_build_object('audience', a, 'sent', n, 'title', p_title), p_reason);

  return jsonb_build_object('ok', true, 'sent', n, 'audience', a);
end $function$

-- ##############################################################
-- svc_admin_notify_template(jsonb,text,jsonb,text)
-- قبل:
--  1. القالب مش موجود: %
--  2. القالب موقوف: %
-- بعد:
--  1. القالب % مش موجود.
--  2. القالب % موقوف.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_notify_template(p_audience jsonb, p_code text, p_vars jsonb DEFAULT '{}'::jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare t public.svc_notification_templates; v_title text; v_body text; k text; v text;
begin
  perform public.svc_require_permission('notifications.send');
  select * into t from public.svc_notification_templates where svc_notification_templates.code = p_code;
  if t.code is null then raise exception 'القالب % مش موجود.', p_code using errcode = 'P0001'; end if;
  if not t.is_active then raise exception 'القالب % موقوف.', p_code using errcode = 'P0001'; end if;
  v_title := t.title; v_body := t.body;
  for k, v in select * from jsonb_each_text(coalesce(p_vars, '{}'::jsonb)) loop
    v_title := replace(v_title, '{{' || k || '}}', v);
    v_body := replace(v_body, '{{' || k || '}}', v);
  end loop;
  return public.svc_admin_notify(p_audience, v_title, v_body, coalesce(p_reason, 'قالب: ' || p_code));
end $function$

-- ##############################################################
-- svc_admin_objection_decide(uuid,boolean,text,numeric)
-- قبل:
--  1. اكتب أساس القرار
--  2. الاعتراض مش موجود
--  3. اكتب المبلغ الجديد (أقل من %)
-- بعد:
--  1. اكتب أساس القرار.
--  2. الاعتراض مش موجود.
--  3. اكتب المبلغ الجديد، أقل من %.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_objection_decide(p_id uuid, p_accept boolean, p_note text, p_new_amount numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare ob public.svc_commission_objections; c public.svc_commissions;
begin
  perform public.svc_require_permission('finance.refunds');
  if coalesce(btrim(p_note),'') = '' then raise exception 'اكتب أساس القرار.' using errcode='P0001'; end if;
  select * into ob from public.svc_commission_objections where id = p_id for update;
  if ob.id is null then raise exception 'الاعتراض مش موجود.' using errcode='P0001'; end if;
  if ob.status in ('accepted','rejected') then return jsonb_build_object('ok', true, 'noop', true, 'status', ob.status); end if;
  select * into c from public.svc_commissions where id = ob.commission_id;
  if p_accept then
    if p_new_amount is null or p_new_amount < 0 or p_new_amount >= c.amount then
      raise exception 'اكتب المبلغ الجديد، أقل من %.', c.amount using errcode='P0001'; end if;
    -- تصحيح بقيد مسجّل، مش تعديل على الصف الأصلي
    insert into public.svc_commission_adjustments(commission_id, old_base, new_base, old_amount, new_amount, reason)
    values (c.id, c.base_amount, c.base_amount, c.amount, p_new_amount, 'قبول اعتراض: ' || p_note);
  end if;
  update public.svc_commission_objections set status = case when p_accept then 'accepted' else 'rejected' end,
         decision_note = p_note, decided_by = auth.uid(), decided_at = now() where id = ob.id;
  insert into public.svc_objection_log(objection_id, actor, action, note) values (ob.id, auth.uid(), case when p_accept then 'accepted' else 'rejected' end, p_note);
  perform public.svc_audit_write('objection_decide','commission', c.id::text, to_jsonb(ob), jsonb_build_object('accept', p_accept, 'new_amount', p_new_amount), p_note);
  return jsonb_build_object('ok', true, 'status', case when p_accept then 'accepted' else 'rejected' end);
end $function$

-- ##############################################################
-- svc_admin_order_intervene(uuid,text,text)
-- قبل:
--  1. السبب إلزامي للتدخّل الإداري
--  2. الإجراء لازم cancel أو expire
--  3. الطلب مش موجود
--  4. الطلب مقفول (%) — مفيش تدخّل عليه
--  5. الانتهاء مسموح للطلب المرسل أو المعروض بس (الحالة الحالية %)
-- بعد:
--  1. السبب إلزامي للتدخّل الإداري.
--  2. الإجراء لازم إلغاء أو انتهاء.
--  3. الطلب مش موجود. ارجع لقايمة الطلبات.
--  4. الطلب مقفول (%). مفيش تدخّل عليه.
--  5. الانتهاء للمرسل أو المعروض بس. الحالة الحالية %.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_order_intervene(p_order uuid, p_action text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  a text := lower(btrim(coalesce(p_action, '')));
  o public.svc_orders; o2 public.svc_orders;
  before_row jsonb; after_row jsonb; target text;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_permission('orders.intervene');

  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'السبب إلزامي للتدخّل الإداري.' using errcode = 'P0001';
  end if;
  if a not in ('cancel', 'expire') then
    raise exception 'الإجراء لازم إلغاء أو انتهاء.' using errcode = 'P0001';
  end if;

  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود. ارجع لقايمة الطلبات.' using errcode = 'P0001'; end if;
  if o.status in ('completed', 'cancelled', 'expired') then
    raise exception 'الطلب مقفول (%). مفيش تدخّل عليه.', o.status using errcode = 'P0001';
  end if;

  target := case a when 'cancel' then 'cancelled' else 'expired' end;

  if a = 'expire' and o.status not in ('sent', 'quoted') then
    raise exception 'الانتهاء للمرسل أو المعروض بس. الحالة الحالية %.', o.status using errcode = 'P0001';
  end if;

  before_row := to_jsonb(o);
  update public.svc_orders set
    status = target,
    cancel_reason = case when a = 'cancel' then p_reason else cancel_reason end,
    cancelled_by = case when a = 'cancel' then 'admin' else cancelled_by end,
    updated_at = now()
   where id = o.id
   returning * into o2;
  after_row := to_jsonb(o2);

  perform public.svc_audit_write('admin_order_intervene', 'order', o.id::text, before_row, after_row, p_reason);

  return jsonb_build_object('ok', true, 'id', o.id, 'action', a,
                            'previous_status', o.status, 'status', target);
end $function$

-- ##############################################################
-- svc_admin_payout_create(uuid,date,date)
-- قبل:
--  1. فيه % عمولة محصّلة موقوفة بسبب نزاع مفتوح — الصرف بيتفك بعد قرار الإدارة
--  2. مفيش عمولات محصّلة مستحقة للمزوّد ده
-- بعد:
--  1. فيه % عمولة موقوفة بنزاع مفتوح. الصرف بعد قرار الإدارة.
--  2. مفيش عمولات محصّلة مستحقة للمزوّد ده.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_payout_create(p_provider uuid, p_from date DEFAULT NULL::date, p_to date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid; gross numeric; comm numeric; cnt int; blocked int;
begin
  perform svc_require_permission('finance.payouts');
  select coalesce(sum(c.base_amount),0), coalesce(sum(c.amount),0), count(*)
    into gross, comm, cnt
    from svc_commissions c
   where c.provider_id = p_provider and c.status = 'collected'
     and (p_from is null or c.created_at::date >= p_from)
     and (p_to is null or c.created_at::date <= p_to)
     and not exists (select 1 from svc_payout_items pi where pi.commission_id = c.id)
     and not exists (select 1 from public.svc_disputes d where d.status = 'open' and (d.job_id = c.job_id or d.order_id = c.order_id));
  if cnt = 0 then
    select count(*) into blocked from svc_commissions c
     where c.provider_id = p_provider and c.status = 'collected'
       and (p_from is null or c.created_at::date >= p_from)
       and (p_to is null or c.created_at::date <= p_to)
       and not exists (select 1 from svc_payout_items pi where pi.commission_id = c.id)
       and exists (select 1 from public.svc_disputes d where d.status = 'open' and (d.job_id = c.job_id or d.order_id = c.order_id));
    if blocked > 0 then
      raise exception 'فيه % عمولة موقوفة بنزاع مفتوح. الصرف بعد قرار الإدارة.', blocked using errcode = 'P0001';
    end if;
    raise exception 'مفيش عمولات محصّلة مستحقة للمزوّد ده.' using errcode = 'P0001';
  end if;
  insert into svc_payouts(payout_no, provider_id, period_start, period_end, gross, commission, net, created_by)
  values ('PO-' || to_char(now(),'YYMMDD') || '-' || substr(md5(random()::text),1,6), p_provider, p_from, p_to,
          gross, comm, gross - comm, auth.uid())
  returning id into pid;
  insert into svc_payout_items(payout_id, commission_id, amount)
  select pid, c.id, c.base_amount - c.amount from svc_commissions c
   where c.provider_id = p_provider and c.status = 'collected'
     and (p_from is null or c.created_at::date >= p_from)
     and (p_to is null or c.created_at::date <= p_to)
     and not exists (select 1 from svc_payout_items pi where pi.commission_id = c.id)
     and not exists (select 1 from public.svc_disputes d where d.status = 'open' and (d.job_id = c.job_id or d.order_id = c.order_id));
  return jsonb_build_object('ok', true, 'payout_id', pid, 'gross', gross, 'commission', comm, 'net', gross - comm, 'items', cnt);
end $function$

-- ##############################################################
-- svc_admin_payout_set(uuid,text,text,text)
-- قبل:
--  1. التسوية مش موجودة
--  2. حالة غير مسموحة
-- بعد:
--  1. التسوية مش موجودة.
--  2. مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_payout_set(p_id uuid, p_status text, p_reference text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare po svc_payouts;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('finance.payouts');
  select * into po from svc_payouts where id = p_id for update;
  if po.id is null then raise exception 'التسوية مش موجودة.' using errcode = 'P0001'; end if;
  if p_status not in ('approved','paid','cancelled') then raise exception 'مش ينفع تعمل كده في الحالة دي. حدّث الصفحة وجرّب.' using errcode = 'P0001'; end if;
  update svc_payouts set status = p_status,
    approved_by = case when p_status = 'approved' then auth.uid() else approved_by end,
    approved_at = case when p_status = 'approved' then now() else approved_at end,
    paid_at = case when p_status = 'paid' then now() else paid_at end,
    reference = coalesce(p_reference, reference)
   where id = p_id;
  if p_status = 'paid' then
    insert into svc_transactions(kind, provider_id, amount, direction, method, reference, idempotency_key, created_by)
    values ('payout', po.provider_id, po.net, 'out', coalesce(po.method,'transfer'), p_reference,
            'payout:' || po.id, auth.uid()) on conflict (idempotency_key) do nothing;
  end if;
  return jsonb_build_object('ok', true, 'status', p_status);
end $function$

-- ##############################################################
-- svc_admin_penalty_cap_set(numeric,text)
-- قبل:
--  1. السقف والسبب مطلوبين
-- بعد:
--  1. اكتب السقف والسبب.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_penalty_cap_set(p_cap numeric, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare b numeric;
begin
  perform public.svc_require_permission('finance.settings');
  if p_cap is null or p_cap < 0 or coalesce(btrim(p_reason),'') = '' then raise exception 'اكتب السقف والسبب.' using errcode='P0001'; end if;
  select penalty_cap into b from public.svc_settings where id = 1;
  update public.svc_settings set penalty_cap = p_cap, updated_at = now() where id = 1;
  perform public.svc_audit_write('penalty_cap','settings','1', jsonb_build_object('cap', b), jsonb_build_object('cap', p_cap), p_reason);
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_admin_place_save(jsonb)
-- قبل:
--  1. مستوى غير معروف: %
-- بعد:
--  1. المستوى % مش معروف.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_place_save(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare lvl text := p->>'level'; rid uuid; tst boolean; sl text; rtest boolean;
begin
  perform svc_require_permission('places.write');
  tst := coalesce((p->>'is_test')::boolean, false);
  -- slug من الاسم لو مش مبعوت
  sl := nullif(btrim(coalesce(p->>'slug','')), '');
  if sl is null then
    sl := lower(regexp_replace(btrim(coalesce(p->>'name_ar','')), '\s+', '-', 'g'));
    sl := regexp_replace(sl, '[^[:alnum:]\u0600-\u06FF_-]', '', 'g');
    if sl = '' or sl is null then sl := 'place-' || substr(gen_random_uuid()::text,1,8); end if;
  end if;

  if lvl = 'governorate' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_governorates(slug, name_ar, is_active, sort)
      values (sl, p->>'name_ar', coalesce((p->>'is_active')::boolean,true), coalesce((p->>'sort')::int,0)) returning id into rid;
    else
      update svc_governorates set name_ar = coalesce(p->>'name_ar', name_ar), slug = coalesce(nullif(btrim(coalesce(p->>'slug','')),''), slug),
        is_active = coalesce((p->>'is_active')::boolean, is_active), sort = coalesce((p->>'sort')::int, sort)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
    select is_active into rtest from svc_governorates where id = rid;
  elsif lvl = 'area' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_areas(governorate_id, kind, slug, name_ar, parent_area_id, lat, lng, is_active, is_open, sort, is_test)
      values ((p->>'governorate_id')::uuid, coalesce(p->>'kind','city'), sl, p->>'name_ar',
              nullif(p->>'parent_area_id','')::uuid, (p->>'lat')::numeric, (p->>'lng')::numeric,
              coalesce((p->>'is_active')::boolean,true), coalesce((p->>'is_open')::boolean,true),
              coalesce((p->>'sort')::int,0), tst) returning id into rid;
    else
      update svc_areas set name_ar = coalesce(p->>'name_ar', name_ar), kind = coalesce(p->>'kind', kind),
        slug = coalesce(nullif(btrim(coalesce(p->>'slug','')),''), slug),
        parent_area_id = coalesce(nullif(p->>'parent_area_id','')::uuid, parent_area_id),
        is_active = coalesce((p->>'is_active')::boolean, is_active), is_open = coalesce((p->>'is_open')::boolean, is_open),
        sort = coalesce((p->>'sort')::int, sort), lat = coalesce((p->>'lat')::numeric, lat), lng = coalesce((p->>'lng')::numeric, lng),
        is_test = coalesce((p->>'is_test')::boolean, is_test)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
    select is_test into rtest from svc_areas where id = rid;
  elsif lvl = 'village' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_villages(area_id, kind, slug, name_ar, parent_village_id, lat, lng, is_active, is_open, sort, is_test)
      values ((p->>'area_id')::uuid, coalesce(p->>'kind','village'), sl, p->>'name_ar',
              nullif(p->>'parent_village_id','')::uuid, (p->>'lat')::numeric, (p->>'lng')::numeric,
              coalesce((p->>'is_active')::boolean,true), coalesce((p->>'is_open')::boolean,true),
              coalesce((p->>'sort')::int,0), tst) returning id into rid;
    else
      update svc_villages set name_ar = coalesce(p->>'name_ar', name_ar), kind = coalesce(p->>'kind', kind),
        slug = coalesce(nullif(btrim(coalesce(p->>'slug','')),''), slug),
        parent_village_id = coalesce(nullif(p->>'parent_village_id','')::uuid, parent_village_id),
        is_active = coalesce((p->>'is_active')::boolean, is_active), is_open = coalesce((p->>'is_open')::boolean, is_open),
        sort = coalesce((p->>'sort')::int, sort), lat = coalesce((p->>'lat')::numeric, lat), lng = coalesce((p->>'lng')::numeric, lng),
        is_test = coalesce((p->>'is_test')::boolean, is_test)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
    select is_test into rtest from svc_villages where id = rid;
  else
    raise exception 'المستوى % مش معروف.', lvl using errcode = 'P0001';
  end if;
  return jsonb_build_object('ok', true, 'id', rid, 'slug', sl, 'is_test', coalesce(rtest, false));
end $function$

-- ##############################################################
-- svc_admin_place_suggestion_review(uuid,boolean,text)
-- قبل:
--  1. سبب الرفض إلزامي
-- بعد:
--  1. سبب الرفض إلزامي.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_place_suggestion_review(p_id uuid, p_approve boolean, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  s public.svc_place_suggestions;
  v_slug text;
  v_try int := 0;
  v_area uuid;
  v_village uuid;
  v_merged int := 0;
  v_existing uuid;
begin
  perform public.svc_require_permission('places.write');

  select * into s from public.svc_place_suggestions where id = p_id for update;
  if s is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if s.status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', 'already_reviewed', 'status', s.status);
  end if;

  if not coalesce(p_approve, false) then
    if btrim(coalesce(p_reason, '')) = '' then
      raise exception 'سبب الرفض إلزامي.' using errcode = 'P0001';
    end if;
    update public.svc_place_suggestions
       set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(), review_reason = btrim(p_reason)
     where id = p_id;
    perform public.svc_audit_write('place_suggestion_reject', 'svc_place_suggestions', p_id::text,
      to_jsonb(s), null, btrim(p_reason));
    return jsonb_build_object('ok', true, 'status', 'rejected');
  end if;

  -- المكان بقى موجود بين الموافقة والمراجعة؟ نربطه بدل ما نعمل نسخة تانية
  select v.id into v_existing from public.svc_villages v
   where v.area_id = s.markaz_id and public.svc_norm_ar(v.name_ar) = s.name_norm limit 1;
  if v_existing is null then
    select a.id into v_existing from public.svc_areas a
     where public.svc_norm_ar(a.name_ar) = s.name_norm
       and (a.parent_area_id = s.markaz_id or (a.governorate_id = s.governorate_id and a.parent_area_id is null))
     limit 1;
  end if;

  if v_existing is not null then
    if s.kind = 'village' then v_village := v_existing; else v_area := v_existing; end if;
    update public.svc_place_suggestions
       set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(),
           review_reason = coalesce(nullif(btrim(coalesce(p_reason,'')), ''), 'مطابق لمكان موجود'),
           created_area_id = v_area, created_village_id = v_village
     where id = p_id;
    perform public.svc_audit_write('place_suggestion_approve', 'svc_place_suggestions', p_id::text,
      to_jsonb(s), null, 'matched_existing');
    return jsonb_build_object('ok', true, 'status', 'approved', 'matched_existing', true,
                              'created_area_id', v_area, 'created_village_id', v_village, 'merged', 0);
  end if;

  if s.kind = 'izba' then
    loop
      v_try := v_try + 1;
      v_slug := 'sug-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 10);
      exit when not exists (select 1 from public.svc_areas a where a.governorate_id = s.governorate_id and a.slug = v_slug)
                or v_try > 5;
    end loop;
    insert into public.svc_areas(governorate_id, kind, slug, name_ar, parent_area_id, is_open, is_test)
    values (s.governorate_id, 'izba', v_slug, s.name, s.markaz_id, true, s.is_test)
    returning id into v_area;
  else
    loop
      v_try := v_try + 1;
      v_slug := 'sug-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 10);
      exit when not exists (select 1 from public.svc_villages v where v.area_id = s.markaz_id and v.slug = v_slug)
                or v_try > 5;
    end loop;
    insert into public.svc_villages(area_id, slug, name_ar, kind, is_open, is_test)
    values (s.markaz_id, v_slug, s.name, 'village', true, s.is_test)
    returning id into v_village;
  end if;

  update public.svc_place_suggestions
     set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(),
         review_reason = nullif(btrim(coalesce(p_reason, '')), ''),
         created_area_id = v_area, created_village_id = v_village
   where id = p_id;

  -- أي اقتراح مطابق معلّق بيتعتمد معاه على نفس المكان
  with m as (
    update public.svc_place_suggestions s2
       set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(),
           review_reason = 'اتعتمدت مع اقتراح مطابق',
           created_area_id = v_area, created_village_id = v_village
     where s2.status = 'pending' and s2.id <> p_id
       and s2.name_norm = s.name_norm and s2.kind = s.kind and s2.markaz_id = s.markaz_id
     returning 1
  ) select count(*) into v_merged from m;

  perform public.svc_audit_write('place_suggestion_approve', 'svc_place_suggestions', p_id::text,
    to_jsonb(s), jsonb_build_object('area_id', v_area, 'village_id', v_village, 'merged', v_merged), null);

  return jsonb_build_object('ok', true, 'status', 'approved',
                            'created_area_id', v_area, 'created_village_id', v_village,
                            'merged', v_merged);
end $function$

-- ##############################################################
-- svc_admin_provider_review(uuid,boolean,text,text)
-- قبل:
--  1. مستندات ناقصة: %
--  2. المزّود مش موجود
-- بعد:
--  1. مستندات ناقصة: %.
--  2. المزوّد مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_provider_review(p_provider uuid, p_ok boolean, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p public.svc_providers; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_admin();
  if p_ok then
    if not coalesce((public.svc_provider_requirements_status(p_provider) ->> 'ok')::boolean, true) then
      raise exception 'مستندات ناقصة: %.',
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
  if p.id is null then raise exception 'المزوّد مش موجود.' using errcode = 'P0001'; end if;

  perform public.svc_audit_write(case when p_ok then 'provider_approve' else 'provider_reject' end,
    'svc_providers', p_provider::text, before_row, to_jsonb(p), p_reason);
  return to_jsonb(p);
end $function$

-- ##############################################################
-- svc_admin_purge_test_content(boolean,boolean)
-- قبل:
--  1. المسح النهائي للمحتوى التجريبي للأدمن الأعلى بس
--  2. مرفوض: المسح النهائي محتاج تأكيد صريح (p_confirm = true)
-- بعد:
--  1. المسح النهائي للأدمن الأعلى بس.
--  2. المسح النهائي محتاج تأكيد صريح.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_purge_test_content(p_confirm boolean, p_dry_run boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  -- الابن الأول… الأب في الآخر. الصيغة: 'الجدول|شرط الحذف'
  v_steps text[] := array[
    -- أولاد العمولات
    'svc_payout_items|commission_id in (select id from public.svc_commissions where order_id in (select id from public.svc_orders where is_test))',
    'svc_commission_adjustments|commission_id in (select id from public.svc_commissions where order_id in (select id from public.svc_orders where is_test))',
    -- أولاد المحادثات
    'svc_message_reads|conversation_id in (select id from public.svc_conversations where order_id in (select id from public.svc_orders where is_test))',
    -- أولاد الشغلانات
    'svc_job_events|job_id in (select id from public.svc_jobs where is_test)',
    -- أولاد المنشورات
    'svc_post_comments|post_id in (select id from public.svc_local_posts where is_test)',
    'svc_sports_matches|post_id in (select id from public.svc_local_posts where is_test)',
    -- أولاد الطلبات (المستوى الأول)
    'svc_receipts|order_id in (select id from public.svc_orders where is_test)',
    'svc_refunds|order_id in (select id from public.svc_orders where is_test)',
    'svc_collections|order_id in (select id from public.svc_orders where is_test)',
    'svc_conversations|order_id in (select id from public.svc_orders where is_test)',
    'svc_quote_events|order_id in (select id from public.svc_orders where is_test)',
    'svc_job_agreements|order_id in (select id from public.svc_orders where is_test)',
    'svc_messages|order_id in (select id from public.svc_orders where is_test)',
    'svc_order_media|order_id in (select id from public.svc_orders where is_test)',
    'svc_order_targets|order_id in (select id from public.svc_orders where is_test)',
    'svc_quotes|order_id in (select id from public.svc_orders where is_test)',
    'svc_reviews|order_id in (select id from public.svc_orders where is_test) or is_test',
    'svc_disputes|order_id in (select id from public.svc_orders where is_test)',
    'svc_transactions|order_id in (select id from public.svc_orders where is_test) or job_id in (select id from public.svc_jobs where is_test)',
    'svc_commissions|order_id in (select id from public.svc_orders where is_test)',
    'svc_jobs|is_test or order_id in (select id from public.svc_orders where is_test)',
    'svc_cancellations|target_id in (select id from public.svc_orders where is_test union select id from public.svc_jobs where is_test)',
    'svc_notifications|is_test or order_id in (select id from public.svc_orders where is_test)',
    'svc_push_queue|is_test',
    -- الطلبات نفسها
    'svc_orders|is_test',
    'svc_offers|is_test',
    -- المزوّدين وأولادهم
    'svc_provider_services|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_docs|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_areas|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_categories|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_specializations|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_hours|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_portfolio|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_timeoff|provider_id in (select id from public.svc_providers where is_test)',
    'svc_favorites|provider_id in (select id from public.svc_providers where is_test)',
    'svc_discipline_events|provider_id in (select id from public.svc_providers where is_test)',
    'svc_payouts|provider_id in (select id from public.svc_providers where is_test)',
    'svc_providers|is_test',
    -- الخدمات وأولادها
    'svc_category_fields|service_id in (select id from public.svc_services where is_test)',
    'svc_fair_prices|service_id in (select id from public.svc_services where is_test)',
    'svc_service_areas|service_id in (select id from public.svc_services where is_test)',
    'svc_service_requirements|service_id in (select id from public.svc_services where is_test)',
    'svc_service_watch|service_id in (select id from public.svc_services where is_test)',
    'svc_specializations|service_id in (select id from public.svc_services where is_test)',
    'svc_services|is_test',
    -- المنشورات (بعد أولادها)
    'svc_local_posts|is_test',
    -- الباقي
    'svc_place_suggestions|is_test',
    'svc_complaint_messages|complaint_id in (select id from public.svc_complaints where is_test)',
    'svc_complaints|is_test',
    'svc_role_change_requests|is_test',
    'svc_area_interest|is_test',
    'svc_errors|is_test'
  ];
  s text; t text; w text; n int;
  v_out jsonb := '{}'::jsonb;
  v_total int := 0;
  v_level text;
begin
  perform public.svc_require_permission('settings.write');

  select a.level into v_level from public.svc_admins a where a.user_id = auth.uid();
  if v_level is distinct from 'super' then
    raise exception 'المسح النهائي للأدمن الأعلى بس.' using errcode = 'P0001';
  end if;

  if not coalesce(p_confirm, false) then
    raise exception 'المسح النهائي محتاج تأكيد صريح.' using errcode = 'P0001';
  end if;

  foreach s in array v_steps loop
    t := split_part(s, '|', 1);
    w := split_part(s, '|', 2);
    if to_regclass('public.' || t) is null then
      continue;
    end if;
    if coalesce(p_dry_run, false) then
      execute format('select count(*) from public.%I where %s', t, w) into n;
    else
      execute format('delete from public.%I where %s', t, w);
      get diagnostics n = row_count;
    end if;
    if n > 0 then
      v_out := v_out || jsonb_build_object(t, n);
      v_total := v_total + n;
    end if;
  end loop;

  if not coalesce(p_dry_run, false) then
    perform public.svc_audit_write('purge_test_content', null, null, null,
      jsonb_build_object('deleted', v_out, 'total', v_total), null);
  end if;

  return jsonb_build_object('ok', true, 'dry_run', coalesce(p_dry_run, false),
                            'total', v_total, 'deleted', v_out,
                            'note', 'ملفات التخزين (الصور والمستندات) مش بتتمسح من هنا — بتتمسح من اللوحة.');
end $function$

-- ##############################################################
-- svc_admin_receivable_settle(uuid,boolean,text)
-- قبل:
--  1. اكتب السبب
--  2. المستحق مش موجود
-- بعد:
--  1. اكتب السبب.
--  2. المستحق مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_receivable_settle(p_id uuid, p_waive boolean, p_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_provider_receivables;
begin
  perform public.svc_require_permission('finance.refunds');
  if coalesce(btrim(p_note),'') = '' then raise exception 'اكتب السبب.' using errcode='P0001'; end if;
  select * into r from public.svc_provider_receivables where id = p_id for update;
  if r.id is null then raise exception 'المستحق مش موجود.' using errcode='P0001'; end if;
  if r.status <> 'open' then return jsonb_build_object('ok', true, 'noop', true, 'status', r.status); end if;
  update public.svc_provider_receivables set status = case when p_waive then 'waived' else 'settled' end,
         settled_at = now(), settled_by = auth.uid() where id = r.id;
  perform public.svc_audit_write('receivable_close','receivable', r.id::text, to_jsonb(r), jsonb_build_object('waive', p_waive), p_note);
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_admin_refund_decide(uuid,boolean,text)
-- قبل:
--  1. الاسترداد مش موجود
--  2. اكتب سبب الرفض
-- بعد:
--  1. الاسترداد مش موجود.
--  2. اكتب سبب الرفض.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_refund_decide(p_refund uuid, p_approve boolean, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_refunds; paid numeric; ref_total numeric; pm text; open_n int; back text;
begin
  perform public.svc_require_permission('finance.refunds');
  select * into r from public.svc_refunds where id = p_refund for update;
  if r.id is null then raise exception 'الاسترداد مش موجود.' using errcode='P0001'; end if;
  if r.status <> 'pending' then return jsonb_build_object('ok', true, 'noop', true, 'status', r.status); end if;
  if p_approve then
    update public.svc_refunds set status='approved', approved_by=auth.uid(), approved_at=now(), note=p_note where id = r.id;
  else
    if coalesce(btrim(p_note),'') = '' then raise exception 'اكتب سبب الرفض.' using errcode='P0001'; end if;
    update public.svc_refunds set status='rejected', approved_by=auth.uid(), approved_at=now(), note=p_note where id = r.id;
  end if;
  select coalesce(sum(amount),0) into paid from public.svc_payment_transactions
   where order_id = r.order_id and purpose = 'service' and status = 'succeeded' and not is_simulated;
  select coalesce(sum(amount),0) into ref_total from public.svc_refunds where order_id = r.order_id and status in ('approved','paid');
  select count(*) into open_n from public.svc_refunds where order_id = r.order_id and status = 'pending';
  if open_n = 0 then
    select method into pm from public.svc_order_money where order_id = r.order_id;
    back := case when pm = 'cash' then 'cash_recorded' else 'paid' end;
    perform public.svc_money_transition(r.order_id,
       case when ref_total <= 0 then back when ref_total >= paid then 'refunded' else 'partially_refunded' end, 'قرار استرداد');
  end if;
  perform public.svc_audit_write('refund_decide','refund', r.id::text, to_jsonb(r), jsonb_build_object('approve', p_approve), p_note);
  return jsonb_build_object('ok', true, 'status', case when p_approve then 'approved' else 'rejected' end,
         'note', 'تحويل الفلوس للعميل بيتم برّه التطبيق، وبعدها svc_admin_refund_mark_paid');
end $function$

-- ##############################################################
-- svc_admin_refund_mark_paid(uuid,text)
-- قبل:
--  1. رقم العملية مطلوب
--  2. الاسترداد مش موجود
--  3. الاسترداد لازم يتوافق عليه الأول (%)
-- بعد:
--  1. اكتب رقم العملية.
--  2. الاسترداد مش موجود.
--  3. الاسترداد محتاج موافقة الأول (%).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_refund_mark_paid(p_refund uuid, p_reference text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_refunds;
begin
  perform public.svc_require_permission('finance.refunds');
  if coalesce(btrim(p_reference),'') = '' then raise exception 'اكتب رقم العملية.' using errcode='P0001'; end if;
  select * into r from public.svc_refunds where id = p_refund for update;
  if r.id is null then raise exception 'الاسترداد مش موجود.' using errcode='P0001'; end if;
  if r.status = 'paid' then return jsonb_build_object('ok', true, 'noop', true); end if;
  if r.status <> 'approved' then raise exception 'الاسترداد محتاج موافقة الأول (%).', r.status using errcode='P0001'; end if;
  update public.svc_refunds set status='paid', paid_at=now(), reference=p_reference where id = r.id;
  perform public.svc_audit_write('refund_paid','refund', r.id::text, null, jsonb_build_object('reference', p_reference), null);
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_admin_reject_deposit(uuid,text)
-- قبل:
--  1. سبب الرفض مطلوب
--  2. طلب الشحن مش موجود
--  3. الطلب ده اتراجع قبل كده (%)
-- بعد:
--  1. اكتب سبب الرفض.
--  2. طلب الشحن مش موجود.
--  3. الطلب ده اتراجع قبل كده (%).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_reject_deposit(p_id uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare d public.svc_wallet_deposits;
begin
  perform public.svc_wallet_guard();
  perform public.svc_require_permission('finance.collect_review');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'اكتب سبب الرفض.' using errcode = 'P0001'; end if;
  select * into d from public.svc_wallet_deposits where id = p_id for update;
  if d.id is null then raise exception 'طلب الشحن مش موجود.' using errcode = 'P0001'; end if;
  if d.status <> 'pending' then raise exception 'الطلب ده اتراجع قبل كده (%).', d.status using errcode = 'P0001'; end if;
  update public.svc_wallet_deposits
     set status = 'rejected', reject_reason = btrim(p_reason), reviewed_by = auth.uid(), reviewed_at = now()
   where id = d.id;
  return jsonb_build_object('ok', true, 'deposit_id', d.id, 'status', 'rejected');
end $function$

-- ##############################################################
-- svc_admin_reject_withdrawal(uuid,text)
-- قبل:
--  1. سبب الرفض مطلوب
--  2. طلب السحب مش موجود
--  3. الطلب ده اتراجع قبل كده (%)
-- بعد:
--  1. اكتب سبب الرفض.
--  2. طلب السحب مش موجود.
--  3. الطلب ده اتراجع قبل كده (%).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_reject_withdrawal(p_id uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare w public.svc_wallet_withdrawals;
begin
  perform public.svc_wallet_guard();
  perform public.svc_require_permission('finance.payouts');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'اكتب سبب الرفض.' using errcode = 'P0001'; end if;
  select * into w from public.svc_wallet_withdrawals where id = p_id for update;
  if w.id is null then raise exception 'طلب السحب مش موجود.' using errcode = 'P0001'; end if;
  if w.status <> 'pending' then raise exception 'الطلب ده اتراجع قبل كده (%).', w.status using errcode = 'P0001'; end if;
  update public.svc_wallet_withdrawals
     set status = 'rejected', reject_reason = btrim(p_reason), reviewed_by = auth.uid(), reviewed_at = now()
   where id = w.id;
  return jsonb_build_object('ok', true, 'withdrawal_id', w.id, 'status', 'rejected');
end $function$

-- ##############################################################
-- svc_admin_report_escalate(uuid,text)
-- قبل:
--  1. سبب التصعيد مطلوب
--  2. البلاغ مش موجود
--  3. البلاغ مقفول (%)
-- بعد:
--  1. اكتب سبب التصعيد.
--  2. البلاغ مش موجود.
--  3. البلاغ مقفول (%).
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_report_escalate(p_id uuid, p_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_reports;
begin
  perform public.svc_require_permission('moderation.reports');
  if coalesce(btrim(p_note), '') = '' then raise exception 'اكتب سبب التصعيد.' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_note, true);
  select * into r from public.svc_reports where id = p_id for update;
  if r.id is null then raise exception 'البلاغ مش موجود.' using errcode = 'P0001'; end if;
  if r.status in ('resolved','dismissed') then raise exception 'البلاغ مقفول (%).', r.status using errcode = 'P0001'; end if;
  update public.svc_reports set status = 'escalated', handled_by = auth.uid(), handled_at = now(),
         action_note = p_note where id = r.id;
  perform public.svc_audit_write('report_escalate', 'report', r.id::text,
    jsonb_build_object('status', r.status), jsonb_build_object('status', 'escalated', 'note', p_note), p_note);
  return jsonb_build_object('ok', true, 'id', r.id, 'status', 'escalated');
end $function$

-- ##############################################################
-- svc_admin_report_reply(uuid,text)
-- قبل:
--  1. نص الرد مطلوب
--  2. البلاغ مش موجود
-- بعد:
--  1. اكتب نص الرد.
--  2. البلاغ مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_report_reply(p_id uuid, p_body text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_reports; nid uuid;
begin
  perform public.svc_require_permission('moderation.reports');
  if coalesce(btrim(p_body), '') = '' then raise exception 'اكتب نص الرد.' using errcode = 'P0001'; end if;
  perform set_config('app.reason', left(p_body, 200), true);
  select * into r from public.svc_reports where id = p_id for update;
  if r.id is null then raise exception 'البلاغ مش موجود.' using errcode = 'P0001'; end if;
  insert into public.svc_notifications(user_id, kind, title, body, link)
  values (r.reporter_id, 'admin', 'رد الإدارة على بلاغك', p_body, '/reports/' || r.id::text)
  returning id into nid;
  perform public.svc_audit_write('report_reply', 'report', r.id::text, null,
    jsonb_build_object('notification_id', nid, 'body', p_body), left(p_body, 200));
  return jsonb_build_object('ok', true, 'notification_id', nid, 'reporter_id', r.reporter_id);
end $function$

-- ##############################################################
-- svc_admin_report_resolve(uuid,text,text,text)
-- قبل:
--  1. حالة غير مسموحة: % (المسموح: in_review / reviewing / escalated / resolved / dismissed)
--  2. البلاغ مش موجود
--  3. البلاغ مقفول (%) — مينفعش يترجع مفتوح
-- بعد:
--  1. الحالة % مش مسموحة. المسموح: مراجعة، تصعيد، محلول، مرفوض.
--  2. البلاغ مش موجود.
--  3. البلاغ مقفول (%). مينفعش يترجع مفتوح.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_report_resolve(p_id uuid, p_status text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_reports;
begin
  perform public.svc_require_permission('moderation.reports');
  perform set_config('app.reason', coalesce(p_reason, p_note, ''), true);
  if p_status not in ('in_review','reviewing','escalated','resolved','dismissed') then
    raise exception 'الحالة % مش مسموحة. المسموح: مراجعة، تصعيد، محلول، مرفوض.', p_status using errcode = 'P0001';
  end if;
  select * into r from public.svc_reports where id = p_id for update;
  if r.id is null then raise exception 'البلاغ مش موجود.' using errcode = 'P0001'; end if;
  if r.status in ('resolved','dismissed') and p_status not in ('resolved','dismissed') then
    raise exception 'البلاغ مقفول (%). مينفعش يترجع مفتوح.', r.status using errcode = 'P0001';
  end if;
  update public.svc_reports set status = p_status, handled_by = auth.uid(), handled_at = now(),
         action_note = coalesce(p_note, action_note)
   where id = r.id;
  perform public.svc_audit_write('report_status', 'report', r.id::text,
    jsonb_build_object('status', r.status, 'note', r.action_note),
    jsonb_build_object('status', p_status, 'note', p_note), coalesce(p_reason, p_note));
  if p_status in ('resolved','dismissed') then
    perform public.svc_notify(r.reporter_id, 'admin', 'تم إغلاق بلاغك',
      coalesce(p_note, 'الإدارة راجعت البلاغ وقفلته.'), null);
  end if;
  return jsonb_build_object('ok', true, 'id', r.id, 'from', r.status, 'status', p_status);
end $function$

-- ##############################################################
-- svc_admin_reset_password(uuid)
-- قبل:
--  1. حدّد المستخدم
--  2. المستخدم مش موجود
--  3. حساب الدخول مش موجود
--  4. التحقق فشل: كلمة السر ماتكتبتش
--  5. التحقق فشل: كلمة السر مابتغيّرتش
-- بعد:
--  1. حدّد المستخدم الأول.
--  2. المستخدم مش موجود.
--  3. حساب الدخول مش موجود.
--  4. التحقق فشل: كلمة السر ماتكتبتش.
--  5. التحقق فشل: كلمة السر مابتغيّرتش.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_reset_password(p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare
  v_alphabet text := 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_letters  text := 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ';
  v_digits   text := '23456789';
  v_pwd text := '';
  v_old text;
  v_new text;
  v_i int;
begin
  perform public.svc_require_permission('users.roles');
  if p_user is null then raise exception 'حدّد المستخدم الأول.' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.svc_profiles where user_id = p_user) then
    raise exception 'المستخدم مش موجود.' using errcode = 'P0001';
  end if;
  if not exists (select 1 from auth.users where id = p_user) then
    raise exception 'حساب الدخول مش موجود.' using errcode = 'P0001';
  end if;

  -- ١٠ خانات: حرف + رقم مضمونين، والباقي عشوائي من الأبجدية
  v_pwd := substr(v_letters, 1 + floor(random() * length(v_letters))::int, 1)
        || substr(v_digits,  1 + floor(random() * length(v_digits))::int, 1);
  for v_i in 1..8 loop
    v_pwd := v_pwd || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1);
  end loop;
  -- نقلب أول خانتين لآخر النص عشان ميبقوش في مكان ثابت
  v_pwd := substr(v_pwd, 3) || substr(v_pwd, 1, 2);

  select encrypted_password into v_old from auth.users where id = p_user;

  execute 'update auth.users set encrypted_password = crypt($1, gen_salt(''bf'')), updated_at = now() where id = $2'
    using v_pwd, p_user;

  select encrypted_password into v_new from auth.users where id = p_user;
  if v_new is null then raise exception 'التحقق فشل: كلمة السر ماتكتبتش.' using errcode = 'P0001'; end if;
  if v_new = v_old then raise exception 'التحقق فشل: كلمة السر مابتغيّرتش.' using errcode = 'P0001'; end if;

  update public.svc_profiles set must_change_password = true where user_id = p_user;

  -- سجل تدقيق: مين عملها ولمين وامتى — من غير الباسورد
  perform public.svc_audit_write('admin_reset_password', 'profile', p_user::text,
    null, jsonb_build_object('must_change_password', true),
    'إعادة تعيين كلمة السر بواسطة الإدارة');

  return jsonb_build_object(
    'ok', true,
    'user_id', p_user,
    'temp_password', v_pwd,
    'must_change_password', true
  );
end $function$

-- ##############################################################
-- svc_admin_retention_extras(boolean)
-- قبل:
--  1. تنفيذ سياسة الاحتفاظ مقفول — افتح السويتش retention_enabled الأول
-- بعد:
--  1. تنفيذ سياسة الاحتفاظ مقفول. افتح السويتش الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_retention_extras(p_dry_run boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  -- الجداول المسموح مسح صفوفها من هنا (قايمة مقفولة، مش أي جدول)
  c_deletable constant text[] := array['svc_errors','svc_error_groups','svc_admin_alerts'];
  c_cap       constant int    := 500;

  p        record;
  v_cnt    integer;
  v_aff    integer;
  v_cut    timestamptz;
  v_col    text;
  v_status text;
  v_items  jsonb := '[]'::jsonb;
begin
  perform public.svc_require_permission('settings.write');

  if not p_dry_run and not public.svc_retention_enabled() then
    raise exception 'تنفيذ سياسة الاحتفاظ مقفول. افتح السويتش الأول.'
      using errcode = 'P0001';
  end if;

  for p in
    select * from public.svc_retention_policy
     where enabled and action in ('deactivate','delete_rows')
     order by code
  loop
    v_cnt := 0; v_aff := 0; v_status := 'ok'; v_col := 'created_at';
    v_cut := now() - make_interval(months => greatest(p.months, 1));

    if to_regclass('public.' || p.target) is null then
      v_status := 'skip: table not found';

    elsif p.action = 'deactivate' then
      if not exists (select 1 from information_schema.columns
                      where table_schema='public' and table_name=p.target and column_name='is_active') then
        v_status := 'skip: is_active missing';
      else
        if not exists (select 1 from information_schema.columns
                        where table_schema='public' and table_name=p.target and column_name='ends_at') then
          v_col := 'created_at';
          v_status := 'ok (ends_at مش موجود — استخدمت created_at)';
        else
          v_col := 'ends_at';
        end if;

        execute format('select count(*) from public.%I where is_active and %I < $1', p.target, v_col)
          into v_cnt using v_cut;

        if not p_dry_run and v_cnt > 0 then
          execute format('update public.%I set is_active = false where is_active and %I < $1', p.target, v_col)
            using v_cut;
          get diagnostics v_aff = row_count;
        end if;
      end if;

    elsif p.action = 'delete_rows' then
      if not (p.target = any(c_deletable)) then
        v_status := 'skip: مش في القايمة المسموحة';
      else
        -- svc_error_groups مفيهاش created_at — القياس على آخر ظهور
        if p.target = 'svc_error_groups' then
          v_col := 'last_seen';
        end if;

        if not exists (select 1 from information_schema.columns
                        where table_schema='public' and table_name=p.target and column_name=v_col) then
          v_status := 'skip: column not found';
        else
          execute format('select count(*) from public.%I where %I < $1', p.target, v_col)
            into v_cnt using v_cut;

          if not p_dry_run and v_cnt > 0 then
            if p.target = 'svc_error_groups' then
              -- صفوف المستخدمين المتأثرين بتتمسح مع مجموعتها
              execute format(
                'delete from public.svc_error_group_users u
                  where u.fingerprint in (select g.fingerprint from public.svc_error_groups g
                                           where g.%I < $1 order by g.%I limit $2)', v_col, v_col)
                using v_cut, c_cap;
            end if;

            execute format(
              'delete from public.%I where %I < $1', p.target, v_col)
              using v_cut;
            get diagnostics v_aff = row_count;
          end if;
        end if;
      end if;
    end if;

    v_items := v_items || jsonb_build_object(
      'code', p.code, 'target', p.target, 'action', p.action,
      'column', v_col, 'cutoff', v_cut,
      'candidates', v_cnt, 'affected', v_aff, 'result', v_status
    );
  end loop;

  return jsonb_build_object(
    'ok', true,
    'dry_run', p_dry_run,
    'retention_enabled', public.svc_retention_enabled(),
    'items', v_items
  );
end $function$

-- ##############################################################
-- svc_admin_retention_run(boolean)
-- قبل:
--  1. تنفيذ سياسة الاحتفاظ مقفول — افتح السويتش retention_enabled الأول
-- بعد:
--  1. تنفيذ سياسة الاحتفاظ مقفول. افتح السويتش الأول.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_retention_run(p_dry_run boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p public.svc_retention_policy; ids uuid[]; paths text[]; n bigint; done_n bigint;
        cap int := 500; res jsonb := '[]'::jsonb; total bigint := 0;
begin
  perform public.svc_require_permission('settings.write');
  if p_dry_run then return public.svc_admin_retention_preview(); end if;
  if not public.svc_retention_enabled() then
    raise exception 'تنفيذ سياسة الاحتفاظ مقفول. افتح السويتش الأول.' using errcode = 'P0001';
  end if;

  for p in select * from public.svc_retention_policy where enabled and action <> 'keep' order by code loop
    done_n := 0;
    if p.code = 'orders_anonymize' then
      with sel as (
        select o.id from public.svc_orders o
         where o.status in ('completed','cancelled')
           and o.updated_at < now() - make_interval(months => p.months)
           and (o.address_text is not null or o.lat is not null or o.lng is not null
                or coalesce(o.description,'') not in ('','[محذوف بالسياسة]'))
         order by o.updated_at limit cap)
      update public.svc_orders o set address_text = null, lat = null, lng = null,
             description = '[محذوف بالسياسة]', updated_at = o.updated_at
       where o.id in (select id from sel);
      get diagnostics done_n = row_count;

    elsif p.code = 'order_media_files' then
      perform set_config('storage.allow_delete_query', 'true', true);
      select array_agg(m.id), array_agg(m.file_path) into ids, paths from (
        select m.id, m.file_path from public.svc_order_media m
          join public.svc_orders o on o.id = m.order_id
         where o.status in ('completed','cancelled')
           and o.updated_at < now() - make_interval(months => p.months)
         order by m.created_at limit cap) m;
      if ids is not null then
        delete from storage.objects so
         where so.bucket_id = 'svc-order-photos'
           and (so.name = any(paths) or so.name = any(select 'svc-order-photos/'||x from unnest(paths) x));
        delete from public.svc_order_media m where m.id = any(ids);
        get diagnostics done_n = row_count;
      end if;

    elsif p.code = 'provider_docs_rejected' then
      perform set_config('storage.allow_delete_query', 'true', true);
      select array_agg(d.id), array_agg(d.file_path) into ids, paths from (
        select d.id, d.file_path from public.svc_provider_docs d
         where d.status = 'rejected'
           and coalesce(d.reviewed_at, d.created_at) < now() - make_interval(months => p.months)
         order by d.created_at limit cap) d;
      if ids is not null then
        delete from storage.objects so
         where so.bucket_id = 'svc-provider-docs'
           and (so.name = any(paths) or so.name = any(select 'svc-provider-docs/'||x from unnest(paths) x));
        delete from public.svc_provider_docs d where d.id = any(ids);
        get diagnostics done_n = row_count;
      end if;

    elsif p.action = 'delete_rows' and p.target in
          ('svc_messages','svc_notifications','svc_push_outbox','svc_quote_events','svc_audit','svc_reports','svc_disputes') then
      execute format('delete from public.%I t where t.id in (select t2.id from public.%I t2 where t2.created_at < now() - make_interval(months => $1) order by t2.created_at limit $2)',
                     p.target, p.target) using p.months, cap;
      get diagnostics done_n = row_count;
    end if;

    total := total + coalesce(done_n, 0);
    res := res || jsonb_build_object('code', p.code, 'target', p.target, 'action', p.action, 'affected', coalesce(done_n,0));
  end loop;

  perform public.svc_audit_write('retention_run', 'svc_retention_policy', null, null,
                                 jsonb_build_object('total', total, 'items', res), 'تشغيل سياسة الاحتفاظ');
  return jsonb_build_object('ok', true, 'dry_run', false, 'total_affected', total, 'items', res);
end $function$

-- ##############################################################
-- svc_admin_review_moderate(uuid,boolean,text)
-- قبل:
--  1. سبب الإخفاء/الإظهار مطلوب
--  2. التقييم مش موجود
-- بعد:
--  1. اكتب سبب الإخفاء أو الإظهار.
--  2. التقييم مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_review_moderate(p_review uuid, p_hide boolean, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare rv public.svc_reviews; puid uuid;
begin
  perform public.svc_require_permission('moderation.content');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'اكتب سبب الإخفاء أو الإظهار.' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_reason, true);
  select * into rv from public.svc_reviews where id = p_review for update;
  if rv.id is null then raise exception 'التقييم مش موجود.' using errcode = 'P0001'; end if;
  if rv.is_hidden = p_hide then
    return jsonb_build_object('ok', true, 'id', rv.id, 'hidden', p_hide, 'changed', false);
  end if;
  update public.svc_reviews set is_hidden = p_hide where id = rv.id;
  perform public.svc_audit_write(case when p_hide then 'review_hide' else 'review_show' end, 'review', rv.id::text,
    jsonb_build_object('is_hidden', rv.is_hidden), jsonb_build_object('is_hidden', p_hide), p_reason);
  select user_id into puid from public.svc_providers where id = rv.provider_id;
  if p_hide and puid is not null then
    perform public.svc_notify(puid, 'admin', 'تم إخفاء تقييم', 'الإدارة أخفت تقييم على حسابك بعد المراجعة.', null);
  end if;
  return jsonb_build_object('ok', true, 'id', rv.id, 'hidden', p_hide, 'changed', true);
end $function$

-- ##############################################################
-- svc_admin_service_area_set(uuid,uuid,text,text,text)
-- قبل:
--  1. حالة غير معروفة: %
-- بعد:
--  1. الحالة % مش معروفة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_service_area_set(p_service uuid, p_village uuid, p_state text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare before_row jsonb; after_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  select to_jsonb(x) into before_row from public.svc_service_areas x
   where x.service_id = p_service and x.village_id = p_village;

  if p_state is null or btrim(p_state) = '' then
    delete from public.svc_service_areas where service_id = p_service and village_id = p_village;
    perform public.svc_audit_write('service_area_clear','service',p_service::text,before_row,
      jsonb_build_object('village_id',p_village,'state',null),p_reason);
    return jsonb_build_object('ok', true, 'state', null);
  end if;

  if p_state not in ('available','no_provider','coming_soon','disabled','needs_verified_provider','other_areas_only') then
    raise exception 'الحالة % مش معروفة.', p_state using errcode='P0001';
  end if;

  insert into public.svc_service_areas(service_id, village_id, state, note, updated_by, updated_at)
  values (p_service, p_village, p_state, p_note, auth.uid(), now())
  on conflict (service_id, village_id) do update
     set state = excluded.state, note = excluded.note, updated_by = auth.uid(), updated_at = now()
  returning to_jsonb(svc_service_areas) into after_row;

  perform public.svc_audit_write('service_area_set','service',p_service::text,before_row,after_row,p_reason);
  return jsonb_build_object('ok', true, 'state', p_state);
end $function$

-- ##############################################################
-- svc_admin_service_media_clear(uuid,text,text)
-- قبل:
--  1. النوع لازم icon أو image
--  2. الخدمة مش موجودة
-- بعد:
--  1. النوع لازم أيقونة أو صورة.
--  2. الخدمة مش موجودة. اختار خدمة تانية.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_service_media_clear(p_service uuid, p_kind text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_services; before jsonb; prev text;
begin
  perform public.svc_require_permission('catalog.write');
  if p_kind not in ('icon','image') then raise exception 'النوع لازم أيقونة أو صورة.' using errcode='P0001'; end if;
  select * into s from public.svc_services where id = p_service for update;
  if s.id is null then raise exception 'الخدمة مش موجودة. اختار خدمة تانية.' using errcode='P0001'; end if;
  before := jsonb_build_object('icon', s.icon, 'image_url', s.image_url);

  if p_kind = 'image' then
    prev := s.image_url;
    update public.svc_services set image_url = null where id = s.id;
  else
    prev := s.icon;
    update public.svc_services set icon = null where id = s.id;
  end if;

  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_audit_write('service_media_clear', 'service', s.id::text, before,
    jsonb_build_object('kind', p_kind, 'cleared', prev), p_reason);
  return jsonb_build_object('ok', true, 'id', s.id, 'kind', p_kind, 'cleared', prev);
end $function$

-- ##############################################################
-- svc_admin_service_media_set(uuid,text,text,text)
-- قبل:
--  1. النوع لازم icon أو image
--  2. الخدمة مش موجودة
--  3. الأيقونة فاضية
-- بعد:
--  1. النوع لازم أيقونة أو صورة.
--  2. الخدمة مش موجودة. اختار خدمة تانية.
--  3. الأيقونة فاضية. اختار أيقونة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_service_media_set(p_service uuid, p_kind text, p_value text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_services; before jsonb;
begin
  perform public.svc_require_permission('catalog.write');
  if p_kind not in ('icon','image') then raise exception 'النوع لازم أيقونة أو صورة.' using errcode='P0001'; end if;
  select * into s from public.svc_services where id = p_service for update;
  if s.id is null then raise exception 'الخدمة مش موجودة. اختار خدمة تانية.' using errcode='P0001'; end if;
  before := jsonb_build_object('icon', s.icon, 'image_url', s.image_url);

  if p_kind = 'image' then
    perform public.svc_catalog_image_check(p_value);
    update public.svc_services set image_url = btrim(p_value) where id = s.id;
  else
    if coalesce(btrim(p_value),'') = '' then raise exception 'الأيقونة فاضية. اختار أيقونة.' using errcode='P0001'; end if;
    if p_value like 'http%' or position('/' in p_value) > 0 then
      perform public.svc_catalog_image_check(p_value);
    end if;
    update public.svc_services set icon = btrim(p_value) where id = s.id;
  end if;

  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_audit_write('service_media_set', 'service', s.id::text, before,
    jsonb_build_object('kind', p_kind, 'value', btrim(p_value)), p_reason);
  return jsonb_build_object('ok', true, 'id', s.id, 'kind', p_kind, 'value', btrim(p_value));
end $function$

-- ##############################################################
-- svc_admin_service_requirement_save(jsonb,text)
-- قبل:
--  1. الخدمة ونوع المستند مطلوبين
-- بعد:
--  1. حدّد الخدمة ونوع المستند.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_service_requirement_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_service_requirements; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if coalesce(p->>'service_id','') = '' or coalesce(p->>'doc_kind','') = '' then
    raise exception 'حدّد الخدمة ونوع المستند.' using errcode='P0001';
  end if;
  select to_jsonb(x) into before_row from public.svc_service_requirements x
   where x.service_id = (p->>'service_id')::uuid and x.doc_kind = p->>'doc_kind';
  insert into public.svc_service_requirements(service_id, doc_kind, is_required, needs_review, note, is_test)
  values ((p->>'service_id')::uuid, p->>'doc_kind', coalesce((p->>'is_required')::boolean,true),
          coalesce((p->>'needs_review')::boolean,true), p->>'note',
          coalesce((p->>'is_test')::boolean, false))
  on conflict (service_id, doc_kind) do update
     set is_required = excluded.is_required, needs_review = excluded.needs_review,
         note = excluded.note, is_test = excluded.is_test
  returning * into r;
  perform public.svc_audit_write('service_requirement_save', 'service_requirement', r.id::text,
                                 before_row, to_jsonb(r), p_reason);
  return to_jsonb(r);
end $function$

-- ##############################################################
-- svc_admin_service_save(jsonb,text)
-- قبل:
--  1. الخدمة مش موجودة
-- بعد:
--  1. الخدمة مش موجودة. اختار خدمة تانية.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_service_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_services; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if coalesce(p->>'id','') <> '' then
    select * into s from public.svc_services where id = (p->>'id')::uuid;
    if s.id is null then raise exception 'الخدمة مش موجودة. اختار خدمة تانية.' using errcode='P0001'; end if;
    before_row := to_jsonb(s);
    update public.svc_services set
      name_ar = coalesce(p->>'name', name_ar),
      icon = coalesce(p->>'icon', icon),
      needs_license = coalesce((p->>'needs_license')::boolean, needs_license),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active),
      category_id = coalesce((p->>'category_id')::uuid, category_id),
      description_ar = coalesce(p->>'description', description_ar),
      image_url = coalesce(p->>'image_url', image_url),
      is_test = coalesce((p->>'is_test')::boolean, is_test)
     where id = (p->>'id')::uuid returning * into s;
  else
    -- إصلاح: الإنشاء كان بيتجاهل is_active ويخزّن true دايمًا
    insert into public.svc_services(category_id, slug, name_ar, icon, needs_license, sort, description_ar,
                                    image_url, is_active, is_test)
    values ((p->>'category_id')::uuid, coalesce(p->>'slug','svc-'||substr(gen_random_uuid()::text,1,6)),
            p->>'name', p->>'icon', coalesce((p->>'needs_license')::boolean,false), coalesce((p->>'sort')::int,100),
            p->>'description', p->>'image_url', coalesce((p->>'is_active')::boolean, true),
            coalesce((p->>'is_test')::boolean, false))
    returning * into s;
  end if;
  if s.id is null then raise exception 'الخدمة مش موجودة. اختار خدمة تانية.' using errcode='P0001'; end if;
  perform public.svc_audit_write('service_save', 'service', s.id::text, before_row, to_jsonb(s), p_reason);
  return to_jsonb(s);
end $function$

-- ##############################################################
-- svc_admin_settings_patch(jsonb,text)
-- قبل:
--  1. لازم تبعت كائن JSON
--  2. مفاتيح غير معروفة: %
-- بعد:
--  1. ابعت البيانات في شكل JSON.
--  2. مفاتيح غير معروفة: %.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_settings_patch(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  allowed text[] := array['provider_response_min','max_quote_targets','max_counters','max_orders_per_day',
                          'auto_review_hours','min_order_amount','hide_test_data','support_phone',
                          'marketplace_enabled','contact_email','contact_whatsapp','contact_address'];
  bad text[];
  before_row jsonb; after_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform svc_require_permission('settings.write');

  if p is null or jsonb_typeof(p) <> 'object' then
    raise exception 'ابعت البيانات في شكل JSON.' using errcode = 'P0001';
  end if;

  select array_agg(k) into bad from jsonb_object_keys(p) k where k <> all (allowed);
  if bad is not null then
    raise exception 'مفاتيح غير معروفة: %.', array_to_string(bad, ', ') using errcode = 'P0001';
  end if;

  select to_jsonb(s) into before_row from public.svc_settings s where s.id = 1;
  update public.svc_settings set
    provider_response_min = case when p ? 'provider_response_min' then nullif(p->>'provider_response_min','')::int else provider_response_min end,
    max_quote_targets     = case when p ? 'max_quote_targets'     then nullif(p->>'max_quote_targets','')::int     else max_quote_targets end,
    max_counters          = case when p ? 'max_counters'          then nullif(p->>'max_counters','')::int          else max_counters end,
    max_orders_per_day    = case when p ? 'max_orders_per_day'    then nullif(p->>'max_orders_per_day','')::int    else max_orders_per_day end,
    auto_review_hours     = case when p ? 'auto_review_hours'     then nullif(p->>'auto_review_hours','')::int     else auto_review_hours end,
    min_order_amount      = case when p ? 'min_order_amount'      then nullif(p->>'min_order_amount','')::numeric  else min_order_amount end,
    hide_test_data        = case when p ? 'hide_test_data'        then nullif(p->>'hide_test_data','')::boolean    else hide_test_data end,
    marketplace_enabled   = case when p ? 'marketplace_enabled'   then nullif(p->>'marketplace_enabled','')::boolean else marketplace_enabled end,
    support_phone         = case when p ? 'support_phone'         then nullif(p->>'support_phone','')            else support_phone end,
    contact_email         = case when p ? 'contact_email'         then nullif(p->>'contact_email','')            else contact_email end,
    contact_whatsapp      = case when p ? 'contact_whatsapp'      then nullif(p->>'contact_whatsapp','')         else contact_whatsapp end,
    contact_address       = case when p ? 'contact_address'       then nullif(p->>'contact_address','')          else contact_address end,
    updated_at = now()
  where id = 1 returning to_jsonb(svc_settings) into after_row;

  perform public.svc_audit_write('settings_patch', 'svc_settings', '1', before_row, after_row, p_reason);
  return after_row;
end $function$

-- ##############################################################
-- svc_admin_specialization_save(jsonb,text)
-- قبل:
--  1. التخصص مش موجود
-- بعد:
--  1. التخصص مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_specialization_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_specializations; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if coalesce(p->>'id','') <> '' then
    select to_jsonb(x) into before_row from public.svc_specializations x where x.id = (p->>'id')::uuid;
    update public.svc_specializations set
      name_ar = coalesce(p->>'name', name_ar),
      description_ar = coalesce(p->>'description', description_ar),
      icon = coalesce(p->>'icon', icon),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active)
     where id = (p->>'id')::uuid returning * into s;
  else
    insert into public.svc_specializations(service_id, slug, name_ar, description_ar, icon, sort)
    values ((p->>'service_id')::uuid, coalesce(p->>'slug','sp-'||substr(gen_random_uuid()::text,1,6)),
            p->>'name', p->>'description', p->>'icon', coalesce((p->>'sort')::int,100))
    returning * into s;
  end if;
  if s.id is null then raise exception 'التخصص مش موجود.' using errcode='P0001'; end if;
  perform public.svc_audit_write('specialization_save','specialization',s.id::text,before_row,to_jsonb(s),p_reason);
  return to_jsonb(s);
end $function$

-- ##############################################################
-- svc_admin_standing_set(uuid,uuid,jsonb,text)
-- قبل:
--  1. البطولة مش موجودة
-- بعد:
--  1. البطولة مش موجودة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_standing_set(p_tournament uuid, p_team uuid, p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare sid uuid;
begin
  perform public.svc_require_permission('community.write');
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if not exists (select 1 from public.svc_sports_tournaments where id = p_tournament) then
    raise exception 'البطولة مش موجودة.' using errcode = 'P0001';
  end if;
  insert into public.svc_sports_standings(tournament_id, team_id, played, won, drawn, lost, goals_for, goals_against, points)
  values (p_tournament, p_team, coalesce((p->>'played')::int,0), coalesce((p->>'won')::int,0),
          coalesce((p->>'drawn')::int,0), coalesce((p->>'lost')::int,0),
          coalesce((p->>'goals_for')::int,0), coalesce((p->>'goals_against')::int,0), coalesce((p->>'points')::int,0))
  on conflict (tournament_id, team_id) do update set
    played = excluded.played, won = excluded.won, drawn = excluded.drawn, lost = excluded.lost,
    goals_for = excluded.goals_for, goals_against = excluded.goals_against, points = excluded.points, updated_at = now()
  returning id into sid;
  perform public.svc_audit_write('standing_set', 'sports_standing', sid::text, null, p, p_reason);
  return jsonb_build_object('ok', true, 'id', sid);
end $function$

-- ##############################################################
-- svc_admin_template_save(jsonb,text)
-- قبل:
--  1. كود القالب مطلوب
--  2. عنوان ونص القالب مطلوبين
-- بعد:
--  1. كود القالب مطلوب.
--  2. اكتب عنوان القالب ونصه.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_template_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_code text := nullif(btrim(coalesce(p->>'code','')), ''); t public.svc_notification_templates;
begin
  perform public.svc_require_permission('notifications.send');
  if v_code is null then raise exception 'كود القالب مطلوب.' using errcode = 'P0001'; end if;
  if coalesce(btrim(p->>'title'),'') = '' or coalesce(btrim(p->>'body'),'') = '' then
    raise exception 'اكتب عنوان القالب ونصه.' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  select * into t from public.svc_notification_templates where svc_notification_templates.code = v_code for update;
  insert into public.svc_notification_templates(code, title, body, kind, is_active, updated_by)
  values (v_code, p->>'title', p->>'body', coalesce(p->>'kind','admin'), coalesce((p->>'is_active')::boolean, true), auth.uid())
  on conflict (code) do update set title = excluded.title, body = excluded.body, kind = excluded.kind,
    is_active = excluded.is_active, updated_by = auth.uid(), updated_at = now();
  perform public.svc_audit_write('template_save', 'notification_template', v_code,
    case when t.code is null then null else jsonb_build_object('title', t.title, 'body', t.body, 'is_active', t.is_active) end,
    jsonb_build_object('title', p->>'title', 'body', p->>'body', 'is_active', coalesce((p->>'is_active')::boolean, true)), p_reason);
  return jsonb_build_object('ok', true, 'code', v_code);
end $function$

-- ##############################################################
-- svc_admin_tournament_save(jsonb,text)
-- قبل:
--  1. اسم البطولة مطلوب
--  2. البطولة مش موجودة
-- بعد:
--  1. اكتب اسم البطولة.
--  2. البطولة مش موجودة.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_tournament_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare tid uuid; old public.svc_sports_tournaments;
begin
  perform public.svc_require_permission('community.write');
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(btrim(p->>'name'), '') = '' then raise exception 'اكتب اسم البطولة.' using errcode = 'P0001'; end if;
  if (p->>'id') is null or p->>'id' = '' then
    insert into public.svc_sports_tournaments(name, sport, village_id, starts_on, ends_on, status, notes, created_by)
    values (p->>'name', coalesce(p->>'sport','football'), nullif(p->>'village_id','')::uuid,
            nullif(p->>'starts_on','')::date, nullif(p->>'ends_on','')::date,
            coalesce(p->>'status','draft'), p->>'notes', auth.uid())
    returning id into tid;
  else
    tid := (p->>'id')::uuid;
    select * into old from public.svc_sports_tournaments where id = tid for update;
    if old.id is null then raise exception 'البطولة مش موجودة.' using errcode = 'P0001'; end if;
    update public.svc_sports_tournaments set
      name = coalesce(p->>'name', name), sport = coalesce(p->>'sport', sport),
      village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
      starts_on = coalesce(nullif(p->>'starts_on','')::date, starts_on),
      ends_on = coalesce(nullif(p->>'ends_on','')::date, ends_on),
      status = coalesce(p->>'status', status), notes = coalesce(p->>'notes', notes), updated_at = now()
     where id = tid;
  end if;
  perform public.svc_audit_write('tournament_save', 'sports_tournament', tid::text,
    case when old.id is null then null else jsonb_build_object('name', old.name, 'status', old.status) end,
    jsonb_build_object('name', p->>'name', 'status', coalesce(p->>'status','draft')), p_reason);
  return jsonb_build_object('ok', true, 'id', tid);
end $function$

-- ##############################################################
-- svc_admin_user_set_test(uuid,boolean,text)
-- قبل:
--  1. المستخدم مطلوب
--  2. المستخدم مش موجود
-- بعد:
--  1. حدّد المستخدم.
--  2. المستخدم مش موجود.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_user_set_test(p_user uuid, p_is_test boolean, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare before_row jsonb; after_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_permission('users.block');
  if p_user is null then raise exception 'حدّد المستخدم.' using errcode = 'P0001'; end if;

  select to_jsonb(x) into before_row from public.svc_profiles x where x.user_id = p_user;
  if before_row is null then raise exception 'المستخدم مش موجود.' using errcode = 'P0001'; end if;

  if coalesce(p_is_test, false) then
    update public.svc_profiles set is_test = true, is_blocked = true, updated_at = now()
     where user_id = p_user returning to_jsonb(svc_profiles) into after_row;
    update auth.users set banned_until = 'infinity'::timestamptz where id = p_user;
  else
    update public.svc_profiles set is_test = false, updated_at = now()
     where user_id = p_user returning to_jsonb(svc_profiles) into after_row;
  end if;

  perform public.svc_audit_write('user_set_test', 'profile', p_user::text, before_row, after_row, p_reason);

  return jsonb_build_object('ok', true, 'user_id', p_user,
    'is_test', (select is_test from public.svc_profiles where user_id = p_user),
    'is_blocked', (select is_blocked from public.svc_profiles where user_id = p_user));
end $function$

-- ##############################################################
-- svc_admin_violation_confirm(uuid,text)
-- قبل:
--  1. اكتب أساس التأكيد
--  2. لازم تعدّي على المراجعة المالية قبل التأكيد
-- بعد:
--  1. اكتب أساس التأكيد.
--  2. المراجعة المالية الأول، وبعدها التأكيد.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_violation_confirm(p_report uuid, p_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('moderation.reports');
  if length(btrim(coalesce(p_note,''))) < 5 then raise exception 'اكتب أساس التأكيد.' using errcode='P0001'; end if;
  if not exists (select 1 from public.svc_violation_actions where report_id = p_report and step = 'financial_review') then
    raise exception 'المراجعة المالية الأول، وبعدها التأكيد.' using errcode='P0001'; end if;
  update public.svc_violation_reports set status = 'confirmed', updated_at = now() where id = p_report and status <> 'dismissed';
  perform public.svc_audit_write('violation_confirm','violation', p_report::text, null, null, p_note);
  return jsonb_build_object('ok', true);
end $function$

-- ##############################################################
-- svc_admin_violation_step(uuid,text,text,integer)
-- قبل:
--  1. لازم مراجع بشري
--  2. اكتب سبب القرار
--  3. البلاغ مش موجود
--  4. البلاغ اتقفل
--  5. إجراء غير معروف
--  6. لازم تعدّي على خطوة % الأول
--  7. الإجراء ده بعد تأكيد المخالفة بعد المراجعة بس
--  8. مفيش مزوّد محدد في البلاغ
--  9. مدة التقييد من ١ لـ٣٠ يوم
-- بعد:
--  1. محتاج مراجع بشري.
--  2. اكتب سبب القرار.
--  3. البلاغ مش موجود.
--  4. البلاغ اتقفل.
--  5. الإجراء مش معروف.
--  6. عدّي خطوة % الأول.
--  7. الإجراء ده بعد المراجعة وتأكيد المخالفة.
--  8. البلاغ مش محدد فيه مزوّد.
--  9. مدة التقييد من ١ لـ٣٠ يوم.
-- ##############################################################
CREATE OR REPLACE FUNCTION public.svc_admin_violation_step(p_report uuid, p_step text, p_reason text, p_days integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_violation_reports; ord text[] := array['notice','clarification_request','financial_review','temporary_restriction','suspension','termination'];
        idx int; prev text; has_prev boolean;
begin
  perform public.svc_require_permission('moderation.reports');
  if auth.uid() is null then raise exception 'محتاج مراجع بشري.' using errcode='P0001'; end if;
  if length(btrim(coalesce(p_reason,''))) < 5 then raise exception 'اكتب سبب القرار.' using errcode='P0001'; end if;
  select * into r from public.svc_violation_reports where id = p_report for update;
  if r.id is null then raise exception 'البلاغ مش موجود.' using errcode='P0001'; end if;
  if r.status = 'dismissed' then raise exception 'البلاغ اتقفل.' using errcode='P0001'; end if;
  if p_step = 'dismissed' then
    insert into public.svc_violation_actions(report_id, step, reason, decided_by) values (r.id, 'dismissed', p_reason, auth.uid());
    update public.svc_violation_reports set status = 'dismissed', updated_at = now() where id = r.id;
    return jsonb_build_object('ok', true, 'status', 'dismissed');
  end if;
  idx := array_position(ord, p_step);
  if idx is null then raise exception 'الإجراء مش معروف.' using errcode='P0001'; end if;
  if idx > 1 then
    prev := ord[idx-1];
    select exists (select 1 from public.svc_violation_actions a where a.report_id = r.id and a.step = prev) into has_prev;
    if not has_prev then raise exception 'عدّي خطوة % الأول.', prev using errcode='P0001'; end if;
  end if;
  if idx >= 4 and r.status <> 'confirmed' then
    raise exception 'الإجراء ده بعد المراجعة وتأكيد المخالفة.' using errcode='P0001'; end if;
  if idx >= 4 and r.subject_provider is null then raise exception 'البلاغ مش محدد فيه مزوّد.' using errcode='P0001'; end if;
  insert into public.svc_violation_actions(report_id, step, reason, decided_by, until_at)
  values (r.id, p_step, p_reason, auth.uid(), case when p_days is not null then now() + make_interval(days => p_days) end);
  update public.svc_violation_reports set updated_at = now(),
         status = case when p_step = 'clarification_request' then 'needs_clarification'
                       when p_step = 'financial_review' then 'under_review' else status end where id = r.id;
  if p_step = 'temporary_restriction' then
    if p_days is null or p_days < 1 or p_days > 30 then raise exception 'مدة التقييد من ١ لـ٣٠ يوم.' using errcode='P0001'; end if;
    insert into public.svc_provider_restrictions(provider_id, report_id, until_at, reason, created_by)
    values (r.subject_provider, r.id, now() + make_interval(days => p_days), p_reason, auth.uid());
  elsif p_step = 'suspension' then
    update public.svc_providers set verification_status = 'suspended', updated_at = now() where id = r.subject_provider;
  end if;
  perform public.svc_audit_write('violation_step','violation', r.id::text, null, jsonb_build_object('step', p_step), p_reason);
  return jsonb_build_object('ok', true, 'step', p_step,
    'note', case when p_step = 'termination' then 'الإنهاء بيتسجل هنا؛ التنفيذ بالمراجعة اليدوية من شاشة المزوّدين' else 'اتسجل' end);
end $function$
