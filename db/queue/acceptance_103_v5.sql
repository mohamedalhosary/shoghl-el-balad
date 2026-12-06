-- acceptance_103.sql — بند ١٤ (تسجيل المبلغ المحصّل) + بند ١٥ (دفتر العمولة)
-- بيتنفّذ في ترانزاكشن و rollback: مفيش أي كتابة دائمة.
begin;
create temp table _t103(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  u  uuid := '11111111-1111-1111-1111-111111111101';
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  sid uuid; vid uuid; p1 uuid; u1 uuid;
  minamt numeric; rate numeric; price numeric;
  o jsonb; oidA uuid; oidB uuid; q jsonb; qa uuid; r jsonb;
  jidA uuid; jidB uuid; cidA uuid; cidB uuid; coll uuid;
  err text; n int; cnt int; amt numeric; base numeric;
  need int; i int; oidC uuid; jidC uuid; left_orders int;
begin
  -- 103_v5: نرفع سقف الطلبات اليومي جوه الترانزاكشن نفسه، لأن الحساب التجريبي ممكن يكون
  -- وصل السقف من تشغيلات النهاردة. الملف كله بينتهي بـrollback فمفيش أثر دائم على الإعداد.
  update public.svc_settings set max_orders_per_day = 100 where id = 1;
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
  if sid is null or vid is null or p1 is null then
    insert into _t103(name, ok, detail) values ('كل البنود', null, 'SKIP: ناقص خدمة/قرية مفتوحة/مزوّد معتمد');
    return;
  end if;
  -- 108/110: المزوّد بقى ليه أول ٣ شغلانات مسوّاة مجانية. بنستهلكهم الأول بدورات حقيقية،
  -- وإلا كل الشغلانات هتطلع waived بصفر والاختبار هيقيس حاجة مش موجودة.
  select greatest(0, 3 - (select count(*) from public.svc_commissions where provider_id = p1)) into need;
  if need > 0 then
    select coalesce(s.max_orders_per_day, 10)
             - (select count(*) from public.svc_orders o
                 where o.resident_id = u and o.status <> 'draft'
                   and o.created_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo'))
        into left_orders
        from public.svc_settings s where s.id = 1;
    if coalesce(left_orders, 99) < need + 4 then
      insert into _t103(name, ok, detail) values ('إعداد: استهلاك الشريحة المجانية', null,
        'SKIP: الحد اليومي للطلبات مايكفيش (' || need || ' شغلانة مطلوبة)');
      return;
    end if;
    for i in 1..need loop
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      o := public.svc_create_order(sid, '103: استهلاك الشريحة المجانية ' || i, vid, null, null, null, null, array[p1]);
      oidC := (o->>'id')::uuid;
      perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
      q := public.svc_submit_quote(oidC, minamt + 100);
      qa := (q->>'id')::uuid;
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      r := public.svc_accept_quote(qa);
      select id into jidC from public.svc_jobs where order_id = oidC;
      perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
      perform public.svc_job_set_status(jidC, 'in_progress');
      perform public.svc_job_set_status(jidC, 'provider_done');
      perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
      r := public.svc_confirm_completion(oidC);
    end loop;
    insert into _t103(name, ok, detail) values ('إعداد: استهلاك أول ٣ شغلانات مجانية', true,
      need || ' شغلانة اتسوّت — النسبة بعدها ' || public.svc_commission_rate_for(p1));
  end if;
  price := minamt + 400;   -- 550 لو الحد الأدنى 150 → عمولة 55

  -- التجهيز: طلبين، عرض وقبول لكل واحد
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  o := public.svc_create_order(sid, 'اختبار قبول 103: تحصيل أ', vid, null, null, null, null, array[p1]);
  oidA := (o->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  q := public.svc_submit_quote(oidA, price, 'عرض أ');
  qa := (q->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  r := public.svc_accept_quote(qa);
  select id into jidA from public.svc_jobs where order_id = oidA;

  o := public.svc_create_order(sid, 'اختبار قبول 103: تحصيل ب', vid, null, null, null, null, array[p1]);
  oidB := (o->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  q := public.svc_submit_quote(oidB, price, 'عرض ب');
  qa := (q->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  r := public.svc_accept_quote(qa);
  select id into jidB from public.svc_jobs where order_id = oidB;

  insert into _t103(name, ok, detail) values ('S0 التجهيز: شغلانتين + نسبة العمولة',
    jidA is not null and jidB is not null, 'A=' || coalesce(jidA::text,'-') || ' B=' || coalesce(jidB::text,'-') || ' rate=' || rate);
  if jidA is null or jidB is null then
    insert into _t103(name, ok, detail) values ('باقي البنود', null, 'SKIP: الشغلانات ماتفتحتش');
    return;
  end if;

  -- S1 نسبة العمولة 10% زي قرار المالك
  insert into _t103(name, ok, detail) values ('S1 نسبة العمولة = 0.10', rate = 0.10, 'rate=' || rate);

  -- S2 التحصيل قبل الإتمام مرفوض (شغلانة B لسه scheduled)
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_collection_submit(p_job => jidB, p_amount => 10, p_method => 'cash', p_proof_path => 'proof/x.jpg');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t103(name, ok, detail) values ('S2 تحصيل قبل الإتمام مرفوض',
    err like '%التحصيل بيتسجل بعد إتمام الشغلانة%', err);

  -- S3 إتمام الشغلانة A (المزوّد يبدأ ويعلن، العميل يأكد)
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  perform public.svc_job_set_status(jidA, 'in_progress');
  perform public.svc_job_set_status(jidA, 'provider_done');
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_confirm_completion(oidA);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  select id, amount, base_amount into cidA, amt, base from public.svc_commissions where job_id = jidA;
  insert into _t103(name, ok, detail) values ('S3 الشغلانة A خلصت وعمولتها اتسجلت',
    err = 'NO_ERROR' and cidA is not null and amt = round(price * rate, 2),
    coalesce(err, 'commission=' || coalesce(amt::text,'-') || ' base=' || coalesce(base::text,'-')));

  -- S4 طريقة دفع غير معروفة
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_collection_submit(p_job => jidA, p_amount => amt, p_method => 'bitcoin', p_proof_path => 'proof/x.jpg');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t103(name, ok, detail) values ('S4 طريقة دفع غير معروفة مرفوضة',
    err like '%طريقة دفع غير معروفة%', err);

  -- S5 إثبات التحصيل إلزامي
  begin
    r := public.svc_collection_submit(p_job => jidA, p_amount => amt, p_method => 'cash');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t103(name, ok, detail) values ('S5 إثبات التحصيل إلزامي',
    err like '%إثبات التحصيل مطلوب%', err);

  -- S6 العميل مايسجّلش تحصيل
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_collection_submit(p_job => jidA, p_amount => amt, p_method => 'cash', p_proof_path => 'proof/x.jpg');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t103(name, ok, detail) values ('S6 العميل مايسجّلش تحصيل',
    err like '%المزوّد بس اللي يسجل التحصيل%', err);

  -- S7 المزوّد يسجّل التحصيل
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_collection_submit(p_job => jidA, p_amount => amt, p_method => 'cash',
           p_reference => 'REF-103', p_proof_path => 'proof/103.jpg', p_note => 'تحصيل كاش');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  if r is not null then coll := (r->>'collection_id')::uuid; end if;
  insert into _t103(name, ok, detail) values ('S7 المزوّد يسجّل التحصيل → pending',
    err = 'NO_ERROR' and coll is not null and (r->>'status') = 'pending' and (r->>'amount')::numeric = amt,
    coalesce(err, 'collection=' || coalesce(coll::text,'-') || ' amount=' || coalesce(r->>'amount','-')));

  -- S8 الإدارة تعتمد التحصيل
  perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_admin_collection_review(p_id => coll, p_approve => true, p_note => 'معتمد اختبار 103');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t103(name, ok, detail) values ('S8 اعتماد التحصيل → approved والعمولة collected',
    err = 'NO_ERROR'
      and (select status from public.svc_collections where id = coll) = 'approved'
      and (select status from public.svc_commissions where id = cidA) = 'collected'
      and exists (select 1 from public.svc_transactions t where t.idempotency_key = 'collection:' || coll::text),
    coalesce(err, 'coll=' || coalesce((select status from public.svc_collections where id = coll),'-')
      || ' comm=' || coalesce((select status from public.svc_commissions where id = cidA),'-')));

  -- S9 اعتماد تاني مرفوض
  begin
    r := public.svc_admin_collection_review(p_id => coll, p_approve => true);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t103(name, ok, detail) values ('S9 اعتماد التحصيل مرتين مرفوض',
    err like '%اتتراجع قبل كده%' or err like '%اترجّع قبل كده%' or err like '%قبل كده%', err);

  -- S10 التسوية مش بتتكرر (أهم بند في الدفتر)
  perform public.svc_job_settle(jidA);
  perform public.svc_job_settle(jidA);
  insert into _t103(name, ok, detail) values ('S10 تسوية الشغلانة مرتين مايكرّرش العمولة ولا الحركة',
    (select count(*) from public.svc_commissions where job_id = jidA) = 1
      and (select count(*) from public.svc_transactions where idempotency_key = 'job:' || jidA::text || ':commission') = 1
      and (select count(*) from public.svc_transactions where idempotency_key = 'job:' || jidA::text || ':value') = 1,
    'comm=' || (select count(*) from public.svc_commissions where job_id = jidA)
      || ' tx_comm=' || (select count(*) from public.svc_transactions where idempotency_key = 'job:' || jidA::text || ':commission'));

  -- S11 العمولة المحصّلة مابتتعدلش
  begin
    update public.svc_commissions set amount = amount + 1 where id = cidA;
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t103(name, ok, detail) values ('S11 العمولة المحصّلة مقفولة ضد التعديل', err <> 'NO_ERROR', err);

  -- S12 الدفتر مقفول ضد التعديل
  begin
    update public.svc_transactions set amount = amount + 1
     where idempotency_key = 'job:' || jidA::text || ':commission';
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t103(name, ok, detail) values ('S12 حركات الدفتر مقفولة ضد التعديل', err <> 'NO_ERROR', err);

  -- S13 تعديل عمولة محصّلة مرفوض من دالة التصحيح نفسها
  begin
    r := public.svc_commission_adjust(cidA, 100, 'محاولة تعديل بعد التحصيل');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t103(name, ok, detail) values ('S13 تصحيح عمولة محصّلة مرفوض',
    err like '%اتحصّلت بالفعل%' or err like '%اتحصلت بالفعل%' or err <> 'NO_ERROR', err);

  -- S14 المبلغ المحصّل بيتسجل ومابيغيّرش العمولة (شغلانة B)
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  perform public.svc_job_set_status(jidB, 'in_progress');
  perform public.svc_job_set_status(jidB, 'provider_done');
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  r := public.svc_confirm_completion(oidB);
  select id into cidB from public.svc_commissions where job_id = jidB;
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_collection_submit(p_job => jidB, p_amount => 1, p_method => 'cash',
           p_proof_path => 'proof/103b.jpg', p_collected_amount => 400);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  -- بعد قرار محمد: العمولة على المبلغ المتفق عليه، والمحصّل بيتسجل بس ومابيأثرش
  insert into _t103(name, ok, detail) values ('S14 المبلغ المحصّل (400) بيتسجل ومابيغيّرش العمولة (' || round(price * rate, 2) || ')',
    err = 'NO_ERROR'
      and (select base_amount from public.svc_commissions where id = cidB) = price
      and (select amount from public.svc_commissions where id = cidB) = round(price * rate, 2)
      and not exists (select 1 from public.svc_commission_adjustments a where a.commission_id = cidB)
      and (select collected_amount from public.svc_collections where job_id = jidB order by submitted_at desc limit 1) = 400,
    coalesce(err, 'base=' || coalesce((select base_amount::text from public.svc_commissions where id = cidB),'-')
      || ' amount=' || coalesce((select amount::text from public.svc_commissions where id = cidB),'-')
      || ' collected=' || coalesce((select collected_amount::text from public.svc_collections where job_id = jidB order by submitted_at desc limit 1),'-')));
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, detail from _t103 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t103;
rollback;
