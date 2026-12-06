-- 108_requote_and_first_three_free.sql
--
-- ١. إعادة تقديم عرض بعد السحب/الرفض:
--    svc_quotes_order_provider_uq بيمنع أكتر من صف لنفس (الطلب، المزوّد)،
--    فالمزوّد اللي سحب عرضه كان بيتصادم بـ23505 لو حاول يعرض تاني.
--    دلوقتي: لو فيه عرض قديم حالته 'withdrawn' أو 'rejected' بيتحدّث بنفس الصف
--    (السعر/الوصف/المهلة) ويرجع 'sent'. العرض القايم ('sent'/'countered') لسه بيترفض
--    بـ«عندك عرض قايم بالفعل».
--    **ملاحظة:** ضفت 'rejected' كمان لأن نفس التصادم بيحصل معاه (مزوّد رفض عرض
--    مقابل من العميل وبعدها عايز يعرض تاني). لو عايز السحب بس، قوللي وأشيلها.
--
-- ٢. أول ٣ شغلانات مسوّاة لكل مزوّد عمولتها صفر (قرار محمد):
--    · العدّاد على صفوف svc_commissions بتاعته — الصف بيتكتب وقت التسوية بس،
--      والشغلانة الملغية مالهاش صف، فمابتتحسبش.
--    · القاعدة في مكان واحد: svc_commission_rate_for + svc_commission_for_provider.
--      svc_commission_for القديمة زي ما هي (القاعدة الخام: النسبة × المبلغ، بلا سقف).
--    · svc_job_settle و svc_issue_receipt بيستخدموا الجديدة، والإيصال بياخد النسبة
--      والمبلغ من سجل العمولة نفسه عشان يفضلوا متطابقين.
--    · عمولة صفر مالهاش حركة في svc_transactions (الدفتر بيسجل فلوس اتحركت بس)،
--      لكن ليها صف في svc_commissions بـrate=0 وamount=0 عشان تتحسب في العدّاد.
--
-- التوقيعات وأشكال الردود زي ما هي. الدوال الجديدة جديدة بالكامل.

begin;

-- ═══ حرس ═══
do $$
declare a text;
begin
  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_submit_quote' and p.pronargs = 4;
  if a is null then raise exception '108: svc_submit_quote مش موجودة'; end if;
  if a not like '%عندك عرض قايم بالفعل%' then
    raise exception '108: نسخة svc_submit_quote الحية مختلفة عن المتوقع — التنفيذ متوقف';
  end if;

  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_job_settle' and p.pronargs = 1;
  if a is null then raise exception '108: svc_job_settle مش موجودة'; end if;
  if a not like '%svc_commission_for%' and a not like '%collected_amount, j.final_price, j.agreed_price%' then
    raise exception '108: شغّل 107 الأول (svc_job_settle مش النسخة المتوقعة)';
  end if;

  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_issue_receipt' and p.pronargs = 1;
  if a is null then raise exception '108: svc_issue_receipt مش موجودة'; end if;
end $$;

-- ═══ القاعدة: أول ٣ شغلانات مسوّاة لكل مزوّد عمولتها صفر ═══
-- العدّ على صفوف svc_commissions بتاعته: الصف بيتكتب وقت التسوية بس،
-- والشغلانة الملغية مالهاش صف، فمابتتحسبش.
create or replace function public.svc_commission_rate_for(p_provider uuid, p_exclude_job uuid default null)
returns numeric
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
  select case
    when coalesce((
      select count(*) from public.svc_commissions c
       where c.provider_id = p_provider
         and (p_exclude_job is null or c.job_id is distinct from p_exclude_job)
    ), 0) < 3 then 0::numeric
    else public.svc_commission_rate()
  end;
$function$;

comment on function public.svc_commission_rate_for(uuid, uuid) is
  'نسبة العمولة لمزوّد: صفر لأول 3 شغلانات مسوّاة، وبعدها svc_commission_rate(). p_exclude_job بتستثني شغلانة من العدّ.';

create or replace function public.svc_commission_for_provider(p_provider uuid, p_base numeric, p_exclude_job uuid default null)
returns numeric
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
  select round(greatest(coalesce(p_base, 0), 0) * public.svc_commission_rate_for(p_provider, p_exclude_job), 2);
$function$;

comment on function public.svc_commission_for_provider(uuid, numeric, uuid) is
  'مبلغ العمولة لمزوّد على مبلغ أساس: صفر لأول 3 شغلانات مسوّاة، وبعدها 10% من المبلغ.';

CREATE OR REPLACE FUNCTION public.svc_submit_quote(p_order uuid, p_price numeric, p_note text DEFAULT NULL::text, p_eta integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); o public.svc_orders; q public.svc_quotes;
begin
  if p_price < (select min_order_amount from public.svc_settings where id = 1) then
    raise exception 'أقل مبلغ للطلب % ج.', (select min_order_amount from public.svc_settings where id = 1) using errcode = 'P0001';
  end if;
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  if p_price is null or p_price <= 0 then raise exception 'اكتب سعر صحيح' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.status not in ('sent','quoted') then raise exception 'الطلب مابقاش بياخد عروض' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.svc_order_targets t where t.order_id = o.id and t.provider_id = pid) then
    raise exception 'الطلب ده مش موجه لك' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.svc_quotes q2 where q2.order_id = o.id and q2.provider_id = pid
              and q2.status in ('sent','countered')) then
    raise exception 'عندك عرض قايم بالفعل. عدّله أو استنى.' using errcode = 'P0001';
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
      raise exception 'عرضك على الطلب ده حالته «%» — مش ممكن تقدّم عرض جديد', q.status using errcode = 'P0001';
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
  -- 108: أول ٣ شغلانات مسوّاة لكل مزوّد عمولتها صفر (الملغية مالهاش صف عمولة أصلاً،
  -- فمابتتحسبش). بنستثني الشغلانة الحالية من العدّ عشان التسوية تتكرر بنفس النتيجة.
  rate := public.svc_commission_rate_for(j.provider_id, j.id);
  amt := public.svc_commission_for_provider(j.provider_id, base, j.id);
  insert into svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status, due_at)
  values (j.id, j.order_id, j.provider_id, base, rate, amt, 'pending', now() + interval '14 days')
  on conflict (job_id) do update set base_amount = excluded.base_amount, rate = excluded.rate, amount = excluded.amount
    where svc_commissions.status = 'pending' and svc_commissions.amount <> excluded.amount;
  insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
  values ('job_value', j.id, j.order_id, j.provider_id, j.resident_id, base, 'in', 'direct', 'job:' || j.id || ':value', auth.uid())
  on conflict (idempotency_key) do nothing;
  -- 108: عمولة صفر (أول ٣ شغلانات) مالهاش حركة في الدفتر — السجل بيسجل فلوس اتحركت بس.
  if amt > 0 then
    insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
    values ('commission', j.id, j.order_id, j.provider_id, j.provider_id, amt, 'out', 'accrual', 'job:' || j.id || ':commission', auth.uid())
    on conflict (idempotency_key) do nothing;
  end if;
  return (select id from svc_commissions where job_id = j.id);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_issue_receipt(p_order uuid)
 RETURNS svc_receipts
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; r public.svc_receipts; rate numeric; amt numeric; base numeric; v_comm numeric; jid uuid; meth text;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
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


-- ═══ بلوك تحقق: بيرجّع كل بياناته (savepoint + استثناء متعمد) ═══
do $$
declare
  u  uuid := '11111111-1111-1111-1111-111111111101';
  sid uuid; vid uuid; p1 uuid; u1 uuid;
  minamt numeric; price numeric; prior int; need int; i int;
  o jsonb; oid uuid; q jsonb; qa uuid; qa2 uuid; r jsonb;
  err text; jid uuid; jstatus text; amt numeric; base numeric; rt numeric;
  rcpt public.svc_receipts;
begin
  begin
    select coalesce(min_order_amount,150) into minamt from public.svc_settings where id = 1;
    select sv.id into sid from public.svc_services sv
      join public.svc_categories c on c.id = sv.category_id
     where sv.is_active and c.status = 'active' order by sv.name_ar limit 1;
    select v.id into vid from public.svc_villages v
      join public.svc_areas a on a.id = v.area_id
     where v.is_active and a.is_open order by v.name_ar limit 1;
    select p.id, p.user_id into p1, u1 from public.svc_providers p
     where p.verification_status = 'approved' and p.user_id is not null
     order by p.is_test, p.created_at limit 1;
    if sid is null or vid is null or p1 is null then
      raise notice '108: التحقق متخطّى — ناقص خدمة/قرية مفتوحة/مزوّد';
      raise exception using errcode = 'P0001', message = '__OK__';
    end if;
    select count(*) into prior from public.svc_commissions where provider_id = p1;
    price := minamt + 850;   -- 1000 لو الحد الأدنى 150

    -- ١. عرض → سحب → عرض تاني بنفس الصف
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 108: إعادة عرض', vid, null, null, null, null, array[p1]);
    oid := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid, minamt + 100, 'أول عرض');
    qa := (q->>'id')::uuid;
    perform public.svc_withdraw_quote(qa);
    begin
      q := public.svc_submit_quote(oid, minamt + 200, 'عرض تاني بعد السحب');
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err <> 'NO_ERROR' then
      raise exception 'التحقق فشل: إعادة العرض بعد السحب رفضت — %', err;
    end if;
    qa2 := (q->>'id')::uuid;
    if qa2 is distinct from qa then
      raise exception 'التحقق فشل: اتكتب صف عرض جديد بدل تحديث القديم (old=% new=%)', qa, qa2;
    end if;
    if (q->>'status') <> 'sent' or (q->>'price')::numeric <> minamt + 200 then
      raise exception 'التحقق فشل: العرض مارجعش sent بالسعر الجديد (status=% price=%)', q->>'status', q->>'price';
    end if;

    -- ٢. العرض القايم لسه بيترفض
    begin
      q := public.svc_submit_quote(oid, minamt + 300);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%عندك عرض قايم بالفعل%' then
      raise exception 'التحقق فشل: عرض تاني فوق عرض قايم رد بـ: %', err;
    end if;

    -- ٣. شغلانة كاملة: العمولة حسب عدّاد المزوّد
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);
    select id into jid from public.svc_jobs where order_id = oid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    perform public.svc_job_set_status(jid, 'in_progress');
    perform public.svc_job_set_status(jid, 'provider_done');
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_confirm_completion(oid);
    select amount, base_amount, rate into amt, base, rt from public.svc_commissions where job_id = jid;
    if prior < 3 then
      if rt <> 0 or amt <> 0 then
        raise exception 'التحقق فشل: أول ٣ شغلانات المفروض مجانية — rate=% amount=%', rt, amt;
      end if;
      if base <> minamt + 200 then
        raise exception 'التحقق فشل: الأساس المسجل % مش المبلغ المتفق عليه', base;
      end if;
      if exists (select 1 from public.svc_transactions where idempotency_key = 'job:' || jid::text || ':commission') then
        raise exception 'التحقق فشل: عمولة صفر عملت حركة في الدفتر';
      end if;
    else
      if rt <> 0.10 or amt <> round((minamt + 200) * 0.10, 2) then
        raise exception 'التحقق فشل: المزوّد عدّى ٣ شغلانات والمفروض يدفع — rate=% amount=%', rt, amt;
      end if;
    end if;

    -- ٤. الإيصال متطابق مع سجل العمولة
    select * into rcpt from public.svc_receipts where order_id = oid;
    if rcpt.id is null then raise exception 'التحقق فشل: مفيش إيصال'; end if;
    if rcpt.commission_amount <> amt or rcpt.commission_rate <> rt then
      raise exception 'التحقق فشل: الإيصال (%) مش مطابق للعمولة (%)', rcpt.commission_amount, amt;
    end if;

    -- ٥. الحد: نكمّل لحد ٣ شغلانات مسوّاة (دورات حقيقية)، وبعدها النسبة 0.10
    --    متخطّى لو حد ضيّق الحد اليومي للطلبات وقربنا نلمسه.
    if coalesce((select max_orders_per_day from public.svc_settings where id = 1), 10) >= 8 then
      need := greatest(0, 3 - (select count(*) from public.svc_commissions where provider_id = p1));
      for i in 1..need loop
        perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
        o := public.svc_create_order(sid, 'تحقق 108: دورة ' || i, vid, null, null, null, null, array[p1]);
        oid := (o->>'id')::uuid;
        perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
        q := public.svc_submit_quote(oid, minamt + 100);
        qa := (q->>'id')::uuid;
        perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
        r := public.svc_accept_quote(qa);
        select id into jid from public.svc_jobs where order_id = oid;
        perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
        perform public.svc_job_set_status(jid, 'in_progress');
        perform public.svc_job_set_status(jid, 'provider_done');
        perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
        r := public.svc_confirm_completion(oid);
        if (select rate from public.svc_commissions where job_id = jid) <> 0 then
          raise exception 'التحقق فشل: الشغلانة المجانية رقم % طلعت بنسبة % مش صفر', i,
            (select rate from public.svc_commissions where job_id = jid);
        end if;
      end loop;

      -- دورة زيادة: بعد ٣ شغلانات لازم تبقى مدفوعة 10%
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      o := public.svc_create_order(sid, 'تحقق 108: دورة مدفوعة', vid, null, null, null, null, array[p1]);
      oid := (o->>'id')::uuid;
      perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
      q := public.svc_submit_quote(oid, minamt + 100);
      qa := (q->>'id')::uuid;
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      r := public.svc_accept_quote(qa);
      select id into jid from public.svc_jobs where order_id = oid;
      perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
      perform public.svc_job_set_status(jid, 'in_progress');
      perform public.svc_job_set_status(jid, 'provider_done');
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      r := public.svc_confirm_completion(oid);
      select rate, amount into rt, amt from public.svc_commissions where job_id = jid;
      if rt <> 0.10 or amt <> round((minamt + 100) * 0.10, 2) then
        raise exception 'التحقق فشل: الشغلانة الرابعة المفروض مدفوعة — rate=% amount=%', rt, amt;
      end if;

      if public.svc_commission_rate_for(p1) <> 0.10 then
        raise exception 'التحقق فشل: بعد ٣ شغلانات النسبة % مش 0.10', public.svc_commission_rate_for(p1);
      end if;
      if public.svc_commission_for_provider(p1, 1000) <> 100 then
        raise exception 'التحقق فشل: بعد ٣ شغلانات عمولة 1000 = % مش 100', public.svc_commission_for_provider(p1, 1000);
      end if;

    else
      raise notice '108: فحص الحد متخطّى — max_orders_per_day أقل من 8';
    end if;

    raise notice '108: التحقق نجح — إعادة العرض بنفس الصف، وأول ٣ شغلانات مجانية، والإيصال مطابق للدفتر.';
    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm = '__OK__' then
      raise notice '108: خلص التحقق ورجّع كل بياناته (مفيش أي صف اتسجل).';
    else
      raise exception '108: التحقق فشل — %', sqlerrm;
    end if;
  end;
end $$;

commit;
