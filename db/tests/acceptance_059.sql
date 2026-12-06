-- acceptance_059.sql — اختبار قبول للهجرة 059
-- يشغّل جوه transaction واحدة وينتهي بـ rollback، فمش بيسيب أي أثر على قاعدة البيانات الحقيقية.
-- الطريقة: psql -X -v ON_ERROR_STOP=1 -f acceptance_059.sql
--
-- النتيجة المطلوبة: كل السطور PASS

begin;

create temp table _t059(n serial, name text, ok boolean, detail text) on commit drop;

-- بيانات الجلسة: مدير عام
select set_config('request.jwt.claims',
  json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);

-- ============================================================
-- T1..T5 : مسار الإنشاء بقى يحترم is_hidden / is_active
-- ============================================================
do $$
declare r jsonb;
begin
  r := public.svc_admin_category_save(jsonb_build_object(
        'name','اختبار 059 أ','slug','_t059-a','status','active',
        'is_hidden',true,'is_active',false,'is_test',true));
  insert into _t059(name, ok, detail) values (
    'T1 insert: status=active + is_hidden=true + is_active=false',
    coalesce((r->>'is_hidden')::boolean,false) is true
      and coalesce((r->>'is_active')::boolean,true) is false
      and r->>'status' = 'active',
    r::text);
end $$;

do $$
declare r jsonb;
begin
  r := public.svc_admin_category_save(jsonb_build_object(
        'name','اختبار 059 ب','slug','_t059-b','status','hidden','is_test',true));
  insert into _t059(name, ok, detail) values (
    'T2 insert: status=hidden → is_hidden=true و is_active=true و status=coming_soon',
    coalesce((r->>'is_hidden')::boolean,false) is true
      and coalesce((r->>'is_active')::boolean,false) is true
      and r->>'status' = 'coming_soon',
    r::text);
end $$;

do $$
declare r jsonb;
begin
  r := public.svc_admin_category_save(jsonb_build_object(
        'name','اختبار 059 ج','slug','_t059-c','status','archived','is_test',true));
  insert into _t059(name, ok, detail) values (
    'T3 insert: status=archived → is_hidden=true و is_active=false',
    coalesce((r->>'is_hidden')::boolean,false) is true
      and coalesce((r->>'is_active')::boolean,true) is false,
    r::text);
end $$;

do $$
declare r jsonb;
begin
  r := public.svc_admin_category_save(jsonb_build_object(
        'name','اختبار 059 د','slug','_t059-d','status','active','is_active',false,'is_test',true));
  insert into _t059(name, ok, detail) values (
    'T4 insert: is_active=false لوحده → is_hidden=false و is_active=false',
    coalesce((r->>'is_hidden')::boolean,true) is false
      and coalesce((r->>'is_active')::boolean,true) is false,
    r::text);
end $$;

do $$
declare r jsonb;
begin
  r := public.svc_admin_category_save(jsonb_build_object(
        'name','اختبار 059 هـ','slug','_t059-e','is_test',true));
  insert into _t059(name, ok, detail) values (
    'T5 insert: من غير أي فلاج → الافتراضي is_hidden=false و is_active=true',
    coalesce((r->>'is_hidden')::boolean,true) is false
      and coalesce((r->>'is_active')::boolean,false) is true,
    r::text);
end $$;

-- ============================================================
-- T6 : مسار التعديل زي ما هو (regression)
-- ============================================================
do $$
declare r jsonb; cid uuid;
begin
  select id into cid from public.svc_categories where slug='_t059-a';
  r := public.svc_admin_category_save(jsonb_build_object('id',cid,'is_hidden',false,'is_active',true));
  insert into _t059(name, ok, detail) values (
    'T6 update: is_hidden=false و is_active=true بيتطبقوا',
    coalesce((r->>'is_hidden')::boolean,true) is false
      and coalesce((r->>'is_active')::boolean,false) is true,
    r::text);
end $$;

-- ============================================================
-- T7 / T8 : الحذف بيرفض الصفوف الحقيقية
-- ============================================================
do $$
declare cid uuid; caught boolean := false; msg text := '';
begin
  select id into cid from public.svc_categories where coalesce(is_test,false)=false limit 1;
  begin
    perform public.svc_admin_delete_test_row('category', cid, 'اختبار رفض');
  exception when others then
    caught := true; msg := sqlstate||' '||sqlerrm;
  end;
  insert into _t059(name, ok, detail) values (
    'T7 delete: قسم حقيقي (is_test=false) بيترفض',
    caught and msg like '%مش صف اختبار%', coalesce(nullif(msg,''),'مافيش استثناء'));
end $$;

do $$
declare sid uuid; caught boolean := false; msg text := '';
begin
  select id into sid from public.svc_services where coalesce(is_test,false)=false limit 1;
  begin
    perform public.svc_admin_delete_test_row('service', sid, 'اختبار رفض');
  exception when others then
    caught := true; msg := sqlstate||' '||sqlerrm;
  end;
  insert into _t059(name, ok, detail) values (
    'T8 delete: خدمة حقيقية (is_test=false) بتترفض',
    caught and msg like '%مش صف اختبار%', coalesce(nullif(msg,''),'مافيش استثناء'));
end $$;

-- ============================================================
-- T9 : حذف قسم اختبار فيه خدمة اختبار وصورة — كله بيتشال
-- ============================================================
do $$
declare cid uuid; sid uuid; r jsonb; n_aud int; n_obj int; img text;
begin
  r := public.svc_admin_category_save(jsonb_build_object(
        'name','اختبار 059 حذف','slug','_t059-del','status','active','is_test',true));
  cid := (r->>'id')::uuid;

  r := public.svc_admin_service_save(jsonb_build_object(
        'name','خدمة اختبار 059','slug','_t059-svc','category_id',cid,'is_test',true));
  sid := (r->>'id')::uuid;

  -- ملف صورة وهمي في الـbucket (صف في storage.objects بس، مفيش بايتات)
  insert into storage.objects(bucket_id, name, metadata)
  values ('svc-catalog-images', 'categories/_t059-del.png', jsonb_build_object('size', 1024));
  img := 'https://x.supabase.co/storage/v1/object/public/svc-catalog-images/categories/_t059-del.png';
  perform public.svc_admin_category_media_set(cid, 'image', img, 'اختبار 059');

  r := public.svc_admin_delete_test_row('category', cid, 'تنضيف اختبار 059');

  select count(*) into n_obj from storage.objects
   where bucket_id='svc-catalog-images' and name='categories/_t059-del.png';
  select count(*) into n_aud from public.svc_audit
   where action='test_row_delete' and entity='category' and entity_id=cid::text;

  insert into _t059(name, ok, detail) values (
    'T9 delete: قسم اختبار + خدمة اختبار + صورة — اتحذفوا كلهم',
    (r->>'ok')::boolean is true
      and (r#>>'{deleted,categories}')::int = 1
      and (r#>>'{deleted,services}')::int = 1
      and (r#>>'{deleted,storage_objects}')::int = 1
      and not exists (select 1 from public.svc_categories where id=cid)
      and not exists (select 1 from public.svc_services where id=sid)
      and n_obj = 0
      and n_aud = 1,
    r::text || ' | audit_rows=' || n_aud || ' | storage_left=' || n_obj);
end $$;

-- ============================================================
-- T10 / T11 : حالات خطأ
-- ============================================================
do $$
declare caught boolean := false; msg text := '';
begin
  begin
    perform public.svc_admin_delete_test_row('category', gen_random_uuid(), null);
  exception when others then
    caught := true; msg := sqlstate||' '||sqlerrm;
  end;
  insert into _t059(name, ok, detail) values (
    'T10 delete: معرّف مش موجود بيترفض',
    caught and msg like '%مش موجود%', coalesce(nullif(msg,''),'مافيش استثناء'));
end $$;

do $$
declare caught boolean := false; msg text := '';
begin
  begin
    perform public.svc_admin_delete_test_row('village', gen_random_uuid(), null);
  exception when others then
    caught := true; msg := sqlstate||' '||sqlerrm;
  end;
  insert into _t059(name, ok, detail) values (
    'T11 delete: نوع غير مدعوم بيترفض',
    caught and msg like '%category أو service%', coalesce(nullif(msg,''),'مافيش استثناء'));
end $$;

-- ============================================================
-- T12 : مستخدم عادي ممنوع
-- ============================================================
do $$
declare caught boolean := false; msg text := ''; cid uuid;
begin
  select id into cid from public.svc_categories where slug='_t059-b';
  perform set_config('request.jwt.claims',
    json_build_object('sub','9f4c1b0e-0000-4000-8000-000000001101','role','authenticated')::text, true);
  begin
    perform public.svc_admin_delete_test_row('category', cid, 'اختبار صلاحية');
  exception when others then
    caught := true; msg := sqlstate||' '||sqlerrm;
  end;
  perform set_config('request.jwt.claims',
    json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);
  insert into _t059(name, ok, detail) values (
    'T12 delete: مستخدم عادي بيترفض بصلاحية catalog.write',
    caught and (msg like '%catalog.write%' or msg like '%للإدارة بس%'),
    coalesce(nullif(msg,''),'مافيش استثناء'));
end $$;

-- ============================================================
-- T13 : الـgrant موجود للـauthenticated
-- ============================================================
do $$
begin
  insert into _t059(name, ok, detail) values (
    'T13 grant: authenticated عنده execute على svc_admin_delete_test_row',
    has_function_privilege('authenticated','public.svc_admin_delete_test_row(text,uuid,text)','execute'),
    'has_function_privilege');
end $$;

-- ============================================================
-- T14 : الكتالوج رجع لعدده الأصلي بعد الاختبارات
-- ============================================================
do $$
declare n_cat int; n_svc int;
begin
  select count(*) into n_cat from public.svc_categories where coalesce(is_test,false)=false;
  select count(*) into n_svc from public.svc_services   where coalesce(is_test,false)=false;
  insert into _t059(name, ok, detail) values (
    'T14 الأعداد الحقيقية ما اتغيرتش (160 قسم / 363 خدمة)',
    n_cat = 160 and n_svc = 363,
    'categories='||n_cat||' services='||n_svc);
end $$;

-- ============================================================
-- التقرير
-- ============================================================
\pset border 2
select n, case when ok then 'PASS' else 'FAIL' end as result, name, left(detail, 120) as detail
  from _t059 order by n;
select count(*) filter (where ok) as passed, count(*) filter (where not ok) as failed, count(*) as total from _t059;

rollback;
