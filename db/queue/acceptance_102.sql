-- acceptance_102.sql — بند ١٢ (دورة حياة الشغلانة) + بند ١٣ (تأكيد الإتمام)
-- بيتنفّذ في ترانزاكشن و rollback: مفيش أي كتابة دائمة.
begin;
create temp table _t102(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  u  uuid := '11111111-1111-1111-1111-111111111101';
  sid uuid; vid uuid; p1 uuid; u1 uuid;
  minamt numeric; rate numeric; price numeric; finalp numeric;
  o jsonb; oid uuid; q jsonb; qa uuid; r jsonb;
  err text; jid uuid; jstatus text; n int; cnt int; amt numeric; rno text; rno2 text;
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
  if sid is null or vid is null or p1 is null then
    insert into _t102(name, ok, detail) values ('كل البنود', null, 'SKIP: ناقص خدمة/قرية مفتوحة/مزوّد معتمد');
    return;
  end if;
  price := minamt + 100;
  finalp := price + 100;

  -- التجهيز: طلب → عرض → قبول → شغلانة
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  o := public.svc_create_order(sid, 'اختبار قبول 102: دورة الشغلانة', vid, null, null, null, null, array[p1]);
  oid := (o->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  q := public.svc_submit_quote(oid, price, 'عرض 102', 60);
  qa := (q->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  r := public.svc_accept_quote(qa);
  select id, status into jid, jstatus from public.svc_jobs where order_id = oid;
  insert into _t102(name, ok, detail) values ('S1 التجهيز: شغلانة «scheduled» بسعر الاتفاق',
    jid is not null and jstatus = 'scheduled',
    'job=' || coalesce(jid::text,'-') || ' status=' || coalesce(jstatus,'-'));
  if jid is null then
    insert into _t102(name, ok, detail) values ('باقي البنود', null, 'SKIP: الشغلانة ماتفتحتش');
    return;
  end if;

  -- S2 العميل مايبدأش الشغلانة
  begin
    r := public.svc_job_set_status(jid, 'in_progress');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t102(name, ok, detail) values ('S2 العميل مايقدرش يبدأ الشغلانة',
    err like '%المزوّد بس اللي يبدأ%', err);

  -- S3 المزوّد يبدأ
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_job_set_status(jid, 'in_progress');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t102(name, ok, detail) values ('S3 المزوّد يبدأ → الشغلانة in_progress والطلب started',
    err = 'NO_ERROR'
      and (select status from public.svc_jobs where id = jid) = 'in_progress'
      and (select status from public.svc_orders where id = oid) = 'started'
      and (select started_at is not null from public.svc_jobs where id = jid)
      and exists (select 1 from public.svc_job_events e where e.job_id = jid and e.status = 'in_progress'),
    coalesce(err, 'job=' || coalesce((select status from public.svc_jobs where id = jid),'-')
      || ' order=' || coalesce((select status from public.svc_orders where id = oid),'-')));

  -- S4 المزوّد يسجل القيمة النهائية
  begin
    r := public.svc_job_set_final(jid, finalp);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t102(name, ok, detail) values ('S4 القيمة النهائية بتتسجل على الشغلانة والطلب',
    err = 'NO_ERROR'
      and (select final_price from public.svc_jobs where id = jid) = finalp
      and (select final_price from public.svc_orders where id = oid) = finalp,
    coalesce(err, 'job_final=' || coalesce((select final_price::text from public.svc_jobs where id = jid),'-')));

  -- S5 العميل مايعلنش الخلاص
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_job_set_status(jid, 'provider_done');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t102(name, ok, detail) values ('S5 العميل مايعلنش «المزوّد خلّص»',
    err like '%المزوّد بس اللي يعلن الخلاص%', err);

  -- S6 المزوّد يعلن الخلاص
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_job_set_status(jid, 'provider_done');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t102(name, ok, detail) values ('S6 المزوّد يعلن الخلاص → provider_done',
    err = 'NO_ERROR'
      and (select status from public.svc_jobs where id = jid) = 'provider_done'
      and (select provider_done_at is not null from public.svc_jobs where id = jid),
    coalesce(err, 'job=' || coalesce((select status from public.svc_jobs where id = jid),'-')));

  -- S7 المزوّد مايقفلش الشغلانة بنفسه
  begin
    r := public.svc_job_set_status(jid, 'completed');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t102(name, ok, detail) values ('S7 المزوّد مايأكّدش الإتمام بنفسه',
    err like '%العميل بس اللي يأكد الإتمام%', err);

  -- S8 العميل يأكد الإتمام
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_confirm_completion(oid);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t102(name, ok, detail) values ('S8 العميل يأكد الإتمام → completed + إيصال',
    err = 'NO_ERROR' and (r->>'ok')::boolean
      and (r->>'final_price')::numeric = finalp
      and (r->>'collected_amount')::numeric = finalp
      and (r->'receipt') is not null,
    coalesce(err, 'final=' || coalesce(r->>'final_price','-') || ' collected=' || coalesce(r->>'collected_amount','-')));

  -- S9 الشغلانة اتقفلت والطلب completed
  insert into _t102(name, ok, detail) values ('S9 الشغلانة «completed» والطلب «completed»',
    (select status from public.svc_jobs where id = jid) = 'completed'
      and (select completed_at is not null from public.svc_jobs where id = jid)
      and (select status from public.svc_orders where id = oid) = 'completed'
      and (select resident_confirmed_at is not null from public.svc_orders where id = oid),
    'job=' || coalesce((select status from public.svc_jobs where id = jid),'-')
      || ' order=' || coalesce((select status from public.svc_orders where id = oid),'-'));

  -- S10 العمولة اتحسبت على المبلغ المحصّل
  select count(*), max(amount) into n, amt from public.svc_commissions where job_id = jid;
  insert into _t102(name, ok, detail) values ('S10 عمولة واحدة = المحصّل × ' || rate,
    n = 1 and amt = round(finalp * rate, 2),
    'count=' || n || ' amount=' || coalesce(amt::text,'-') || ' expected=' || round(finalp * rate, 2));

  -- S11 تأكيد تاني بيرفض
  begin
    r := public.svc_confirm_completion(oid);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t102(name, ok, detail) values ('S11 تأكيد الإتمام مرتين مرفوض',
    err <> 'NO_ERROR', err);

  -- S12 مفيش عمولة مكررة بعد المحاولة التانية
  insert into _t102(name, ok, detail) values ('S12 مفيش عمولة مكررة',
    (select count(*) from public.svc_commissions where job_id = jid) = 1,
    'commissions=' || (select count(*) from public.svc_commissions where job_id = jid));

  -- S13 الإيصال مش بيتكرر
  select receipt_no into rno from public.svc_receipts where order_id = oid;
  perform public.svc_issue_receipt(oid);
  select receipt_no into rno2 from public.svc_receipts where order_id = oid;
  insert into _t102(name, ok, detail) values ('S13 إيصال واحد بس للطلب',
    (select count(*) from public.svc_receipts where order_id = oid) = 1 and rno = rno2,
    'receipts=' || (select count(*) from public.svc_receipts where order_id = oid) || ' no=' || coalesce(rno,'-'));

  -- S14 الشغلانة المقفولة مايتغيرش حالها
  begin
    r := public.svc_job_set_status(jid, 'cancelled');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t102(name, ok, detail) values ('S14 الشغلانة المقفولة مايتغيرش حالها',
    err like '%مقفولة%', err);
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, detail from _t102 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t102;
rollback;
