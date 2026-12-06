-- acceptance_062.sql — جوه transaction واحدة، تنتهي بـ rollback
begin;
create temp table _t062(n serial, name text, ok boolean, detail text) on commit drop;
select set_config('request.jwt.claims',
  json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);

do $$
begin
  insert into _t062(name, ok, detail) values ('F1 svc_audit_canonical: الأسماء القصيرة بتتحول لاسم الجدول',
    public.svc_audit_canonical('order')='svc_orders'
    and public.svc_audit_canonical('job')='svc_jobs'
    and public.svc_audit_canonical('svc_orders')='svc_orders'
    and public.svc_audit_canonical('settings')='svc_settings'
    and public.svc_audit_canonical('dispute')='svc_disputes',
    concat_ws(',', public.svc_audit_canonical('order'), public.svc_audit_canonical('job'), public.svc_audit_canonical('settings')));
end $$;

-- F2: svc_audit_write بيخزّن الاسم الموحّد
do $$
declare m jsonb;
begin
  perform public.svc_audit_write('_t062_probe','order',gen_random_uuid()::text,null,jsonb_build_object('x',1),'اختبار');
  select meta into m from public.svc_audit where action='_t062_probe' order by id desc limit 1;
  insert into _t062(name, ok, detail) values ('F2 svc_audit_write بيخزّن entity = svc_orders',
    exists (select 1 from public.svc_audit where action='_t062_probe' and entity='svc_orders'), coalesce(m::text,'null'));
end $$;

-- F3: الفلترة بالاسمين بترجع نفس النتيجة
do $$
declare a jsonb; b jsonb;
begin
  a := public.svc_admin_audit_list('order', null, null, null, 5, 0);
  b := public.svc_admin_audit_list('svc_orders', null, null, null, 5, 0);
  insert into _t062(name, ok, detail) values ('F3 audit_list: order و svc_orders نفس النتيجة',
    (a->>'total')::int = (b->>'total')::int and (a->>'total')::int > 0,
    'short='||(a->>'total')||' full='||(b->>'total'));
end $$;

-- F4: الصفوف بتطلع بالاسم الموحّد + الاسم الأصلي
do $$
declare r jsonb;
begin
  r := public.svc_admin_audit_list('svc_categories', null, null, null, 3, 0);
  insert into _t062(name, ok, detail) values ('F4 audit_list: entity موحّد و entity_raw محفوظ',
    (r#>>'{rows,0,entity}') = 'svc_categories' and (r#>>'{rows,0,entity_raw}') is not null,
    coalesce(r#>>'{rows,0,entity}','null')||' / '||coalesce(r#>>'{rows,0,entity_raw}','null'));
end $$;

-- F5/F12: provider_review — before/after + مفيش تسجيل مزدوج
do $$
declare pv uuid := 'f1617e68-ff20-4355-8f08-9a8adf9546bc'; m jsonb; n_intent int; n_trig int;
begin
  perform public.svc_admin_provider_review(pv, false, 'رفض اختبار 062', 'سبب 062');
  select meta into m from public.svc_audit where action='provider_reject' and entity_id=pv::text order by id desc limit 1;
  select count(*) into n_intent from public.svc_audit where action='provider_reject' and entity_id=pv::text;
  select count(*) into n_trig from public.svc_audit where action='update:svc_providers' and entity_id=pv::text;
  insert into _t062(name, ok, detail) values ('F5 provider_review: before/after في صف القصد',
    m ? 'before' and m ? 'after' and (m#>>'{after,verification_status}')='rejected' and (m->>'reason')='سبب 062',
    coalesce(m::text,'null'));
  insert into _t062(name, ok, detail) values ('F12 مفيش تسجيل مزدوج: صف قصد + صف trigger مختلفين',
    n_intent >= 1 and n_trig >= 1 and (select count(*) from public.svc_audit
        where entity_id=pv::text and action in ('provider_reject','update:svc_providers')
        group by action, entity_id, meta having count(*) > 1) is null,
    'intent='||n_intent||' trigger='||n_trig);
end $$;

-- F6: doc_review
do $$
declare did uuid; m jsonb;
begin
  insert into public.svc_provider_docs(provider_id, kind, file_path, status)
  values ('f1617e68-ff20-4355-8f08-9a8adf9546bc','medical_license','_t062/doc.pdf','pending')
  returning id into did;
  perform public.svc_admin_doc_review(did, true, 'قبول اختبار', 'سبب 062');
  select meta into m from public.svc_audit where action='provider_doc_approve' and entity_id=did::text order by id desc limit 1;
  insert into _t062(name, ok, detail) values ('F6 doc_review: before/after',
    m ? 'before' and m ? 'after' and (m#>>'{after,status}')='approved', coalesce(m::text,'null'));
end $$;

-- F7/F8/F9: النزاعات
do $$
declare oid uuid := gen_random_uuid(); jid uuid := gen_random_uuid();
        rid uuid := '11111111-1111-1111-1111-111111111101'; pv uuid; svc uuid; cat uuid;
        d jsonb; did uuid; m jsonb;
begin
  select id into pv from public.svc_providers limit 1;
  select id, category_id into svc, cat from public.svc_services where not is_test limit 1;
  insert into public.svc_orders(id, code, resident_id, service_id, category_id, description, photos,
         address_text, lat, lng, mode, status, estimate_max, response_deadline, is_test)
  values (oid, 'TEST-062-D-'||substr(oid::text,1,6), rid, svc, cat, 'طلب نزاع 062', '[]'::jsonb,
          'عنوان', 30.1, 31.1, 'quotes', 'started', 300, now()+interval '1 day', true);
  insert into public.svc_jobs(id, code, order_id, resident_id, provider_id, service_id, agreed_price, status, is_test)
  values (jid, 'TEST-062-DJ-'||substr(jid::text,1,6), oid, rid, pv, svc, 300, 'in_progress', true);

  perform set_config('request.jwt.claims', json_build_object('sub',rid,'role','authenticated')::text, true);
  d := public.svc_open_dispute(oid, 'سبب نزاع 062');
  did := (d->>'id')::uuid;
  select meta into m from public.svc_audit where action='dispute_open' and entity_id=did::text order by id desc limit 1;
  insert into _t062(name, ok, detail) values ('F8 open_dispute: after + entity موحّد',
    m ? 'after' and exists (select 1 from public.svc_audit where action='dispute_open' and entity='svc_disputes' and entity_id=did::text),
    coalesce(m::text,'null'));

  perform public.svc_dispute_attach_evidence(did, jsonb_build_array('_t062/evidence.jpg'));
  select meta into m from public.svc_audit where action='dispute_evidence' and entity_id=did::text order by id desc limit 1;
  insert into _t062(name, ok, detail) values ('F9 dispute_attach_evidence: before/after',
    m ? 'before' and m ? 'after', coalesce(m::text,'null'));

  perform set_config('request.jwt.claims', json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);
  perform public.svc_admin_dispute_resolve(did, 'resolved_reject', 'قرار اختبار 062', 'سبب 062');
  select meta into m from public.svc_audit where action='dispute_resolve' and entity_id=did::text order by id desc limit 1;
  insert into _t062(name, ok, detail) values ('F7 dispute_resolve: before/after',
    m ? 'before' and m ? 'after' and (m#>>'{after,status}')='resolved_reject', coalesce(m::text,'null'));
end $$;

-- F10/F11: الإعدادات
do $$
declare m jsonb;
begin
  perform public.svc_admin_settings_set(jsonb_build_object('provider_response_min', 45), 'سبب 062');
  select meta into m from public.svc_audit where action='settings_update' order by id desc limit 1;
  insert into _t062(name, ok, detail) values ('F10 settings_set: before/after',
    m ? 'before' and m ? 'after' and (m#>>'{after,provider_response_min}')='45', coalesce(m::text,'null'));

  perform public.svc_admin_set_test_mode(false, 'سبب 062');
  select meta into m from public.svc_audit where action='test_mode' order by id desc limit 1;
  insert into _t062(name, ok, detail) values ('F11 set_test_mode: before/after',
    m ? 'before' and m ? 'after', coalesce(m::text,'null'));
end $$;

\pset border 2
select n, case when ok then 'PASS' else 'FAIL' end result, name, left(detail,90) detail from _t062 order by n;
select count(*) filter (where ok) passed, count(*) filter (where not ok) failed, count(*) total from _t062;
rollback;
