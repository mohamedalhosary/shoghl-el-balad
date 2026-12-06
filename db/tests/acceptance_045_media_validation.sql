-- acceptance_045_media_validation.sql — فحص الملفات المرفوعة في الطلبات وصور شغل المزوّد.
-- كله جوه ترانزكشن وrollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_res uuid; v_pu uuid; v_svc uuid; v_village uuid; v_p1 uuid; v_order uuid; r jsonb;
begin
  select user_id into v_res from public.svc_profiles where role='resident' limit 1;
  select p.user_id, p.id into v_pu, v_p1 from public.svc_providers p where p.user_id is not null and p.verification_status='approved' limit 1;
  select s.id into v_svc from public.svc_services s join public.svc_categories c on c.id=s.category_id where s.is_active and c.status='active' limit 1;
  select id into v_village from public.svc_villages where is_active limit 1;

  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v_order := (public.svc_create_order_draft(v_svc,'طلب اختبار مرفقات',v_village,'عنوان',30.1,31.2,
              now()+interval '2 days', array[v_p1], 500, 'quotes', null))->>'id';

  -- ملفات وهمية
  insert into storage.objects (id,bucket_id,name,owner,metadata) values
    (gen_random_uuid(),'svc-order-photos', v_res::text||'/orders/o1/1.webp', v_res, '{"size":300000,"mimetype":"image/webp"}'::jsonb),
    (gen_random_uuid(),'svc-order-photos', v_res::text||'/orders/o1/2.pdf',  v_res, '{"size":900000,"mimetype":"application/pdf"}'::jsonb),
    (gen_random_uuid(),'svc-order-photos', v_res::text||'/orders/o1/3.png',  v_res, '{"size":900000,"mimetype":"image/png"}'::jsonb),
    (gen_random_uuid(),'svc-order-photos', 'other/x.webp', gen_random_uuid(), '{"size":1000,"mimetype":"image/webp"}'::jsonb);

  -- 1) صورة سليمة
  begin
    r := public.svc_order_media_add(v_order::uuid, v_res::text||'/orders/o1/1.webp', 'image/webp', 300000, 'photo');
    perform pg_temp.chk('01 order photo ok', (r->>'ok')::boolean and (r->>'count')::int = 1, r::text);
  exception when others then perform pg_temp.chk('01 order photo ok', false, sqlerrm); end;

  -- 2) ملف مش مرفوع
  begin
    r := public.svc_order_media_add(v_order::uuid, v_res::text||'/orders/o1/missing.webp', null, null, 'photo');
    perform pg_temp.chk('02 reject missing file', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('02 reject missing file', true, sqlerrm); end;

  -- 3) مسار مش بتاع المستخدم
  begin
    r := public.svc_order_media_add(v_order::uuid, 'other/x.webp', null, null, 'photo');
    perform pg_temp.chk('03 reject foreign path', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('03 reject foreign path', true, sqlerrm); end;

  -- 4) مستند PDF
  begin
    r := public.svc_order_media_add(v_order::uuid, v_res::text||'/orders/o1/2.pdf', 'application/pdf', 900000, 'doc');
    perform pg_temp.chk('04 order doc pdf ok', (r->>'ok')::boolean, r::text);
  exception when others then perform pg_temp.chk('04 order doc pdf ok', false, sqlerrm); end;

  -- 5) مستند بصيغة صورة مرفوض
  begin
    r := public.svc_order_media_add(v_order::uuid, v_res::text||'/orders/o1/3.png', 'image/png', 900000, 'doc');
    perform pg_temp.chk('05 reject image as doc', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('05 reject image as doc', true, sqlerrm); end;

  -- 6) فيديو مرفوض برسالة واضحة
  begin
    r := public.svc_order_media_add(v_order::uuid, v_res::text||'/orders/o1/1.webp', null, null, 'video');
    perform pg_temp.chk('06 reject video', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('06 reject video', true, sqlerrm); end;

  -- 7) حجم مش مطابق
  begin
    r := public.svc_order_media_add(v_order::uuid, v_res::text||'/orders/o1/1.webp', 'image/webp', 999, 'photo');
    perform pg_temp.chk('07 reject size mismatch', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('07 reject size mismatch', true, sqlerrm); end;

  -- 8) صور شغل المزوّد بالدالة القديمة بعد إضافة الفحص
  insert into storage.objects (id,bucket_id,name,owner,metadata)
  values (gen_random_uuid(),'svc-local-media', v_pu::text||'/portfolio/p1.webp', v_pu, '{"size":250000,"mimetype":"image/webp"}'::jsonb);
  perform set_config('request.jwt.claims', json_build_object('sub',v_pu,'role','authenticated')::text, true);
  begin
    r := public.svc_provider_portfolio_add(v_pu::text||'/portfolio/p1.webp', 'شغل');
    perform pg_temp.chk('08 portfolio_add ok (validated)', (r->>'ok')::boolean, r::text);
  exception when others then perform pg_temp.chk('08 portfolio_add ok (validated)', false, sqlerrm); end;

  -- 9) ملف مش مرفوع
  begin
    r := public.svc_provider_portfolio_add(v_pu::text||'/portfolio/none.webp', 'x');
    perform pg_temp.chk('09 portfolio reject missing', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('09 portfolio reject missing', true, sqlerrm); end;
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
