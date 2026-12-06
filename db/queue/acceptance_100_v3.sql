-- acceptance_100.sql — بند ٩ (تقديم العروض) + بند ١٠ (مقارنة العروض)
-- بيتنفّذ في ترانزاكشن و rollback في الآخر: مفيش أي كتابة دائمة.
begin;
create temp table _t100(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  u  uuid := '11111111-1111-1111-1111-111111111101';
  sid uuid; vid uuid;
  p1 uuid; u1 uuid; p2 uuid; u2 uuid; p3 uuid; u3 uuid;
  minamt numeric; maxtgt int;
  o jsonb; ob jsonb; oid uuid; obid uuid; q jsonb; qa uuid; qb uuid;
  err text; d jsonb; r jsonb; n int; cnt int;
begin
  select coalesce(min_order_amount, 150), coalesce(max_quote_targets, 3)
    into minamt, maxtgt from public.svc_settings where id = 1;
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
  select p.id, p.user_id into p3, u3 from public.svc_providers p
   where p.verification_status = 'approved' and p.user_id is not null
     and p.id <> p1 and p.id <> p2
   order by p.is_test, p.created_at limit 1;

  if sid is null or vid is null or p1 is null or p2 is null or maxtgt < 2 then
    insert into _t100(name, ok, detail)
    values ('كل البنود', null, 'SKIP: ناقص خدمة نشطة أو قرية في منطقة مفتوحة أو مزوّدين معتمدين');
    return;
  end if;

  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    o := public.svc_create_order(sid, 'اختبار قبول 100: طلب عروض سعر', vid, null, null, null, null, array[p1,p2]);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  if o is not null then oid := (o->>'id')::uuid; end if;
  insert into _t100(name, ok, detail) values ('S1 إنشاء طلب موجّه لمزوّدين',
    err = 'NO_ERROR' and oid is not null and (o->>'status') = 'sent',
    coalesce(err, 'status=' || (o->>'status')) || ' targets=' ||
      coalesce((select count(*)::text from public.svc_order_targets t where t.order_id = oid), '0'));
  if oid is null then
    insert into _t100(name, ok, detail) values ('باقي البنود', null, 'SKIP: الطلب مااتعملش');
    return;
  end if;

  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    q := public.svc_submit_quote(oid, minamt + 100, 'عرض أول', 60);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  if q is not null then qa := (q->>'id')::uuid; end if;
  insert into _t100(name, ok, detail) values ('S2 مزوّد ١ يقدّم عرض',
    err = 'NO_ERROR' and qa is not null and (q->>'status') = 'sent'
      and (q->>'price')::numeric = minamt + 100,
    coalesce(err, 'price=' || (q->>'price') || ' status=' || (q->>'status')));

  select status into err from public.svc_orders where id = oid;
  select count(*) into cnt from public.svc_order_targets where order_id = oid and provider_id = p1 and status = 'quoted';
  insert into _t100(name, ok, detail) values ('S3 الطلب بيتحوّل «quoted» والهدف بيتسجّل «quoted»',
    err = 'quoted' and cnt = 1, 'order=' || coalesce(err,'-') || ' target_quoted=' || cnt);

  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    q := public.svc_submit_quote(oid, minamt + 120);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t100(name, ok, detail) values ('S4 عرض تاني من نفس المزوّد بيترفض',
    err like '%عندك عرض قايم بالفعل%', err);

  perform set_config('request.jwt.claims', json_build_object('sub', u2::text, 'role','authenticated')::text, true);
  begin
    q := public.svc_submit_quote(oid, minamt + 50, 'عرض تاني', 90);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  if q is not null then qb := (q->>'id')::uuid; end if;
  insert into _t100(name, ok, detail) values ('S5 مزوّد ٢ يقدّم عرض منافس',
    err = 'NO_ERROR' and qb is not null, coalesce(err, 'quote=' || coalesce(qb::text,'-')));

  if p3 is not null then
    perform set_config('request.jwt.claims', json_build_object('sub', u3::text, 'role','authenticated')::text, true);
    begin
      q := public.svc_submit_quote(oid, minamt + 200);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    insert into _t100(name, ok, detail) values ('S6 مزوّد مش موجّه للطلب مايقدّرش يعرض',
      err like '%مش موجه لك%', err);
  else
    insert into _t100(name, ok, detail) values ('S6 مزوّد مش موجّه للطلب مايقدّرش يعرض', null, 'SKIP: مفيش مزوّد تالت');
  end if;

  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    d := public.svc_order_detail(oid);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t100(name, ok, detail) values ('S7 مقارنة العروض: svc_order_detail بترجّع العرضين بسعرهم',
    err = 'NO_ERROR' and d is not null
      and jsonb_array_length(coalesce(d->'quotes','[]'::jsonb)) = 2
      and (d->'quotes'->0->>'price')::numeric = minamt + 50
      and (d->'quotes'->1->>'price')::numeric = minamt + 100,
    coalesce(err, 'quotes=' || coalesce(jsonb_array_length(d->'quotes'),0)::text
      || ' prices=' || coalesce((d->'quotes'->0->>'price'),'-') || ',' || coalesce((d->'quotes'->1->>'price'),'-')));

  begin
    r := public.svc_my_orders('resident', 50);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  select count(*) into cnt from jsonb_array_elements(coalesce(r,'[]'::jsonb)) x where x->>'id' = oid::text;
  insert into _t100(name, ok, detail) values ('S8 svc_my_orders بتعرض الطلب وعدد العروض القايمة',
    err = 'NO_ERROR' and cnt = 1
      and (select (x->>'quotes_count')::int from jsonb_array_elements(coalesce(r,'[]'::jsonb)) x where x->>'id' = oid::text) = 2,
    coalesce(err, 'found=' || cnt));

  perform set_config('request.jwt.claims', json_build_object('sub', u2::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_withdraw_quote(qb);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t100(name, ok, detail) values ('S9 المزوّد يسحب عرضه',
    err = 'NO_ERROR' and (select status from public.svc_quotes where id = qb) = 'withdrawn',
    coalesce(err, (select status from public.svc_quotes where id = qb)));

  -- مزوّد تاني (مش صاحب العرض) يحاول يسحب عرض مش بتاعه
  if u2 is not null then
    perform set_config('request.jwt.claims', json_build_object('sub', u2::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_withdraw_quote(qa);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    insert into _t100(name, ok, detail) values ('S10 مزوّد مايسحبش عرض مزوّد تاني',
      err like '%مش بتاعك%', err);
  else
    insert into _t100(name, ok, detail) values ('S10 مزوّد مايسحبش عرض مزوّد تاني', null, 'SKIP: مفيش مزوّد تاني');
  end if;

  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_counter_offer(qa, minamt + 80, 'ممكن تنزل شوية؟');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t100(name, ok, detail) values ('S11 العميل يقدّم عرض مقابل',
    err = 'NO_ERROR' and (r->>'counters_used')::int = 1
      and (select status from public.svc_quotes where id = qa) = 'countered',
    coalesce(err, 'used=' || coalesce(r->>'counters_used','-') || ' max=' || coalesce(r->>'max','-')));

  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_respond_counter(qa, 'accept');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t100(name, ok, detail) values ('S12 المزوّد يقبل العرض المقابل → اتفاق بسعر التفاوض',
    err = 'NO_ERROR' and (select status from public.svc_orders where id = oid) = 'agreed'
      and (select agreed_price from public.svc_orders where id = oid) = minamt + 80
      and (select status from public.svc_quotes where id = qa) = 'accepted',
    coalesce(err, 'agreed=' || coalesce((select agreed_price::text from public.svc_orders where id = oid),'-')));

  perform set_config('request.jwt.claims', json_build_object('sub', u2::text, 'role','authenticated')::text, true);
  begin
    q := public.svc_submit_quote(oid, minamt + 10);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t100(name, ok, detail) values ('S13 بعد الاتفاق مفيش عروض جديدة',
    err like '%مابقاش بياخد عروض%', err);

  -- عرض اتسحب: هل ممكن يتقبل؟ (على طلب منفصل عشان مايأثرش على اللي فوق)
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    ob := public.svc_create_order(sid, 'اختبار قبول 100: عرض مسحوب', vid, null, null, null, null, array[p1]);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  if ob is not null then obid := (ob->>'id')::uuid; end if;
  if obid is null then
    insert into _t100(name, ok, detail) values ('S14 عرض مسحوب مايتقبلش', null, 'SKIP: الطلب التاني مااتعملش: ' || coalesce(err,'-'));
    return;
  end if;
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    q := public.svc_submit_quote(obid, minamt + 60);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  if q is not null then qa := (q->>'id')::uuid; end if;
  perform public.svc_withdraw_quote(qa);
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_accept_quote(qa);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t100(name, ok, detail) values ('S14 عرض مسحوب مايتقبلش',
    err <> 'NO_ERROR',
    case when err = 'NO_ERROR' then 'خطر: عرض مسحوب اتقبل! order_status=' || (select status from public.svc_orders where id = obid) else err end);
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, detail from _t100 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t100;
rollback;
