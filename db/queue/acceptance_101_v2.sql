-- acceptance_101.sql — بند ١١: قبول العرض (عرض واحد بس، والباقي مرفوض)
-- أهم اختبار في Stage A: لو اتنين عروض اتقبلوا على نفس الطلب، الثقة في المنتج تتكسر.
-- بيتنفّذ في ترانزاكشن و rollback: مفيش أي كتابة دائمة.
begin;
create temp table _t101(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  u  uuid := '11111111-1111-1111-1111-111111111101';
  sid uuid; vid uuid; p1 uuid; u1 uuid; p2 uuid; u2 uuid;
  minamt numeric; maxtgt int; rate numeric;
  o jsonb; oid uuid; q jsonb; qa uuid; qb uuid; r jsonb;
  err text; jid uuid; n int; cnt int; pa numeric; pb numeric; jstatus text; jprice numeric;
begin
  select coalesce(min_order_amount,150), coalesce(max_quote_targets,3)
    into minamt, maxtgt from public.svc_settings where id = 1;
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

  if sid is null or vid is null or p1 is null or p2 is null or maxtgt < 2 then
    insert into _t101(name, ok, detail)
    values ('كل البنود', null, 'SKIP: ناقص خدمة/قرية مفتوحة/مزوّدين معتمدين');
    return;
  end if;
  pa := minamt + 120;   -- سعر مزوّد ١ (أغلى)
  pb := minamt + 40;    -- سعر مزوّد ٢ (أرخص)

  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  o := public.svc_create_order(sid, 'اختبار قبول 101: قبول عرض واحد', vid, null, null, null, null, array[p1,p2]);
  oid := (o->>'id')::uuid;

  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  q := public.svc_submit_quote(oid, pa, 'عرض مزوّد ١', 60);
  qa := (q->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub', u2::text, 'role','authenticated')::text, true);
  q := public.svc_submit_quote(oid, pb, 'عرض مزوّد ٢', 120);
  qb := (q->>'id')::uuid;

  insert into _t101(name, ok, detail) values ('S0 التجهيز: طلب + عرضين قايمين',
    qa is not null and qb is not null and qa <> qb,
    'quotes=' || (select count(*) from public.svc_quotes where order_id = oid and status in ('sent','countered')));
  if qa is null or qb is null then
    insert into _t101(name, ok, detail) values ('باقي البنود', null, 'SKIP: العروض ماتعملتش');
    return;
  end if;

  -- S1 قبول عرض مزوّد ٢ (الأرخص)
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_accept_quote(qb);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t101(name, ok, detail) values ('S1 العميل يقبل عرض واحد',
    err = 'NO_ERROR' and (r->>'ok')::boolean and (r->>'agreed_price')::numeric = pb,
    coalesce(err, 'agreed=' || coalesce(r->>'agreed_price','-')));

  -- S2 الطلب اتفق على المزوّد الصح وبالسعر الصح
  insert into _t101(name, ok, detail) values ('S2 الطلب «agreed» على المزوّد والسعر المختار',
    (select status from public.svc_orders where id = oid) = 'agreed'
      and (select provider_id from public.svc_orders where id = oid) = p2
      and (select agreed_price from public.svc_orders where id = oid) = pb,
    'status=' || coalesce((select status from public.svc_orders where id = oid),'-')
      || ' provider_ok=' || coalesce(((select provider_id from public.svc_orders where id = oid) = p2)::text,'-')
      || ' price=' || coalesce((select agreed_price::text from public.svc_orders where id = oid),'-'));

  -- S3 عرض واحد مقبول بس والباقي مرفوض
  select count(*) filter (where status = 'accepted'), count(*) filter (where status = 'rejected')
    into n, cnt from public.svc_quotes where order_id = oid;
  insert into _t101(name, ok, detail) values ('S3 عرض واحد مقبول بس والباقي «rejected»',
    n = 1 and cnt = 1 and (select status from public.svc_quotes where id = qb) = 'accepted'
      and (select status from public.svc_quotes where id = qa) = 'rejected',
    'accepted=' || n || ' rejected=' || cnt);

  -- S4 أهداف الطلب: المقبول accepted والباقي declined
  select count(*) filter (where provider_id = p2 and status = 'accepted'),
         count(*) filter (where provider_id = p1 and status = 'declined')
    into n, cnt from public.svc_order_targets where order_id = oid;
  insert into _t101(name, ok, detail) values ('S4 أهداف الطلب اتقفلت صح',
    n = 1 and cnt = 1, 'p2_accepted=' || n || ' p1_declined=' || cnt);

  -- S5 الشغلانة اتفتحت تلقائيًا بسعر الاتفاق
  select id, status, agreed_price into jid, jstatus, jprice from public.svc_jobs where order_id = oid;
  insert into _t101(name, ok, detail) values ('S5 الشغلانة اتفتحت تلقائيًا بسعر الاتفاق',
    jid is not null and jstatus = 'scheduled' and jprice = pb,
    'job=' || coalesce(jid::text,'-') || ' status=' || coalesce(jstatus,'-') || ' price=' || coalesce(jprice::text,'-'));

  -- S6 اتفاق الشغلانة الموثق
  insert into _t101(name, ok, detail) values ('S6 اتفاق موثق في svc_job_agreements',
    exists (select 1 from public.svc_job_agreements a where a.order_id = oid and a.provider_id = p2 and a.price = pb),
    'agreements=' || (select count(*) from public.svc_job_agreements where order_id = oid));

  -- S7 أثر القبول: حدث + رسالة نظام
  insert into _t101(name, ok, detail) values ('S7 حدث «accept» + رسالة نظام للعميل',
    exists (select 1 from public.svc_quote_events e where e.order_id = oid and e.kind = 'accept')
      and exists (select 1 from public.svc_messages m where m.order_id = oid and m.kind = 'system'),
    'events=' || (select count(*) from public.svc_quote_events where order_id = oid and kind = 'accept'));

  -- S8 أخطر حالة: قبول العرض التاني بعد ما الطلب اتفق
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_accept_quote(qa);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t101(name, ok, detail) values ('S8 قبول عرض تاني بعد الاتفاق مرفوض',
    err <> 'NO_ERROR',
    case when err = 'NO_ERROR' then 'خطر: عرض تاني اتقبل! provider=' || coalesce((select provider_id::text from public.svc_orders where id = oid),'-') else err end);

  -- S9 مفيش مزوّد تاني يقدر يعرض بعد الاتفاق
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    q := public.svc_submit_quote(oid, minamt + 5);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t101(name, ok, detail) values ('S9 بعد الاتفاق مفيش عروض جديدة',
    err like '%مابقاش بياخد عروض%', err);

  -- S10 سعر العرض المقبول مقفول
  begin
    update public.svc_quotes set price = price + 1 where id = qb;
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t101(name, ok, detail) values ('S10 سعر العرض المقبول مقفول ضد التعديل',
    err like '%مقفول%', err);

  -- S11 مش العميل مايقبلش
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_accept_quote(qb);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t101(name, ok, detail) values ('S11 مزوّد مايقدرش يقبل عرض',
    err like '%مالكش صلاحية%', err);

  -- S12 عرض مش موجود
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_accept_quote(gen_random_uuid());
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t101(name, ok, detail) values ('S12 عرض مش موجود بيرفض برسالة عربية',
    err like '%العرض مش موجود%', err);

  -- S13 العمولة مش بتتسجل عند القبول — بتتسجل عند تأكيد الإتمام (اتأكد في 102 S10)
  insert into _t101(name, ok, detail) values ('S13 مفيش عمولة عند قبول العرض (بتتسجل عند الإتمام)',
    (select count(*) from public.svc_commissions where job_id = jid) = 0,
    'commissions=' || (select count(*) from public.svc_commissions where job_id = jid)
      || ' rate=' || rate || ' (المتوقع 0 لحد تأكيد الإتمام)');
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, detail from _t101 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t101;
rollback;
