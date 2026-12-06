-- acceptance_061.sql — جوه transaction واحدة، تنتهي بـ rollback
begin;
create temp table _t061(n serial, name text, ok boolean, detail text) on commit drop;
select set_config('request.jwt.claims',
  json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);

do $$
declare r jsonb; fid uuid; m jsonb; cid uuid;
begin
  select id into cid from public.svc_categories where not is_test limit 1;
  r := public.svc_admin_field_save(jsonb_build_object('category_id',cid,'code','_t061_f','label','حقل اختبار','field_type','text'),'إضافة');
  fid := (r->>'id')::uuid;
  r := public.svc_admin_field_save(jsonb_build_object('id',fid,'label','حقل اختبار معدّل'),'تعديل');
  select meta into m from public.svc_audit where action='field_save' and entity_id=fid::text order by id desc limit 1;
  insert into _t061(name, ok, detail) values ('E1 field_save: before/after + reason',
    m ? 'before' and m ? 'after' and (m#>>'{before,label_ar}')='حقل اختبار' and (m#>>'{after,label_ar}')='حقل اختبار معدّل'
    and (m->>'reason')='تعديل', coalesce(m::text,'null'));
end $$;

do $$
declare fid uuid; m jsonb;
begin
  select id into fid from public.svc_category_fields order by created_at desc limit 1;
  perform public.svc_admin_field_delete(fid,'إخفاء اختبار');
  select meta into m from public.svc_audit where action='field_delete' and entity_id=fid::text order by id desc limit 1;
  insert into _t061(name, ok, detail) values ('E2 field_delete: before/after',
    m ? 'before' and m ? 'after' and (m#>>'{after,is_active}')='false', coalesce(m::text,'null'));
end $$;

do $$
declare r jsonb; sid uuid; m jsonb; svc uuid;
begin
  select id into svc from public.svc_services where not is_test limit 1;
  r := public.svc_admin_specialization_save(jsonb_build_object('service_id',svc,'slug','_t061_sp','name','تخصص اختبار'),'إضافة');
  sid := (r->>'id')::uuid;
  r := public.svc_admin_specialization_save(jsonb_build_object('id',sid,'name','تخصص معدّل'),'تعديل');
  select meta into m from public.svc_audit where action='specialization_save' and entity_id=sid::text order by id desc limit 1;
  insert into _t061(name, ok, detail) values ('E3 specialization_save: before/after',
    m ? 'before' and m ? 'after' and (m#>>'{after,name_ar}')='تخصص معدّل', coalesce(m::text,'null'));
end $$;

do $$
declare m jsonb; svc uuid; vil uuid;
begin
  select id into svc from public.svc_services where not is_test limit 1;
  select id into vil from public.svc_villages limit 1;
  perform public.svc_admin_service_area_set(svc, vil, 'available', 'ملاحظة', 'تغطية');
  perform public.svc_admin_service_area_set(svc, vil, 'no_provider', 'ملاحظة 2', 'تغيير');
  select meta into m from public.svc_audit where action='service_area_set' and entity_id=svc::text order by id desc limit 1;
  insert into _t061(name, ok, detail) values ('E4 service_area_set: before/after',
    m ? 'before' and m ? 'after' and (m#>>'{after,state}')='no_provider' and (m#>>'{before,state}')='available',
    coalesce(m::text,'null'));
end $$;

do $$
declare m jsonb; pv uuid; sp uuid;
begin
  select id into pv from public.svc_providers limit 1;
  select id into sp from public.svc_specializations limit 1;
  if sp is null then
    insert into _t061(name, ok, detail) values ('E5 SKIP: مفيش تخصصات', true, 'skip');
  else
    perform public.svc_admin_provider_specializations(pv, array[sp], 'تعيين');
    select meta into m from public.svc_audit where action='provider_specializations' and entity_id=pv::text order by id desc limit 1;
    insert into _t061(name, ok, detail) values ('E5 provider_specializations: before/after',
      m ? 'before' and m ? 'after' and (m#>>'{after,count}')='1', coalesce(m::text,'null'));
  end if;
end $$;

do $$
declare r jsonb; m jsonb;
begin
  r := public.svc_admin_notify(jsonb_build_object('user_ids', jsonb_build_array('11111111-1111-1111-1111-111111111111')),
        'عنوان اختبار','نص اختبار','سبب اختبار');
  select meta into m from public.svc_audit where action='notify_send' order by id desc limit 1;
  insert into _t061(name, ok, detail) values ('E6 notify: after فيه عدد المرسل',
    m ? 'after' and (m#>>'{after,sent}') is not null and (m->>'reason')='سبب اختبار', coalesce(m::text,'null'));
end $$;

do $$
declare r jsonb; m jsonb; pv uuid;
begin
  select id into pv from public.svc_providers limit 1;
  r := public.svc_admin_points(pv, 5, 'ملاحظة نقاط', 'سبب نقاط');
  select meta into m from public.svc_audit where action='points_manual' and entity_id=pv::text order by id desc limit 1;
  insert into _t061(name, ok, detail) values ('E7 points: before/after',
    m ? 'before' and m ? 'after', coalesce(m::text,'null'));
end $$;

do $$
declare pv uuid; pu uuid; r jsonb; ok1 boolean := false; ok2 boolean := false;
begin
  select id, user_id into pv, pu from public.svc_providers
   where coalesce(verification_status,'') <> 'approved' limit 1;
  if pv is null then select id, user_id into pv, pu from public.svc_providers limit 1; end if;
  if pv is null then
    insert into _t061(name, ok, detail) values ('E8 SKIP: مفيش مزوّدين', true, 'skip');
  else
    perform set_config('request.jwt.claims', json_build_object('sub',pu,'role','authenticated')::text, true);
    begin r := public.svc_provider_detail(pv); ok1 := (r->'provider'->>'id') = pv::text; exception when others then ok1 := false; end;
    perform set_config('request.jwt.claims', json_build_object('sub','11111111-1111-1111-1111-111111111111','role','authenticated')::text, true);
    begin perform public.svc_provider_detail(pv); ok2 := false; exception when others then ok2 := true; end;
    perform set_config('request.jwt.claims', json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);
    insert into _t061(name, ok, detail) values ('E8 provider_detail: صاحب الحساب بيشوف صفه، والغريب بيترفض',
      ok1 and ok2, 'self='||ok1||' stranger_blocked='||ok2);
  end if;
end $$;

do $$
declare r jsonb; m jsonb; bu timestamptz;
begin
  r := public.svc_admin_user_set_test('11111111-1111-1111-1111-111111111111', true, 'مستخدم اختبار');
  select banned_until into bu from auth.users where id='11111111-1111-1111-1111-111111111111';
  select meta into m from public.svc_audit where action='user_set_test' order by id desc limit 1;
  insert into _t061(name, ok, detail) values ('E9 user_set_test: is_test + is_blocked + banned_until',
    (r->>'is_test')::boolean is true and (r->>'is_blocked')::boolean is true
      and bu is not null and m ? 'before' and m ? 'after', r::text);
end $$;

do $$
declare r jsonb; bu timestamptz;
begin
  r := public.svc_admin_user_set('22222222-2222-2222-2222-222222222222', true, null, null, 'اختبار', 'تعطيل');
  select banned_until into bu from auth.users where id='22222222-2222-2222-2222-222222222222';
  insert into _t061(name, ok, detail) values ('E10 svc_admin_user_set: التعطيل بيحط banned_until',
    (r->>'is_blocked')::boolean is true and bu is not null, 'banned_until='||coalesce(bu::text,'null'));
end $$;

do $$
declare oid uuid := gen_random_uuid(); jid uuid := gen_random_uuid();
        rid uuid := '11111111-1111-1111-1111-111111111111'; pv uuid; svc uuid; cat uuid;
        r jsonb; m jsonb; ev int; ost text; okall boolean;
begin
  select id into pv from public.svc_providers limit 1;
  select id, category_id into svc, cat from public.svc_services where not is_test limit 1;
  insert into public.svc_orders(id, code, resident_id, service_id, category_id, description, photos,
         address_text, lat, lng, mode, status, estimate_max, response_deadline, is_test)
  values (oid, 'TEST-061-'||substr(oid::text,1,8), rid, svc, cat, 'طلب اختبار 061', '[]'::jsonb,
          'عنوان اختبار', 30.1, 31.1, 'quotes', 'started', 300, now()+interval '1 day', true);
  insert into public.svc_jobs(id, code, order_id, resident_id, provider_id, service_id, agreed_price, status, is_test)
  values (jid, 'TESTJ-061-'||substr(jid::text,1,8), oid, rid, pv, svc, 300, 'in_progress', true);
  insert into public.svc_disputes(order_id, opened_by, reason, status, job_id, is_test)
  values (oid, rid, 'نزاع اختبار 061', 'open', jid, true);

  r := public.svc_admin_job_intervene(jid, 'cancel', 'إلغاء إداري مع نزاع مفتوح');

  select count(*) into ev from public.svc_job_events where job_id=jid and status='cancelled' and actor='admin';
  select status into ost from public.svc_orders where id=oid;
  select meta into m from public.svc_audit where action='admin_job_intervene' and entity_id=jid::text order by id desc limit 1;

  okall := exists (select 1 from public.svc_jobs where id=jid and status='cancelled' and cancelled_by='admin')
           and ev = 1 and ost = 'cancelled' and m ? 'before' and m ? 'after'
           and (m#>>'{before,status}')='in_progress' and (m#>>'{after,status}')='cancelled'
           and (m->>'reason')='إلغاء إداري مع نزاع مفتوح';
  insert into _t061(name, ok, detail) values ('E11 job_intervene: نزاع مفتوح + إلغاء أدمن + event + حالة الطلب + تدقيق',
    okall, 'events='||ev||' order_status='||coalesce(ost,'null')||' job='||coalesce(r->>'status','?'));
end $$;

\pset border 2
select n, case when ok then 'PASS' else 'FAIL' end result, name, left(detail,100) detail from _t061 order by n;
select count(*) filter (where ok) passed, count(*) filter (where not ok) failed, count(*) total from _t061;
rollback;
