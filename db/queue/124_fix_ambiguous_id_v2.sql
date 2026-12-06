-- 124_fix_ambiguous_id_v2.sql — إصلاح خطأ 42702: column reference "id" is ambiguous
--
-- السبب: في 118 و119 كان فيه متغير معلن اسمه `id` جنب عمود `id` في نفس الاستعلام،
-- فـplpgsql مابقاش عارف `where id = p_order` يقصد مين ويرمي 42702.
-- الإصلاح: إعادة تعريف نفس الدوال الخمسة بنفس الاسم ونفس التوقيع ونفس شكل الرد،
-- والمتغيرات اتسمّت `v_id` / `v_expected`. مفيش أي تغيير في عمود ولا في رد.
--
-- الدوال: svc_payments_record_cash · svc_payments_create_electronic (118)
--         svc_commission_objection_open · svc_admin_agreement_publish (119)
--         svc_admin_violation_open (120)
--
-- الكاش والدفع الإلكتروني كانوا بيرموا 42702 على كل نداء قبل الملف ده.
-- الدوال هنا بتقرا بنداء `where id = <المعامل>` (عمود) وترجّع `into v_id` (متغير) — الاتنين متأكد منهم سطر بسطر.

begin;

-- ═══ ١) svc_payments_record_cash ═══
create or replace function public.svc_payments_record_cash(p_order uuid, p_amount numeric, p_key text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; pid uuid := public.svc_my_provider_id(); ex public.svc_payment_transactions;
        f public.svc_order_financials; v_expected numeric; v_id uuid; role text;
begin
  if coalesce(btrim(p_key),'') = '' then raise exception 'مفتاح التكرار مطلوب' using errcode='P0001'; end if;
  select * into ex from public.svc_payment_transactions where idempotency_key = p_key;
  if ex.id is not null then
    if ex.order_id <> p_order then raise exception 'المفتاح ده مستخدم لطلب تاني' using errcode='P0001'; end if;
    return jsonb_build_object('ok', true, 'duplicate', true, 'payment_id', ex.id);
  end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode='P0001'; end if;
  role := public.svc_actor_role_for(p_order);
  if role not in ('provider','admin') then raise exception 'تسجيل الكاش للمزوّد صاحب الطلب أو الإدارة' using errcode='P0001'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'المبلغ لازم يكون أكبر من صفر' using errcode='P0001'; end if;
  select * into f from public.svc_order_financials where order_id = o.id order by version desc limit 1;
  v_expected := case when f.id is null then coalesce(o.final_price, o.agreed_price)
              else f.service_value - f.discount + f.travel_fee + f.materials + f.taxes + f.other_fees end;
  if v_expected is not null and p_amount > v_expected * 1.5 then
    raise exception 'المبلغ (%) أعلى بكتير من المتوقع (%)', p_amount, v_expected using errcode='P0001';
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
end $f$;

-- ═══ ٢) svc_payments_create_electronic ═══
create or replace function public.svc_payments_create_electronic(p_order uuid, p_key text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; mode text; ex public.svc_payment_transactions; f public.svc_order_financials; v_expected numeric; v_id uuid;
begin
  select coalesce(s.payments_mode,'manual') into mode from public.svc_settings s where s.id = 1;
  if mode = 'manual' then raise exception 'الدفع الإلكتروني مش مفعّل' using errcode='P0001'; end if;
  if mode = 'live' then raise exception 'مزود الدفع مش مربوط لسه' using errcode='P0001'; end if;
  if coalesce(btrim(p_key),'') = '' then raise exception 'مفتاح التكرار مطلوب' using errcode='P0001'; end if;
  select * into ex from public.svc_payment_transactions where idempotency_key = p_key;
  if ex.id is not null then return jsonb_build_object('ok', true, 'duplicate', true, 'payment_id', ex.id); end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode='P0001'; end if;
  if public.svc_actor_role_for(p_order) <> 'resident' then raise exception 'العميل صاحب الطلب بس' using errcode='P0001'; end if;
  select * into f from public.svc_order_financials where order_id = o.id order by version desc limit 1;
  if f.id is null then raise exception 'مفيش سعر متفق عليه' using errcode='P0001'; end if;
  v_expected := f.service_value - f.discount + f.travel_fee + f.materials + f.taxes + f.other_fees;
  perform public.svc_money_init(o.id);
  perform public.svc_money_transition(o.id, 'payment_pending', 'بدء دفع إلكتروني (محاكاة)', 'electronic');
  insert into public.svc_payment_transactions(order_id, provider_id, payer_id, method, channel, amount, expected_amount,
         idempotency_key, is_simulated, created_by)
  values (o.id, o.provider_id, o.resident_id, 'electronic', 'simulation', v_expected, v_expected, p_key, true, auth.uid())
  returning svc_payment_transactions.id into v_id;
  return jsonb_build_object('ok', true, 'payment_id', v_id, 'amount', v_expected, 'simulated', true);
end $f$;

-- ═══ ٣) svc_commission_objection_open ═══
create or replace function public.svc_commission_objection_open(p_commission uuid, p_reason text, p_evidence jsonb default '[]'::jsonb)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare pid uuid := public.svc_my_provider_id(); c public.svc_commissions; v_id uuid;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode='P0001'; end if;
  select * into c from public.svc_commissions where id = p_commission;
  if c.id is null or c.provider_id <> pid then raise exception 'العمولة مش موجودة' using errcode='P0001'; end if;
  insert into public.svc_commission_objections(provider_id, commission_id, order_id, reason, evidence)
  values (pid, c.id, c.order_id, p_reason, coalesce(p_evidence,'[]'::jsonb)) returning svc_commission_objections.id into v_id;
  insert into public.svc_objection_log(objection_id, actor, action, note) values (v_id, auth.uid(), 'opened', p_reason);
  return jsonb_build_object('ok', true, 'objection_id', v_id, 'note', 'الاعتراض ماوقفش التسوية. الإدارة هتراجعه.');
end $f$;

-- ═══ ٤) svc_admin_agreement_publish ═══
create or replace function public.svc_admin_agreement_publish(p_kind text, p_version text, p_body text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_id uuid;
begin
  perform public.svc_require_permission('finance.settings');
  if length(btrim(coalesce(p_body,''))) < 20 then raise exception 'نص الاتفاقية قصير' using errcode='P0001'; end if;
  update public.svc_agreement_versions set is_current = false where kind = p_kind and is_current;
  insert into public.svc_agreement_versions(kind, version, body, body_hash, is_current, published_by)
  values (p_kind, p_version, p_body, md5(p_body), true, auth.uid()) returning svc_agreement_versions.id into v_id;
  perform public.svc_audit_write('agreement_publish','agreement', v_id::text, null, jsonb_build_object('kind', p_kind, 'version', p_version), null);
  return jsonb_build_object('ok', true, 'version_id', v_id);
end $f$;

-- ═══ ٥) svc_admin_violation_open ═══
create or replace function public.svc_admin_violation_open(p_order uuid, p_provider uuid, p_kind text, p_evidence jsonb, p_source text default 'admin')
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_id uuid;
begin
  perform public.svc_require_permission('moderation.reports');
  insert into public.svc_violation_reports(order_id, subject_provider, reported_by, source, kind, evidence)
  values (p_order, p_provider, auth.uid(), coalesce(p_source,'admin'), coalesce(p_kind,'other'), coalesce(p_evidence,'[]'::jsonb))
  returning svc_violation_reports.id into v_id;
  return jsonb_build_object('ok', true, 'report_id', v_id, 'note', 'بلاغ للمراجعة البشرية. مفيش أي إجراء مالي أو إيقاف بيحصل تلقائيًا.');
end $f$;
-- ═══ الصلاحيات (زي الأصل) ═══
revoke all on function public.svc_payments_record_cash(uuid,numeric,text) from public, anon;
grant execute on function public.svc_payments_record_cash(uuid,numeric,text) to authenticated;
revoke all on function public.svc_payments_create_electronic(uuid,text) from public, anon;
grant execute on function public.svc_payments_create_electronic(uuid,text) to authenticated;
revoke all on function public.svc_commission_objection_open(uuid,text,jsonb) from public, anon;
grant execute on function public.svc_commission_objection_open(uuid,text,jsonb) to authenticated;
revoke all on function public.svc_admin_agreement_publish(text,text,text) from public, anon;
grant execute on function public.svc_admin_agreement_publish(text,text,text) to authenticated;
revoke all on function public.svc_admin_violation_open(uuid,uuid,text,jsonb,text) from public, anon;
grant execute on function public.svc_admin_violation_open(uuid,uuid,text,jsonb,text) to authenticated;


-- ═══ بلوك تحقق: بينادي الدوال الخمسة فعلًا (كله بيتراجع) ═══
do $$
declare
  admin uuid; prov uuid; prov_user uuid; res_user uuid; svc uuid; cat uuid; vil uuid; ar uuid;
  oa uuid; ob uuid; jb uuid; cm uuid; r jsonb;
begin
  begin
    select a.user_id into admin from public.svc_admins a where a.level='super' limit 1;
    select p.id, p.user_id into prov, prov_user from public.svc_providers p
     where p.verification_status='approved' and p.user_id is not null order by p.is_test desc, p.created_at limit 1;
    select p.user_id into res_user from public.svc_profiles p
     where p.user_id <> coalesce(prov_user,'00000000-0000-0000-0000-000000000000'::uuid)
       and (admin is null or p.user_id <> admin) order by p.is_test, p.created_at limit 1;
    select s.id, s.category_id into svc, cat from public.svc_services s
      join public.svc_categories c on c.id=s.category_id where s.is_active and c.status='active' order by s.name_ar limit 1;
    select v.id, v.area_id into vil, ar from public.svc_villages v
      join public.svc_areas a on a.id=v.area_id where v.is_active and a.is_open order by v.name_ar limit 1;
    if admin is null or prov is null or prov_user is null or res_user is null or svc is null or vil is null then
      raise exception 'BLOCKED — فيكستشر ناقص: admin=% provider=% provider_user=% resident=% service=% village=%',
        admin, prov, prov_user, res_user, svc, vil;
    end if;
    update public.svc_settings set payments_mode='simulation', wallet_enabled=true where id=1;

    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('FX21'||substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'اصلاح ١٢٤ أ', 'direct', 'agreed', 700, true) returning id into oa;
    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('FX22'||substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'اصلاح ١٢٤ ب', 'direct', 'provider_done', 700, true) returning id into ob;

    if oa is null or ob is null then raise exception 'فيكستشر الطلبات مافيش'; end if;
    if (select count(*) from public.svc_orders where id in (oa, ob)) <> 2 then
      raise exception 'الطلبات اللي الفحص عملها مش موجودة';
    end if;
    perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
    r := public.svc_payments_create_electronic(oa, 'fix124:e');
    if (r->>'payment_id') is null then raise exception 'create_electronic لسه فاشلة'; end if;

    perform set_config('request.jwt.claims', json_build_object('sub', prov_user::text,'role','authenticated')::text, true);
    r := public.svc_payments_record_cash(ob, 700, 'fix124:c');
    if (r->>'payment_id') is null then raise exception 'record_cash لسه فاشلة'; end if;
    if (r->>'expected_amount')::numeric <> 700 then raise exception 'المتوقع غلط (%)', r->>'expected_amount'; end if;

    insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status)
    values ('FX2J'||substr(replace(gen_random_uuid()::text,'-',''),1,8), ob, res_user, prov, svc, vil, 700, 'provider_done')
    returning id into jb;
    insert into public.svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status)
    values (jb, ob, prov, 700, 0.10, 70, 'pending') returning id into cm;
    r := public.svc_commission_objection_open(cm, 'المبلغ مش مظبوط على الشغلانة');
    if (r->>'objection_id') is null then raise exception 'objection_open لسه فاشلة'; end if;

    perform set_config('request.jwt.claims', json_build_object('sub', admin::text,'role','authenticated')::text, true);
    r := public.svc_admin_agreement_publish('provider','fix123-a','نص اتفاقية اختبار للإصلاح ١٢٣ طويل كفاية');
    if (r->>'version_id') is null then raise exception 'agreement_publish لسه فاشلة'; end if;
    r := public.svc_admin_violation_open(null, prov, 'other', '[]'::jsonb);
    if (r->>'report_id') is null then raise exception 'violation_open لسه فاشلة'; end if;

    raise notice '124: التحقق نجح — الخمس دوال بتشتغل من غير 42702.';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '124: خلص التحقق ورجّع كل بياناته.';
    else raise exception '124: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;
