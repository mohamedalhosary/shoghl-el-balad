-- 106_quote_withdraw_and_rating_guard.sql
--
-- سببه: نتايج acceptance_100→104 على القاعدة الحية.
--
-- ١. P0 — المزوّد ماكانش يقدر يسحب عرضه:
--    svc_withdraw_quote بتكتب رسالة نظام فيها السعر، وتريجر 087 (فاحص السعر)
--    كان بيرفضها: «الأسعار بتتبعت في عرض سعر رسمي، مش في المحادثة».
--    الحل: الفاحص بيتخطى kind='system'. رسالة النظام مش عرض سعر، وبيتكتب من
--    الباك اند نفسه في سحب العرض والاتفاق والتحصيل وتأكيد الإتمام.
--    نص الرسالة زي ما هو — مفيش إخفاء لسعر.
--    فحص المزوّد النصي لسه شغال زي ما هو (رسالة فيها سعر من مزوّد بترفض).
--
-- ٢. svc_submit_review — نطاق النجوم بيتفحص الأول قبل أي شرط تاني،
--    برسالة «التقييم من ١ لـ٥ نجوم». قبل كده كان بيطلع «التقييم بعد إتمام الطلب»
--    وده مضلّل (acceptance_104 بند S3).
--
-- التوقيعات وأشكال الردود زي ما هي. مفيش معامل اتضاف ومفيش مفتاح اتغيّر.
-- مفيش أي تغيير في أساس حساب العمولة.

begin;

-- ═══ حرس: النسخ الحية لازم تكون النسخ المعروفة ═══
do $$
declare a text;
begin
  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_messages_price_guard_trg' and p.pronargs = 0;
  if a is null then
    raise exception '106: svc_messages_price_guard_trg مش موجودة — شغّل 087 الأول';
  end if;
  if a not like '%رسالة عرض السعر لازم تكون مربوطة بعرض سعر%' then
    raise exception '106: نسخة فاحص السعر الحية مختلفة عن المتوقع — التنفيذ متوقف، بلّغ قبل أي تغيير';
  end if;

  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_submit_review' and p.pronargs = 4;
  if a is null then
    raise exception '106: svc_submit_review مش موجودة على القاعدة';
  end if;
  if a not like '%التقييم بعد إتمام الطلب بس%' then
    raise exception '106: نسخة svc_submit_review الحية مختلفة عن المتوقع — التنفيذ متوقف، بلّغ قبل أي تغيير';
  end if;
end $$;

-- 106: تريجر فاحص السعر — نفس النسخة القديمة + تخطي رسائل النظام
create or replace function public.svc_messages_price_guard_trg()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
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
      raise exception 'رسالة عرض السعر لازم تكون مربوطة بعرض سعر' using errcode = 'P0001';
    end if;
    select exists (
      select 1 from public.svc_quotes q
        join public.svc_providers p on p.id = q.provider_id
       where q.id = new.quote_id and q.order_id = new.order_id and p.user_id = new.sender_id)
      into v_ok;
    if not v_ok then
      raise exception 'عرض السعر ده مش تابع للطلب أو مش بتاعك' using errcode = 'P0001';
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
end $function$;

drop trigger if exists svc_messages_price_guard on public.svc_messages;
create trigger svc_messages_price_guard before insert on public.svc_messages
  for each row execute function public.svc_messages_price_guard_trg();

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
    raise exception 'التقييم من ١ لـ٥ نجوم' using errcode = 'P0001';
  end if;
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status <> 'completed' then raise exception 'التقييم بعد إتمام الطلب بس' using errcode = 'P0001'; end if;
  if exists (select 1 from public.svc_reviews where order_id = o.id) then
    raise exception 'قيّمت الطلب ده قبل كده' using errcode = 'P0001';
  end if;
  select id into jid from public.svc_jobs where order_id = o.id;
  insert into public.svc_reviews(order_id, job_id, resident_id, provider_id, stars, tags, comment, is_test)
  values (o.id, jid, uid, o.provider_id, p_stars, coalesce(p_tags,'{}'), p_comment, o.is_test) returning * into r;
  if p_stars = 5 then perform public.svc_discipline(o.provider_id, 'five_star', 1, o.id, 'تقييم 5 نجوم'); end if;
  return to_jsonb(r);
end $function$;


-- ═══ بلوك تحقق: بيثبت الإصلاحين وبيرجّع كل بياناته ═══
do $$
declare
  u  uuid := '11111111-1111-1111-1111-111111111101';
  sid uuid; vid uuid; p1 uuid; u1 uuid;
  minamt numeric; price numeric;
  o jsonb; oid uuid; oid2 uuid; q jsonb; qa uuid; r jsonb;
  err text; jid uuid; st text;
begin
  begin   -- savepoint: أي حاجة هنا بترجع في الآخر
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
      raise notice '106: التحقق متخطّى — ناقص خدمة نشطة أو قرية في منطقة مفتوحة أو مزوّد معتمد';
      raise exception using errcode = 'P0001', message = '__OK__';
    end if;
    price := minamt + 100;

    -- ١. سحب العرض (P0)
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 106: سحب عرض', vid, null, null, null, null, array[p1]);
    oid := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid, price, 'عرض للتحقق 106');
    qa := (q->>'id')::uuid;
    begin
      r := public.svc_withdraw_quote(qa);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err <> 'NO_ERROR' then
      raise exception 'التحقق فشل: سحب العرض لسه بيرفض — %', err;
    end if;
    if (select status from public.svc_quotes where id = qa) <> 'withdrawn' then
      raise exception 'التحقق فشل: العرض مابقاش withdrawn';
    end if;
    select status into st from public.svc_orders where id = oid;
    if st not in ('sent','quoted') then
      raise exception 'التحقق فشل: الطلب حالته % بعد السحب', st;
    end if;
    if not exists (select 1 from public.svc_messages m
                    where m.order_id = oid and m.kind = 'system' and m.body like '%' || price::text || '%') then
      raise exception 'التحقق فشل: رسالة نظام السحب مش موجودة أو مافهاش السعر';
    end if;

    -- ٢. الفاحص لسه بيمنع سعر من مزوّد في رسالة نصية
    begin
      insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
      values (oid, u1, 'provider', 'السعر النهائي 500 جنيه', 'text');
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then
      raise exception 'التحقق فشل: رسالة مزوّد فيها سعر عدّت!';
    end if;
    if err not like '%عرض سعر رسمي%' then
      raise exception 'التحقق فشل: رسالة منع السعر مختلفة: %', err;
    end if;

    -- ٣. تجهيز طلب مكتمل للتقييم
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 106: تقييم', vid, null, null, null, null, array[p1]);
    oid2 := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid2, price, 'عرض للتحقق 106 ب');
    qa := (q->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);
    select id into jid from public.svc_jobs where order_id = oid2;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    perform public.svc_job_set_status(jid, 'in_progress');
    perform public.svc_job_set_status(jid, 'provider_done');
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_confirm_completion(oid2);
    if not exists (select 1 from public.svc_messages m
                    where m.order_id = oid2 and m.kind = 'system' and m.body like '%محصّل%') then
      raise exception 'التحقق فشل: رسالة نظام تأكيد الإتمام مامرّتش';
    end if;

    -- ٤. نطاق النجوم: ٠ و٦
    begin
      r := public.svc_submit_review(oid2, 0);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%التقييم من ١ لـ٥%' then
      raise exception 'التحقق فشل: تقييم بـ٠ نجوم رد بـ: %', err;
    end if;

    begin
      r := public.svc_submit_review(oid, 6);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%التقييم من ١ لـ٥%' then
      raise exception 'التحقق فشل: تقييم بـ٦ نجوم على طلب مفتوح رد بـ: %', err;
    end if;

    -- ٥. التقييم الطبيعي لسه شغال
    begin
      r := public.svc_submit_review(oid2, 5, array['سريع'], 'شغل نضيف');
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err <> 'NO_ERROR' or (r->>'stars')::int <> 5 then
      raise exception 'التحقق فشل: التقييم الطبيعي اترفض — %', err;
    end if;

    -- ٦. التقييم مرتين لسه مرفوض
    begin
      r := public.svc_submit_review(oid2, 4);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err not like '%قيّمت الطلب ده قبل كده%' then
      raise exception 'التحقق فشل: تقييم مكرر رد بـ: %', err;
    end if;

    raise notice '106: التحقق نجح — السحب شغال، فاحص السعر لسه بيمنع المزوّد، نطاق النجوم صح.';
    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm = '__OK__' then
      raise notice '106: خلص التحقق ورجّع كل بياناته (مفيش أي صف اتسجل).';
    else
      raise exception '106: التحقق فشل — %', sqlerrm;
    end if;
  end;
end $$;

commit;
