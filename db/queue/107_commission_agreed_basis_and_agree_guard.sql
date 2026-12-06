-- 107_commission_agreed_basis_and_agree_guard.sql
--
-- سببه: نتايج acceptance_100_v2 + قرار محمد على العمولة (٦ ديسمبر).
--
-- ١. svc_agree — العرض لازم يكون قايم ('sent'/'countered'). العرض المسحوب كان بيتقبل
--    (acceptance_100 S14: «عرض مسحوب اتقبل! order_status=agreed»).
--    ملاحظة: svc_withdraw_quote **بتفحص الملكية فعلاً** (`العرض ده مش بتاعك`)،
--    و S10 اللي طلع FAIL كان غلط في الاختبار مش في الدالة — الاختبار كان بيسحب
--    عرض المزوّد بنفس حساب صاحبه.
--
-- ٢. العمولة: الأساس بقى **المبلغ المتفق عليه** (agreed_price) مش المبلغ المحصّل،
--    ومفيش أي سقف. البحث في كل الميجريشنات + الـbaseline مالقاش أي `least(...,50)`
--    على العمولة — كل الـ`least(50, p_limit)` اللي موجودة هي حدود صفحات.
--    السقف كان في التصميم بس، ومكانش متطبّق، فمفيش حاجة تتشال.
--    القاعدة اتحطت في دالة واحدة: `svc_commission_for(p_base)`.
--      · svc_job_settle: base = agreed_price (fallback: final ثم collected) و amt = svc_commission_for(base)
--      · svc_issue_receipt: commission_amount = svc_commission_for(agreed_price)، ومبلغ الإيصال نفسه زي ما هو
--      · svc_collection_submit: المبلغ المحصّل بيتسجل على صف التحصيل ومابيعدّلش العمولة
--
-- التوقيعات وأشكال الردود زي ما هي. مفيش معامل اتضاف لدالة موجودة.
-- أول ٣ طلبات مجانًا **مش متطبّقة** — تصميم بس، ولسه محتاجة شغلها لوحدها.

begin;

-- ═══ حرس ═══
do $$
declare a text;
begin
  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_agree' and p.pronargs = 3;
  if a is null then raise exception '107: svc_agree مش موجودة'; end if;
  if a not like '%مش متاح للقبول%' and a not like '%العرض مش تابع للطلب%' then
    raise exception '107: نسخة svc_agree الحية مختلفة عن المتوقع — التنفيذ متوقف';
  end if;

  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_job_settle' and p.pronargs = 1;
  if a is null then raise exception '107: svc_job_settle مش موجودة'; end if;
  if a not like '%svc_commission_for%' and a not like '%collected_amount, j.final_price, j.agreed_price%' then
    raise exception '107: نسخة svc_job_settle الحية مختلفة عن المتوقع — التنفيذ متوقف';
  end if;

  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_issue_receipt' and p.pronargs = 1;
  if a is null then raise exception '107: svc_issue_receipt مش موجودة'; end if;
  if a not like '%svc_commission_for%' and a not like '%round(amt * rate, 2)%' then
    raise exception '107: نسخة svc_issue_receipt الحية مختلفة عن المتوقع — التنفيذ متوقف';
  end if;

  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_collection_submit' and p.pronargs = 7;
  if a is null then raise exception '107: svc_collection_submit مش موجودة'; end if;
  if a not like '%svc_commission_adjust%' and a not like '%المبلغ المحصّل بيتسجل على التحصيل%' then
    raise exception '107: نسخة svc_collection_submit الحية مختلفة عن المتوقع — التنفيذ متوقف';
  end if;
end $$;

-- ═══ القاعدة في مكان واحد: عمولة = النسبة × المبلغ، من غير أي سقف ═══
create or replace function public.svc_commission_for(p_base numeric)
returns numeric
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
  select round(greatest(coalesce(p_base, 0), 0) * public.svc_commission_rate(), 2);
$function$;

comment on function public.svc_commission_for(numeric) is
  'عمولة المنصة = svc_commission_rate() × المبلغ المتفق عليه. مفيش حد أقصى (قرار محمد 6 ديسمبر 2026).';

CREATE OR REPLACE FUNCTION public.svc_agree(p_order uuid, p_quote uuid, p_price numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; q public.svc_quotes;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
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

CREATE OR REPLACE FUNCTION public.svc_job_settle(p_job uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs; base numeric; rate numeric; amt numeric;
begin
  select * into j from svc_jobs where id = p_job;
  if j.id is null then return null; end if;
  -- 107: العمولة على المبلغ المتفق عليه في التطبيق، مش على المحصّل (قرار محمد ٦ ديسمبر).
  -- agreed_price عمود default 0، فـnullif عشان الشغلانات القديمة تاخد fallback صح.
  base := coalesce(nullif(j.agreed_price, 0), j.final_price, j.collected_amount, 0);
  rate := svc_commission_rate();
  amt := public.svc_commission_for(base);
  insert into svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status, due_at)
  values (j.id, j.order_id, j.provider_id, base, rate, amt, 'pending', now() + interval '14 days')
  on conflict (job_id) do update set base_amount = excluded.base_amount, rate = excluded.rate, amount = excluded.amount
    where svc_commissions.status = 'pending' and svc_commissions.amount <> excluded.amount;
  insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
  values ('job_value', j.id, j.order_id, j.provider_id, j.resident_id, base, 'in', 'direct', 'job:' || j.id || ':value', auth.uid())
  on conflict (idempotency_key) do nothing;
  insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
  values ('commission', j.id, j.order_id, j.provider_id, j.provider_id, amt, 'out', 'accrual', 'job:' || j.id || ':commission', auth.uid())
  on conflict (idempotency_key) do nothing;
  return (select id from svc_commissions where job_id = j.id);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_issue_receipt(p_order uuid)
 RETURNS svc_receipts
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; r public.svc_receipts; rate numeric; amt numeric; base numeric; jid uuid; meth text;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.status <> 'completed' then raise exception 'الإيصال بيتصدر بعد إتمام الطلب' using errcode = 'P0001'; end if;
  select * into r from public.svc_receipts where order_id = o.id;
  if r.id is not null then return r; end if;
  select id into jid from public.svc_jobs where order_id = o.id;
  amt := coalesce(o.collected_amount, o.final_price, o.agreed_price, 0);   -- مبلغ الإيصال = اللي اتحصّل
  meth := public.svc_collection_method_ok(coalesce(o.collection_method, 'cash'));
  rate := public.svc_commission_rate();
  -- 107: عمولة الإيصال على المبلغ المتفق عليه، زي سجل العمولة بالظبط.
  base := coalesce(nullif(o.agreed_price, 0), o.final_price, o.collected_amount, 0);
  insert into public.svc_receipts(receipt_no, order_id, job_id, resident_id, provider_id, amount,
         commission_rate, commission_amount, payment_method, note, is_test)
  values (public.svc_receipt_no(), o.id, jid, o.resident_id, o.provider_id, amt, rate,
          public.svc_commission_for(base),
          meth, 'المبلغ المحصّل المؤكد — العمولة على المبلغ المتفق عليه', o.is_test)
  returning * into r;
  return r;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_collection_submit(p_job uuid, p_amount numeric, p_method text, p_reference text DEFAULT NULL::text, p_proof_path text DEFAULT NULL::text, p_note text DEFAULT NULL::text, p_collected_amount numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs; cid uuid; cidc uuid; adj jsonb; amt numeric;
begin
  select * into j from svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة' using errcode = 'P0001'; end if;
  if not svc_is_admin() then
    if svc_my_provider_id() is distinct from j.provider_id then raise exception 'المزوّد بس اللي يسجل التحصيل' using errcode = 'P0001'; end if;
  end if;
  if public.svc_dispute_open_for(j.id, j.order_id) then
    raise exception 'فيه نزاع مفتوح على الشغلانة — التحصيل موقوف لحد قرار الإدارة' using errcode = 'P0001';
  end if;
  if j.status <> 'completed' then raise exception 'التحصيل بيتسجل بعد إتمام الشغلانة' using errcode = 'P0001'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'المبلغ لازم يكون أكبر من صفر' using errcode = 'P0001'; end if;
  if p_method not in ('cash','instapay','vodafone_cash','bank_transfer','wallet','other') then raise exception 'طريقة دفع غير معروفة' using errcode = 'P0001'; end if;
  if p_proof_path is null or p_proof_path = '' then raise exception 'إثبات التحصيل مطلوب (صورة أو ملف)' using errcode = 'P0001'; end if;
  select id into cidc from svc_commissions where job_id = j.id;
  if p_collected_amount is not null then
    if p_collected_amount <= 0 then raise exception 'المبلغ المحصل لازم يكون أكبر من صفر' using errcode = 'P0001'; end if;
    if cidc is null then raise exception 'مفيش عمولة مسجلة على الشغلانة دي' using errcode = 'P0001'; end if;
    -- 107: المبلغ المحصّل بيتسجل على التحصيل، ومابيغيّرش العمولة (العمولة على المتفق عليه).
    amt := (select amount from public.svc_commissions where id = cidc);
  else
    amt := p_amount;
  end if;
  insert into svc_collections(job_id, order_id, provider_id, commission_id, amount, method, reference, proof_path,
      proof_note, submitted_by, is_test, collected_amount)
  values (j.id, j.order_id, j.provider_id, cidc, amt, p_method, p_reference, p_proof_path, p_note, auth.uid(), j.is_test, p_collected_amount)
  returning id into cid;
  perform svc_notify(j.resident_id, 'finance', 'تم تسجيل تحصيل', 'المزوّد سجل تحصيل عمولة ' || amt || ' جنيه في انتظار مراجعة الإدارة.', j.order_id);
  return jsonb_build_object('ok', true, 'collection_id', cid, 'status', 'pending', 'amount', amt, 'collected_amount', p_collected_amount);
end $function$;


-- ═══ بلوك تحقق: بيرجّع كل بياناته (savepoint + استثناء متعمد) ═══
do $$
declare
  u  uuid := '11111111-1111-1111-1111-111111111101';
  sid uuid; vid uuid; p1 uuid; u1 uuid; p2 uuid; u2 uuid;
  minamt numeric; rate numeric; price numeric;
  o jsonb; oid uuid; q jsonb; qa uuid; r jsonb;
  err text; jid uuid; st text; amt numeric; base numeric; n int;
begin
  begin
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
     order by p.is_test, p.created_at limit 1;
    select p.id, p.user_id into p2, u2 from public.svc_providers p
     where p.verification_status = 'approved' and p.user_id is not null and p.id <> p1
     order by p.is_test, p.created_at limit 1;
    if sid is null or vid is null or p1 is null then
      raise notice '107: التحقق متخطّى — ناقص خدمة/قرية مفتوحة/مزوّد';
      raise exception using errcode = 'P0001', message = '__OK__';
    end if;
    if rate <> 0.10 then
      raise exception 'التحقق فشل: النسبة % مش 0.10 — راجع svc_commission_rate()', rate;
    end if;

    -- ١. قاعدة العمولة في مكان واحد، من غير سقف
    if public.svc_commission_for(1000) <> 100 then raise exception 'التحقق فشل: 1000 → % مش 100', public.svc_commission_for(1000); end if;
    if public.svc_commission_for(400)  <> 40  then raise exception 'التحقق فشل: 400 → % مش 40', public.svc_commission_for(400); end if;
    if public.svc_commission_for(10)   <> 1   then raise exception 'التحقق فشل: 10 → % مش 1', public.svc_commission_for(10); end if;
    if public.svc_commission_for(0)    <> 0   then raise exception 'التحقق فشل: 0 → % مش 0', public.svc_commission_for(0); end if;
    if public.svc_commission_for(155.5) <> 15.55 then raise exception 'التحقق فشل: 155.5 → %', public.svc_commission_for(155.5); end if;
    if public.svc_commission_for(5000) <> 500 then raise exception 'التحقق فشل: 5000 → % (فيه سقف؟)', public.svc_commission_for(5000); end if;

    -- ٢. شغلانة بمبلغ متفق عليه 1000 → عمولة 100
    price := 1000;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 107: عمولة 1000', vid, null, null, null, null, array[p1]);
    oid := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid, price, 'عرض 107');
    qa := (q->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);
    select id into jid from public.svc_jobs where order_id = oid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    perform public.svc_job_set_status(jid, 'in_progress');
    perform public.svc_job_set_status(jid, 'provider_done');
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_confirm_completion(oid);
    select amount, base_amount into amt, base from public.svc_commissions where job_id = jid;
    if amt <> 100 or base <> 1000 then
      raise exception 'التحقق فشل: عمولة الشغلانة % على أساس % (المتوقع 100 على 1000)', amt, base;
    end if;

    -- ٣. تغيير المبلغ المحصّل مابيغيّرش العمولة
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_collection_submit(p_job => jid, p_amount => 100, p_method => 'cash',
             p_proof_path => 'proof/107.jpg', p_collected_amount => 400);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err <> 'NO_ERROR' then
      raise exception 'التحقق فشل: تسجيل التحصيل رفض — %', err;
    end if;
    select amount, base_amount into amt, base from public.svc_commissions where job_id = jid;
    select count(*) into n from public.svc_commission_adjustments a
      where a.commission_id = (select id from public.svc_commissions where job_id = jid);
    if amt <> 100 or base <> 1000 or n <> 0 then
      raise exception 'التحقق فشل: المحصّل عدّل العمولة — amount=% base=% adjustments=%', amt, base, n;
    end if;
    if (select collected_amount from public.svc_collections where job_id = jid order by submitted_at desc limit 1) <> 400 then
      raise exception 'التحقق فشل: المبلغ المحصّل ماتسجلش على صف التحصيل';
    end if;

    -- ٤. العرض المسحوب مايتقبلش
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 107: عرض مسحوب', vid, null, null, null, null, array[p1]);
    oid := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid, minamt + 100, 'عرض هيتسحب');
    qa := (q->>'id')::uuid;
    begin
      r := public.svc_withdraw_quote(qa);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err <> 'NO_ERROR' then raise exception 'التحقق فشل: السحب الشرعي رفض — %', err; end if;
    if (select status from public.svc_quotes where id = qa) <> 'withdrawn' then
      raise exception 'التحقق فشل: العرض مابقاش withdrawn';
    end if;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_accept_quote(qa);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'التحقق فشل: عرض مسحوب اتقبل!'; end if;
    if err not like '%مش متاح للقبول%' then raise exception 'التحقق فشل: رسالة الرفض مختلفة: %', err; end if;

    -- ٥. مزوّد مايسحبش عرض غيره
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 107: ملكية السحب', vid, null, null, null, null, array[p1]);
    oid := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid, minamt + 60, 'عرض ملكية');
    qa := (q->>'id')::uuid;
    if p2 is not null then
      perform set_config('request.jwt.claims', json_build_object('sub', u2::text, 'role','authenticated')::text, true);
      begin
        r := public.svc_withdraw_quote(qa);
        err := 'NO_ERROR';
      exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'التحقق فشل: مزوّد سحب عرض مزوّد تاني!'; end if;
      if err not like '%مش بتاعك%' then raise exception 'التحقق فشل: رسالة الملكية مختلفة: %', err; end if;
    else
      raise notice '107: فحص ملكية السحب متخطّى — مفيش مزوّد تاني';
    end if;

    -- ٦. القبول الشرعي لسه شغال
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_accept_quote(qa);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err <> 'NO_ERROR' or (r->>'ok') is distinct from 'true' then
      raise exception 'التحقق فشل: القبول الشرعي اترفض — %', err;
    end if;
    if (select status from public.svc_orders where id = oid) <> 'agreed' then
      raise exception 'التحقق فشل: الطلب مابقاش agreed بعد القبول';
    end if;

    raise notice '107: التحقق نجح — العمولة على المتفق عليه من غير سقف، المحصّل مابيأثرش، المسحوب مايتقبلش.';
    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm = '__OK__' then
      raise notice '107: خلص التحقق ورجّع كل بياناته (مفيش أي صف اتسجل).';
    else
      raise exception '107: التحقق فشل — %', sqlerrm;
    end if;
  end;
end $$;

commit;
