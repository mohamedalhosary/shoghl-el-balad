-- acceptance_060.sql — كل الاختبارات جوه transaction واحدة وتنتهي بـ rollback
begin;
create temp table _t060(n serial, name text, ok boolean, detail text) on commit drop;
select set_config('request.jwt.claims',
  json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);

-- C1/C2: خدمة جديدة — is_active
do $$
declare r jsonb; cid uuid;
begin
  select id into cid from public.svc_categories where not is_test limit 1;
  r := public.svc_admin_service_save(jsonb_build_object('name','اختبار 060 أ','slug','_t060-a','category_id',cid,'is_active',false,'is_test',true));
  insert into _t060(name, ok, detail) values ('C1 خدمة جديدة بـis_active=false بتتخزن false',
    coalesce((r->>'is_active')::boolean,true) is false, r::text);
  r := public.svc_admin_service_save(jsonb_build_object('name','اختبار 060 ب','slug','_t060-b','category_id',cid,'is_test',true));
  insert into _t060(name, ok, detail) values ('C2 خدمة جديدة من غير is_active → true',
    coalesce((r->>'is_active')::boolean,false) is true, r::text);
end $$;

-- C3: category_save بيسجّل before/after
do $$
declare r jsonb; cid uuid; m jsonb;
begin
  r := public.svc_admin_category_save(jsonb_build_object('name','اختبار 060 قسم','slug','_t060-c','status','active','is_test',true));
  cid := (r->>'id')::uuid;
  r := public.svc_admin_category_save(jsonb_build_object('id',cid,'name','اختبار 060 قسم معدّل'), 'سبب اختبار');
  select meta into m from public.svc_audit where action='category_save' and entity_id=cid::text order by id desc limit 1;
  insert into _t060(name, ok, detail) values ('C3 category_save بيسجّل before/after + reason',
    m ? 'before' and m ? 'after' and (m->>'reason') = 'سبب اختبار'
      and (m#>>'{before,name_ar}') = 'اختبار 060 قسم'
      and (m#>>'{after,name_ar}') = 'اختبار 060 قسم معدّل', coalesce(m::text,'null'));
end $$;

-- C4: is_test في مستند مطلوب
do $$
declare r jsonb; sid uuid;
begin
  select id into sid from public.svc_services where not is_test limit 1;
  r := public.svc_admin_service_requirement_save(jsonb_build_object('service_id',sid,'doc_kind','_t060_doc','is_test',true), 'اختبار');
  insert into _t060(name, ok, detail) values ('C4 service_requirement_save بيقبل is_test=true',
    coalesce((r->>'is_test')::boolean,false) is true, r::text);
end $$;

-- C5/C6: is_test + kind=neighborhood في الأماكن
do $$
declare r jsonb; gid uuid; aid uuid;
begin
  select id into gid from public.svc_governorates limit 1;
  r := public.svc_admin_place_save(jsonb_build_object('level','area','governorate_id',gid,'kind','neighborhood',
        'slug','_t060-hay','name_ar','اختبار حي','is_test',true));
  aid := (r->>'id')::uuid;
  insert into _t060(name, ok, detail) values ('C5 place_save: kind=neighborhood + is_test=true',
    exists (select 1 from public.svc_areas where id=aid and kind='neighborhood' and is_test),
    r::text);
  r := public.svc_admin_place_save(jsonb_build_object('level','village','area_id',aid,'slug','_t060-v','name_ar','اختبار قرية','is_test',true));
  insert into _t060(name, ok, detail) values ('C6 place_save: قرية is_test=true',
    exists (select 1 from public.svc_villages where id=(r->>'id')::uuid and is_test), r::text);
end $$;

-- C7: تدخّل على طلب — إلغاء
do $$
declare r jsonb; oid uuid; sid uuid; vid uuid; m jsonb;
begin
  select id into sid from public.svc_services where is_active and not is_test limit 1;
  select id into vid from public.svc_villages where is_active limit 1;
  perform set_config('request.jwt.claims', json_build_object('sub','11111111-1111-1111-1111-111111111111','role','authenticated')::text, true);
  r := public.svc_create_order(sid, 'طلب اختبار 060', vid, 'عنوان اختبار', 30.1, 31.1, null, null, 300, 'quotes', null);
  oid := (r->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);
  r := public.svc_admin_order_intervene(oid, 'cancel', 'إلغاء إداري للاختبار');
  select meta into m from public.svc_audit where action='admin_order_intervene' and entity_id=oid::text order by id desc limit 1;
  insert into _t060(name, ok, detail) values ('C7 order_intervene cancel: cancelled_by=admin + audit before/after',
    exists (select 1 from public.svc_orders where id=oid and status='cancelled' and cancelled_by='admin')
      and m ? 'before' and m ? 'after' and (m->>'reason')='إلغاء إداري للاختبار'
      and (m#>>'{after,status}')='cancelled', coalesce(m::text, r::text));
end $$;

-- C8/C9/C10: رفض
do $$
declare caught boolean := false; msg text := ''; oid uuid; sid uuid; vid uuid; r jsonb;
begin
  select id into sid from public.svc_services where is_active and not is_test limit 1;
  select id into vid from public.svc_villages where is_active limit 1;
  perform set_config('request.jwt.claims', json_build_object('sub','11111111-1111-1111-1111-111111111111','role','authenticated')::text, true);
  r := public.svc_create_order(sid, 'طلب اختبار 060-2', vid, 'عنوان', 30.1, 31.1, null, null, 300, 'quotes', null);
  oid := (r->>'id')::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);
  begin perform public.svc_admin_order_intervene(oid, 'cancel', '   '); exception when others then caught:=true; msg:=sqlerrm; end;
  insert into _t060(name, ok, detail) values ('C8 order_intervene: سبب فاضي بيترفض', caught and msg like '%السبب إلزامي%', msg);
  caught:=false; msg:='';
  begin perform public.svc_admin_order_intervene(oid, 'force_complete', 'سبب'); exception when others then caught:=true; msg:=sqlerrm; end;
  insert into _t060(name, ok, detail) values ('C9 order_intervene: إجراء غير مسموح بيترفض', caught and msg like '%cancel أو expire%', msg);
  caught:=false; msg:='';
  perform public.svc_admin_order_intervene(oid, 'cancel', 'إلغاء أول');
  begin perform public.svc_admin_order_intervene(oid, 'cancel', 'إلغاء تاني'); exception when others then caught:=true; msg:=sqlerrm; end;
  insert into _t060(name, ok, detail) values ('C10 order_intervene: طلب مقفول بيترفض', caught and msg like '%مقفول%', msg);
end $$;

-- C11: مستخدم عادي ممنوع
do $$
declare caught boolean := false; msg text := ''; oid uuid;
begin
  select id into oid from public.svc_orders where status not in ('completed','cancelled','expired') limit 1;
  if oid is null then
    insert into _t060(name, ok, detail) values ('C11 SKIP: مفيش طلب مفتوح', true, 'skip');
  else
    perform set_config('request.jwt.claims', json_build_object('sub','11111111-1111-1111-1111-111111111111','role','authenticated')::text, true);
    begin perform public.svc_admin_order_intervene(oid, 'cancel', 'اختبار'); exception when others then caught:=true; msg:=sqlerrm; end;
    perform set_config('request.jwt.claims', json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);
    insert into _t060(name, ok, detail) values ('C11 order_intervene: مستخدم عادي بيترفض', caught and msg like '%orders.intervene%', msg);
  end if;
end $$;

-- C12/C13: تدخّل على شغلانة
do $$
declare caught boolean := false; msg text := ''; jid uuid; r jsonb;
begin
  select id into jid from public.svc_jobs where status not in ('completed','cancelled') limit 1;
  if jid is null then
    insert into _t060(name, ok, detail) values ('C12 SKIP: مفيش شغلانة مفتوحة', true, 'skip');
  else
    begin perform public.svc_admin_job_intervene(jid, 'cancel', ''); exception when others then caught:=true; msg:=sqlerrm; end;
    insert into _t060(name, ok, detail) values ('C12 job_intervene: سبب فاضي بيترفض', caught and msg like '%السبب إلزامي%', msg);
    r := public.svc_admin_job_intervene(jid, 'cancel', 'إلغاء إداري للاختبار');
    insert into _t060(name, ok, detail) values ('C13 job_intervene cancel: cancelled_by=admin',
      exists (select 1 from public.svc_jobs where id=jid and status='cancelled' and cancelled_by='admin'), r::text);
  end if;
  caught:=false; msg:='';
  begin perform public.svc_admin_job_intervene(gen_random_uuid(), 'cancel', 'سبب'); exception when others then caught:=true; msg:=sqlerrm; end;
  insert into _t060(name, ok, detail) values ('C14 job_intervene: شغلانة مش موجودة بتترفض', caught and msg like '%مش موجودة%', msg);
end $$;

-- C15/C16/C17: audit_list
do $$
declare r jsonb; n int;
begin
  r := public.svc_admin_audit_list('category', null, null, null, 5, 0);
  n := jsonb_array_length(r->'rows');
  insert into _t060(name, ok, detail) values ('C15 audit_list: فلتر entity + limit',
    (r->>'total')::int > 0 and n <= 5 and n > 0, 'total='||(r->>'total')||' rows='||n);
  r := public.svc_admin_audit_list(null, null, null, null, 3, 2);
  insert into _t060(name, ok, detail) values ('C16 audit_list: offset بيشتغل',
    (r->>'offset')::int = 2 and jsonb_array_length(r->'rows') <= 3, 'rows='||jsonb_array_length(r->'rows'));
  r := public.svc_admin_audit_list('order', null, null, null, 10, 0);
  insert into _t060(name, ok, detail) values ('C17 audit_list: صفوف التدخّل فيها before/after',
    (r->>'total')::int > 0 and (r#>>'{rows,0,before}') is not null and (r#>>'{rows,0,after}') is not null,
    'total='||(r->>'total'));
end $$;

do $$
declare caught boolean := false; msg text := '';
begin
  perform set_config('request.jwt.claims', json_build_object('sub','11111111-1111-1111-1111-111111111111','role','authenticated')::text, true);
  begin perform public.svc_admin_audit_list(null,null,null,null,5,0); exception when others then caught:=true; msg:=sqlerrm; end;
  perform set_config('request.jwt.claims', json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);
  insert into _t060(name, ok, detail) values ('C18 audit_list: مستخدم عادي بيترفض', caught and msg like '%audit.read%', msg);
end $$;

\pset border 2
select n, case when ok then 'PASS' else 'FAIL' end result, name, left(detail,110) detail from _t060 order by n;
select count(*) filter (where ok) passed, count(*) filter (where not ok) failed, count(*) total from _t060;
rollback;
