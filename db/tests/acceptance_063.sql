-- acceptance_063.sql — جوه transaction واحدة، تنتهي بـ rollback
begin;
create temp table _t063(n serial, name text, ok boolean, detail text) on commit drop;
select set_config('request.jwt.claims',
  json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);

-- G1: svc_admin_jobs بيرجّع الشغلانة التجريبية لما hide_test_data = false
do $$
declare r jsonb; n int; has boolean;
begin
  perform public.svc_admin_settings_patch(jsonb_build_object('hide_test_data', false), 'اختبار 063');
  r := public.svc_admin_jobs('all', 200, 0);
  n := jsonb_array_length(r);
  has := exists (select 1 from jsonb_array_elements(r) e where e->>'id' = '47750493-3c1c-4c23-ad9e-0bbaf13db331');
  insert into _t063(name, ok, detail) values ('G1 jobs(all) بيشمل TEST-JOB-062 لما الإخفاء مقفول', has, 'rows='||n||' has_test='||has);
end $$;

-- G2: فلتر in_progress بيرجّع الشغلانة الجارية (بنعمل شغلانة جارية مؤقتة جوه الـtransaction)
do $$
declare r jsonb; nid uuid := gen_random_uuid(); noid uuid := gen_random_uuid();
begin
  insert into public.svc_orders(id, code, resident_id, service_id, category_id, description, photos, address_text, lat, lng, mode, status, estimate_max, response_deadline, is_test)
  select noid, '_T063-ORDER', '11111111-1111-1111-1111-111111111101', s.id, s.category_id, 'اختبار', '[]'::jsonb, 'عنوان', 30.1, 31.1, 'quotes', 'started', 300, now()+interval '1 day', true
    from public.svc_services s where not s.is_test limit 1;
  insert into public.svc_jobs(id, code, order_id, resident_id, provider_id, service_id, agreed_price, status, is_test)
  select nid, '_T063-JOB', noid, '11111111-1111-1111-1111-111111111101', p.id, s.id, 300, 'in_progress', true
    from public.svc_providers p, public.svc_services s where p.is_test and not s.is_test limit 1;
  r := public.svc_admin_jobs('in_progress', 200, 0);
  insert into _t063(name, ok, detail) values ('G2 jobs(in_progress) بيرجّع الشغلانات الجارية',
    jsonb_array_length(r) >= 1 and exists (select 1 from jsonb_array_elements(r) e where e->>'id'=nid::text),
    'rows='||jsonb_array_length(r)||' temp='||nid);
end $$;

-- G3: لما hide_test_data = true الشغلانة التجريبية بتختفي
do $$
declare r jsonb; has boolean;
begin
  perform public.svc_admin_settings_patch(jsonb_build_object('hide_test_data', true), 'اختبار 063');
  r := public.svc_admin_jobs('all', 200, 0);
  has := exists (select 1 from jsonb_array_elements(r) e where e->>'id'='47750493-3c1c-4c23-ad9e-0bbaf13db331');
  insert into _t063(name, ok, detail) values ('G3 jobs بتحترم hide_test_data = true', not has, 'rows='||jsonb_array_length(r)||' has_test='||has);
  perform public.svc_admin_settings_patch(jsonb_build_object('hide_test_data', false), 'اختبار 063');
end $$;

-- G4: settings_patch بترفض المفاتيح غير المعروفة
do $$
declare err text;
begin
  begin
    perform public.svc_admin_settings_patch(jsonb_build_object('no_such_key', 1), 'اختبار 063');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t063(name, ok, detail) values ('G4 settings_patch بترفض المفتاح المجهول', err like '%غير معروفة%', err);
end $$;

-- G5: settings_patch بتحفظ بيانات التواصل
do $$
declare r jsonb;
begin
  r := public.svc_admin_settings_patch(jsonb_build_object('contact_email','support@shoghl.example',
        'contact_whatsapp','+201000000000','contact_address','القاهرة'), 'اختبار 063');
  insert into _t063(name, ok, detail) values ('G5 settings_patch بتحفظ بيانات التواصل',
    r->>'contact_email'='support@shoghl.example' and r->>'contact_whatsapp'='+201000000000' and r->>'contact_address'='القاهرة',
    concat_ws(' | ', r->>'contact_email', r->>'contact_whatsapp', r->>'contact_address'));
end $$;

-- G6: place_save بتولّد slug وبترجّع is_test
do $$
declare r jsonb; s text;
begin
  r := public.svc_admin_place_save(jsonb_build_object('level','area','governorate_id',
        (select id from public.svc_governorates limit 1), 'name_ar','قرية اختبار 063','is_test',true));
  s := r->>'slug';
  insert into _t063(name, ok, detail) values ('G6 place_save: slug مولّد + is_test في الرد',
    coalesce(s,'') <> '' and (r->>'is_test')::boolean = true,
    'slug='||coalesce(s,'null')||' is_test='||coalesce(r->>'is_test','null'));
end $$;

-- G7: job_listing_save إنشاء + تدقيق قبل/بعد
do $$
declare r jsonb; lid uuid; a int;
begin
  r := public.svc_admin_job_listing_save(jsonb_build_object('title','فرصة اختبار 063','employer','ورشة اختبار',
        'contact','01000000000','description','وصف','status','published','is_test',true,'reason','اختبار 063'));
  lid := (r->>'id')::uuid;
  perform public.svc_admin_job_listing_save(jsonb_build_object('id',lid,'status','closed','reason','اختبار 063'));
  select count(*) into a from public.svc_audit where action='job_listing_save' and entity_id=lid::text;
  insert into _t063(name, ok, detail) values ('G7 job_listing_save: إنشاء + تحديث + سجلين تدقيق',
    r->>'id' is not null and a >= 2, 'id='||coalesce(r->>'id','null')||' audit='||a);
end $$;

-- G8: بلاغ من حساب is_test بيتعلّم is_test
do $$
declare uid uuid; r jsonb;
begin
  select p.user_id into uid from public.svc_providers p where p.id='f1617e68-ff20-4355-8f08-9a8adf9546bc' and p.user_id is not null;
  if uid is null then select user_id into uid from public.svc_profiles where user_id is not null limit 1; end if;
  update public.svc_profiles set is_test = true where user_id = uid;
  perform set_config('request.jwt.claims', json_build_object('sub',uid,'role','authenticated')::text, true);
  r := public.svc_report_content('provider','5bd0fa41-3134-4dd0-9da6-7aeb06c73a1d','wrong_info','اختبار 063');
  insert into _t063(name, ok, detail) values ('G8 بلاغ من حساب تجريبي بيتعلّم is_test', (r->>'is_test')::boolean = true, 'is_test='||coalesce(r->>'is_test','null'));
end $$;

select n, case when ok then 'PASS' else 'FAIL' end as result, name, detail from _t063 order by n;
select count(*) filter (where ok) as passed, count(*) as total from _t063;
rollback;
