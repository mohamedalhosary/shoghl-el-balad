-- 105_agree_state_guard.sql — باتش مقترح، **مش للتنفيذ** لحد ما نتيجة acceptance_100 (S14) و acceptance_102 (S9) ترجع.
--
-- المشكلة اللي بيعالجها (من قراءة الكود، مش من نتيجة اختبار):
--   ١. svc_agree مابيفحصش حالة العرض. الشرط الوحيد إن العرض تابع للطلب،
--      فممكن عرض «مسحوب» أو «مرفوض» يتقبل، والعميل يلزم مزوّد سحب عرضه.
--   ٢. svc_confirm_completion مابيفحصش حالة الشغلانة، بيفحص حالة الطلب بس.
--      لو الشغلانة اتلغت والطلب فضل «agreed»، ممكن يتأكد إتمام شغلانة ملغية.
--
-- اللي بيتغيّر:
--   • svc_agree: العرض لازم يكون status in ('sent','countered') وإلا رسالة عربية واضحة.
--     التوقيع زي ما هو، وشكل الرد زي ما هو، ومفيش أي مفتاح اتغيّر.
--     (svc_respond_counter بيبعت العرض بحالة 'countered' فالمسار ده لسه شغال.)
--   • svc_confirm_completion: الشغلانة لازم تكون ('scheduled','in_progress','provider_done').
--     لو مفيش شغلانة أصلاً (صفوف قديمة) الفحص بيتخطى — مفيش سلوك قديم بيتكسر.
--
-- آمن يتنفّذ أكتر من مرة. فيه حرس بيوقف التنفيذ لو النسخة الحية مختلفة عن المتوقع،
-- وفيه بلوك تحقق في الآخر بيثبت الحالتين وبيرجّع كل بياناته (savepoint + rollback داخلي).

begin;

-- ═══ حرس: النسخة الحية لازم تكون النسخة المعروفة ═══
do $$
declare a text;
begin
  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_agree' and p.pronargs = 3;
  if a is null then
    raise exception '105: svc_agree(uuid,uuid,numeric) مش موجودة على القاعدة';
  end if;
  if a not like '%العرض مش تابع للطلب%' or a not like '%تم الاتفاق على السعر%' then
    raise exception '105: نسخة svc_agree الحية مختلفة عن المتوقع — التنفيذ متوقف، بلّغ قبل أي تغيير';
  end if;

  select p.prosrc into a from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_confirm_completion' and p.pronargs = 1;
  if a is null then
    raise exception '105: svc_confirm_completion(uuid) مش موجودة على القاعدة';
  end if;
  if a not like '%الطلب مش جاهز للتأكيد%' or a not like '%svc_issue_receipt%' then
    raise exception '105: نسخة svc_confirm_completion الحية مختلفة عن المتوقع — التنفيذ متوقف، بلّغ قبل أي تغيير';
  end if;
  if a like '%الشغلانة حالتها%' then
    raise notice '105: الفحص موجود بالفعل على القاعدة — الملف ده متطبّق قبل كده';
  end if;
end $$;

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
  -- 105: العرض لازم يكون قايم. المرفوض/المسحوب/المقبول مايتقبلش تاني.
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

CREATE OR REPLACE FUNCTION public.svc_confirm_completion(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; j public.svc_jobs; final numeric; coll numeric;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status not in ('provider_done','agreed','on_way','arrived','started') then
    raise exception 'الطلب مش جاهز للتأكيد (الحالة: %)', o.status using errcode = 'P0001';
  end if;
  -- 105: الشغلانة نفسها لازم تكون مفتوحة. شغلانة ملغية أو مكتملة مايتمش تأكيدها.
  select * into j from public.svc_jobs where order_id = o.id;
  if j.id is not null and j.status not in ('scheduled','in_progress','provider_done') then
    raise exception 'الشغلانة حالتها «%» — مش ممكن تأكيد الإتمام.', j.status using errcode = 'P0001';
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
end $function$;


-- ═══ بلوك تحقق: بيثبت الحالتين وبيرجّع كل اللي عمله ═══
do $$
declare
  u  uuid := '11111111-1111-1111-1111-111111111101';
  sid uuid; vid uuid; p1 uuid; u1 uuid;
  minamt numeric; price numeric;
  o jsonb; oid uuid; q jsonb; qa uuid; r jsonb;
  err text; jid uuid; jstatus text;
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
      raise notice '105: التحقق متخطّى — ناقص خدمة نشطة أو قرية في منطقة مفتوحة أو مزوّد معتمد';
      raise exception using errcode = 'P0001', message = '__OK__';
    end if;
    price := minamt + 100;

    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 105: عرض مسحوب', vid, null, null, null, null, array[p1]);
    oid := (o->>'id')::uuid;

    -- ١. عرض مسحوب مايتقبلش
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid, price, 'عرض للتحقق');
    qa := (q->>'id')::uuid;
    perform public.svc_withdraw_quote(qa);
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_accept_quote(qa);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then
      raise exception 'التحقق فشل: عرض مسحوب اتقبل!';
    end if;
    if err not like '%مش متاح للقبول%' then
      raise exception 'التحقق فشل: الرسالة مختلفة عن المتوقع: %', err;
    end if;

    -- ٢. المسار الطبيعي لسه شغال: عرض جديد يتقبل
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid, price, 'عرض سليم');
    qa := (q->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);
    if (r->>'ok') is distinct from 'true' then
      raise exception 'التحقق فشل: العرض السليم ماتقبلش';
    end if;
    if (select status from public.svc_orders where id = oid) <> 'agreed' then
      raise exception 'التحقق فشل: الطلب مابقاش agreed';
    end if;

    -- ٣. شغلانة ملغية مايتأكّدش إتمامها — الطلب سايبه agreed عمدًا
    select id, status into jid, jstatus from public.svc_jobs where order_id = oid;
    if jid is null then
      raise exception 'التحقق فشل: الشغلانة ماتفتحتش';
    end if;
    update public.svc_jobs set status = 'cancelled' where id = jid;
    update public.svc_orders set status = 'agreed' where id = oid;   -- الطلب سايبه agreed عمدًا
    begin
      r := public.svc_confirm_completion(oid);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then
      raise exception 'التحقق فشل: إتمام شغلانة ملغية عدّى!';
    end if;
    if err not like '%الشغلانة حالتها%' then
      raise exception 'التحقق فشل: رسالة الشغلانة مختلفة: %', err;
    end if;

    -- ٤. المسار الطبيعي لسه شغال: شغلانة مفتوحة تتأكد
    update public.svc_jobs set status = 'provider_done' where id = jid;
    update public.svc_orders set status = 'provider_done' where id = oid;
    r := public.svc_confirm_completion(oid);
    if (r->>'ok') is distinct from 'true' then
      raise exception 'التحقق فشل: تأكيد الإتمام الطبيعي اترفض';
    end if;
    if (select status from public.svc_orders where id = oid) <> 'completed' then
      raise exception 'التحقق فشل: الطلب مابقاش completed';
    end if;
    if (select status from public.svc_jobs where id = jid) <> 'completed' then
      raise exception 'التحقق فشل: الشغلانة مابقتش completed';
    end if;

    raise notice '105: التحقق نجح — العرض المسحوب بيترفض، والمسار الطبيعي لسه شغال.';
    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm = '__OK__' then
      raise notice '105: خلص التحقق ورجّع كل بياناته (مفيش أي صف اتسجل).';
    else
      raise exception '105: التحقق فشل — %', sqlerrm;
    end if;
  end;
end $$;

commit;
