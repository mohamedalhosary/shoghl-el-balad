-- acceptance_104.sql — بند ١٦: التقييمات الأساسية
-- بيتنفّذ في ترانزاكشن و rollback: مفيش أي كتابة دائمة.
begin;
create temp table _t104(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  u  uuid := '11111111-1111-1111-1111-111111111101';
  sid uuid; vid uuid; p1 uuid; u1 uuid;
  minamt numeric; price numeric;
  o jsonb; oidA uuid; oidB uuid; q jsonb; qa uuid; r jsonb;
  jid uuid; rid uuid; err text;
  cnt_before int; avg_before numeric; cnt_after int; avg_after numeric;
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
    insert into _t104(name, ok, detail) values ('كل البنود', null, 'SKIP: ناقص خدمة/قرية مفتوحة/مزوّد معتمد');
    return;
  end if;
  price := minamt + 100;
  select rating_count, rating_avg into cnt_before, avg_before from public.svc_providers where id = p1;

  -- التجهيز: طلب A يتقفل كامل، وطلب B يفضل مفتوح
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  o := public.svc_create_order(sid, 'اختبار قبول 104: تقييم', vid, null, null, null, null, array[p1]);
  oidA := (o->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  q := public.svc_submit_quote(oidA, price, 'عرض 104');
  qa := (q->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  r := public.svc_accept_quote(qa);
  select id into jid from public.svc_jobs where order_id = oidA;
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  perform public.svc_job_set_status(jid, 'in_progress');
  perform public.svc_job_set_status(jid, 'provider_done');
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  r := public.svc_confirm_completion(oidA);

  o := public.svc_create_order(sid, 'اختبار قبول 104: طلب مفتوح', vid, null, null, null, null, array[p1]);
  oidB := (o->>'id')::uuid;

  insert into _t104(name, ok, detail) values ('S0 التجهيز: طلب مكتمل + طلب مفتوح',
    oidA is not null and oidB is not null
      and (select status from public.svc_orders where id = oidA) = 'completed'
      and (select status from public.svc_orders where id = oidB) = 'sent',
    'A=' || coalesce((select status from public.svc_orders where id = oidA),'-')
      || ' B=' || coalesce((select status from public.svc_orders where id = oidB),'-'));
  if oidA is null then
    insert into _t104(name, ok, detail) values ('باقي البنود', null, 'SKIP: التجهيز مكمّلش');
    return;
  end if;

  -- S1 تقييم ٥ نجوم
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_submit_review(oidA, 5, array['سريع','محترم'], 'شغل نضيف');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  if r is not null then rid := (r->>'id')::uuid; end if;
  select rating_count, rating_avg into cnt_after, avg_after from public.svc_providers where id = p1;
  insert into _t104(name, ok, detail) values ('S1 تقييم ٥ نجوم بيتسجل والتجميع بيتحدث',
    err = 'NO_ERROR' and rid is not null and (r->>'stars')::int = 5
      and cnt_after = coalesce(cnt_before,0) + 1,
    coalesce(err, 'review=' || coalesce(rid::text,'-') || ' count ' || coalesce(cnt_before,0) || '→' || coalesce(cnt_after,0)
      || ' avg=' || coalesce(avg_after::text,'-')));

  -- S2 تقييم مرتين مرفوض
  begin
    r := public.svc_submit_review(oidA, 4);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t104(name, ok, detail) values ('S2 تقييم نفس الطلب مرتين مرفوض',
    err like '%قيّمت الطلب ده قبل كده%', err);

  -- S3 نجوم خارج النطاق
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_submit_review(oidB, 6);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t104(name, ok, detail) values ('S3 نجوم خارج 1..5 مرفوضة برسالة النطاق',
    err like '%التقييم من ١ لـ٥%', err);

  -- S4 التقييم قبل الإتمام مرفوض
  begin
    r := public.svc_submit_review(oidB, 5);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t104(name, ok, detail) values ('S4 تقييم طلب لسه ماخلصش مرفوض',
    err like '%التقييم بعد إتمام الطلب%', err);

  -- S5 المزوّد مايقيّمش
  perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
  begin
    r := public.svc_submit_review(oidA, 5);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t104(name, ok, detail) values ('S5 المزوّد مايقدرش يقيّم الطلب',
    err like '%مالكش صلاحية%', err);

  -- S6 رد المزوّد على التقييم
  begin
    r := public.svc_provider_reply_review(rid, 'شكرًا يا فندم، نورتنا.');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  insert into _t104(name, ok, detail) values ('S6 المزوّد يرد على التقييم',
    err = 'NO_ERROR' and (select provider_reply from public.svc_reviews where id = rid) is not null,
    coalesce(err, 'reply=' || coalesce((select provider_reply from public.svc_reviews where id = rid),'-')));

  -- S7 التقييم المخفي مايدخلش في المتوسط
  begin
    update public.svc_reviews set is_hidden = true where id = rid;
    err := 'NO_ERROR';
  exception when others then err := sqlerrm; end;
  select rating_count into cnt_after from public.svc_providers where id = p1;
  insert into _t104(name, ok, detail) values ('S7 التقييم المخفي بيتشال من المتوسط',
    err = 'NO_ERROR' and cnt_after = coalesce(cnt_before,0),
    coalesce(err, 'count=' || coalesce(cnt_after,0) || ' (قبل=' || coalesce(cnt_before,0) || ')'));
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, detail from _t104 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t104;
rollback;
