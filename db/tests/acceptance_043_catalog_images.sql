begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

insert into storage.objects (id, bucket_id, name, owner, metadata)
values (gen_random_uuid(), 'svc-catalog-images', 'categories/test-cat.webp',
        '6157f60b-d18c-48a3-b189-a3d737cdee5d', '{"size": 123456, "mimetype":"image/webp"}'::jsonb);
insert into storage.objects (id, bucket_id, name, owner, metadata)
values (gen_random_uuid(), 'svc-catalog-images', 'services/test-svc.png',
        '6157f60b-d18c-48a3-b189-a3d737cdee5d', '{"size": 654321, "mimetype":"image/png"}'::jsonb);

select set_config('request.jwt.claims', json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);

do $$
declare v_cat uuid; v_svc uuid; r jsonb; msg text;
begin
  select id into v_cat from public.svc_categories where slug='m01';
  select id into v_svc from public.svc_services limit 1;

  -- 1) ربط صورة بالقسم بمسار
  begin
    r := public.svc_admin_category_media_set(v_cat, 'image', 'categories/test-cat.webp', 'اختبار');
    perform pg_temp.chk('01 category image by path', (r->>'ok')::boolean and (select image_url from public.svc_categories where id=v_cat) = 'categories/test-cat.webp', r::text);
  exception when others then perform pg_temp.chk('01 category image by path', false, sqlerrm); end;

  -- 2) ربط صورة بالخدمة برابط كامل
  begin
    r := public.svc_admin_service_media_set(v_svc, 'image', 'https://x.supabase.co/storage/v1/object/public/svc-catalog-images/services/test-svc.png', 'اختبار');
    perform pg_temp.chk('02 service image by full url', (r->>'ok')::boolean, r::text);
  exception when others then perform pg_temp.chk('02 service image by full url', false, sqlerrm); end;

  -- 3) أيقونة كنص عادي (زي الموجود فعلاً: plumbing)
  begin
    r := public.svc_admin_category_media_set(v_cat, 'icon', 'wrench', 'اختبار');
    perform pg_temp.chk('03 icon as plain key', (select icon from public.svc_categories where id=v_cat) = 'wrench', r::text);
  exception when others then perform pg_temp.chk('03 icon as plain key', false, sqlerrm); end;

  -- 4) ملف مش موجود
  begin
    r := public.svc_admin_category_media_set(v_cat, 'image', 'categories/nope.webp', 'x');
    perform pg_temp.chk('04 reject missing object', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('04 reject missing object', true, sqlerrm); end;

  -- 5) امتداد غير مسموح
  begin
    r := public.svc_admin_service_media_set(v_svc, 'image', 'services/test-svc.gif', 'x');
    perform pg_temp.chk('05 reject bad extension', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('05 reject bad extension', true, sqlerrm); end;

  -- 6) نوع غير معروف
  begin
    r := public.svc_admin_service_media_set(v_svc, 'video', 'services/test-svc.png', 'x');
    perform pg_temp.chk('06 reject bad kind', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('06 reject bad kind', true, sqlerrm); end;

  -- 7) سجل التدقيق
  perform pg_temp.chk('07 audit rows written',
    (select count(*) from public.svc_audit where action in ('category_media_set','service_media_set')) >= 3,
    (select count(*)::text from public.svc_audit where action in ('category_media_set','service_media_set')));

  -- 8) سياسة الـbucket متاحة للقراءة
  perform pg_temp.chk('08 image policy endpoint', (public.svc_catalog_image_policy()->>'bucket') = 'svc-catalog-images', public.svc_catalog_image_policy()::text);
end $$;

-- 9) مستخدم عادي مش قادر
do $$
declare v_cat uuid; msg text;
begin
  select id into v_cat from public.svc_categories where slug='m01';
  perform set_config('request.jwt.claims', json_build_object('sub','11111111-1111-1111-1111-111111111101','role','authenticated')::text, true);
  begin
    perform public.svc_admin_category_media_set(v_cat, 'image', 'categories/test-cat.webp', 'x');
    perform pg_temp.chk('09 resident rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then
    perform pg_temp.chk('09 resident rejected', true, sqlerrm);
  end;
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
