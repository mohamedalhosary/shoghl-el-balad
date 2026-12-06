-- acceptance_087.sql — 6 بنود قبول لمنع الأسعار في المحادثة
begin;
create temp table _t087(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  u uuid := '11111111-1111-1111-1111-111111111101';
  pu uuid; pid uuid; sid uuid; cid uuid; oid uuid; qid uuid;
  r jsonb; err text; n int; g text; mid uuid;
begin
  select id, category_id into sid, cid from public.svc_services where is_active limit 1;
  select id, user_id into pid, pu from public.svc_providers where user_id is not null limit 1;
  if sid is null or pid is null then
    insert into _t087(name, ok, detail) values ('كل البنود', null, 'SKIP: مفيش خدمة أو مزوّد');
    return;
  end if;

  -- S1 الفاحص نفسه
  g := public.svc_chat_price_guard('السعر 200 جنيه');
  insert into _t087(name, ok, detail) values ('S1a «السعر 200 جنيه» بيترفض', g is not null, coalesce(g,'null'));
  g := public.svc_chat_price_guard('هجيلك الساعة 5');
  insert into _t087(name, ok, detail) values ('S1b «هجيلك الساعة 5» بيعدي', g is null, coalesce(g,'null'));
  g := public.svc_chat_price_guard('المسافة 12 كيلو والشغل 3 ساعات');
  insert into _t087(name, ok, detail) values ('S1c المسافات والمواعيد بتعدي', g is null, coalesce(g,'null'));
  g := public.svc_chat_price_guard('يبقى 200 ج');
  insert into _t087(name, ok, detail) values ('S1d «200 ج» بيترفض', g is not null, coalesce(g,'null'));
  g := public.svc_chat_price_guard('التكلفة هتكون ٥٠٠');
  insert into _t087(name, ok, detail) values ('S1e رقم عربي + كلمة تكلفة بيترفض', g is not null, coalesce(g,'null'));

  -- بيانات: طلب + عرض سعر
  insert into public.svc_orders(code, resident_id, service_id, category_id, description, status, is_test)
  values ('ACC087-'||substr(replace(gen_random_uuid()::text,'-',''),1,6), u, sid, cid, 'اختبار 087', 'sent', true)
  returning id into oid;
  insert into public.svc_quotes(order_id, provider_id, price, eta_minutes, status)
  values (oid, pid, 300, 60, 'sent') returning id into qid;

  perform set_config('request.jwt.claims', json_build_object('sub', pu::text, 'role','authenticated')::text, true);

  -- S2 مزوّد يبعت سعر
  begin
    insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
    values (oid, pu, 'provider', 'السعر 200 جنيه', 'text');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t087(name, ok, detail) values ('S2 مزوّد يبعت سعر في المحادثة بيترفض', err like '%عرض سعر رسمي%', err);

  -- S3 مزوّد يبعت موعد
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (oid, pu, 'provider', 'هجيلك الساعة 5', 'text');
  insert into _t087(name, ok, detail) values ('S3 مزوّد يبعت موعد عادي بيعدي',
    exists (select 1 from public.svc_messages where order_id = oid and body = 'هجيلك الساعة 5'), 'ok');

  -- S4 عميل يكتب ميزانيته
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (oid, u, 'resident', 'ميزانيتي 300 جنيه', 'text');
  insert into _t087(name, ok, detail) values ('S4 العميل يكتب ميزانيته بيعدي',
    exists (select 1 from public.svc_messages where order_id = oid and body = 'ميزانيتي 300 جنيه'), 'ok');

  -- S5 عرض سعر رسمي جوه المحادثة
  perform set_config('request.jwt.claims', json_build_object('sub', pu::text, 'role','authenticated')::text, true);
  r := public.svc_chat_send_quote_message(oid, qid, 'الشغل النهارده');
  mid := (r->>'message_id')::uuid;
  insert into _t087(name, ok, detail) values ('S5 عرض السعر الرسمي بيتسجل كـkind=quote',
    (r->>'ok')::boolean and exists (select 1 from public.svc_messages
      where id = mid and kind = 'quote' and quote_id = qid and sender_role = 'provider'), left(r::text, 160));

  -- S6 قراءة الرسائل
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  r := public.svc_order_messages_mark_read(oid);
  select count(*) into n from public.svc_messages where order_id = oid and not is_read and sender_id <> u;
  insert into _t087(name, ok, detail) values ('S6 القراءة بتحدّث is_read لرسايل الطرف التاني بس',
    (r->>'ok')::boolean and n = 0 and (r->>'marked')::int >= 1, r::text);
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, detail from _t087 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t087;
rollback;
