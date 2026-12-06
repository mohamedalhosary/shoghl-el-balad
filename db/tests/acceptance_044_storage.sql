-- acceptance_044_storage.sql — سياسة الحذف + فحص ملفات صور شغل المزوّد.
-- كله جوه ترانزكشن وrollback: مفيش ملفات ولا داتا بتتساب.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_pu uuid; v_pid uuid; r jsonb; i int;
begin
  select p.user_id, p.id into v_pu, v_pid from public.svc_providers p
   where p.user_id is not null and p.verification_status='approved' limit 1;

  -- ملفات وهمية داخل الترانزكشن
  insert into storage.objects (id, bucket_id, name, owner, metadata) values
    (gen_random_uuid(),'svc-local-media', v_pu::text||'/portfolio/work1.webp', v_pu, '{"size":204800,"mimetype":"image/webp"}'::jsonb),
    (gen_random_uuid(),'svc-local-media', v_pu::text||'/portfolio/big.webp',  v_pu, '{"size":20000000,"mimetype":"image/webp"}'::jsonb),
    (gen_random_uuid(),'svc-local-media', v_pu::text||'/portfolio/x.gif',    v_pu, '{"size":1000,"mimetype":"image/gif"}'::jsonb),
    (gen_random_uuid(),'svc-local-media', 'other-user/portfolio/y.webp',     gen_random_uuid(), '{"size":1000,"mimetype":"image/webp"}'::jsonb);

  perform set_config('request.jwt.claims', json_build_object('sub',v_pu,'role','authenticated')::text, true);

  -- 1) ربط صورة شغل سليمة
  begin
    r := public.svc_provider_portfolio_attach(v_pu::text||'/portfolio/work1.webp', 'شغل سابق');
    perform pg_temp.chk('01 portfolio attach ok', (r->>'ok')::boolean and (r->>'count')::int = 1, r::text);
  exception when others then perform pg_temp.chk('01 portfolio attach ok', false, sqlerrm); end;

  -- 2) مسار مش بتاع المستخدم
  begin
    r := public.svc_provider_portfolio_attach('other-user/portfolio/y.webp','x');
    perform pg_temp.chk('02 reject foreign path', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('02 reject foreign path', true, sqlerrm); end;

  -- 3) ملف مش مرفوع
  begin
    r := public.svc_provider_portfolio_attach(v_pu::text||'/portfolio/missing.webp','x');
    perform pg_temp.chk('03 reject missing file', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('03 reject missing file', true, sqlerrm); end;

  -- 4) نوع غير مسموح
  begin
    r := public.svc_provider_portfolio_attach(v_pu::text||'/portfolio/x.gif','x');
    perform pg_temp.chk('04 reject bad mime', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('04 reject bad mime', true, sqlerrm); end;

  -- 5) حجم أكبر من الحد
  begin
    r := public.svc_provider_portfolio_attach(v_pu::text||'/portfolio/big.webp','x');
    perform pg_temp.chk('05 reject oversize', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('05 reject oversize', true, sqlerrm); end;

  -- 6) مستخدم مش مزوّد
  perform set_config('request.jwt.claims', json_build_object('sub','11111111-1111-1111-1111-111111111101','role','authenticated')::text, true);
  begin
    r := public.svc_provider_portfolio_attach('11111111-1111-1111-1111-111111111101/portfolio/a.webp','x');
    perform pg_temp.chk('06 reject non-provider', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('06 reject non-provider', true, sqlerrm); end;
end $$;

-- 7) سياسة الحذف: صاحب الملف يقدر، وغيره لأ
do $$
declare v_pu uuid; own_id uuid; other_id uuid; n int; n_other int;
begin
  select p.user_id into v_pu from public.svc_providers p where p.user_id is not null limit 1;
  insert into storage.objects (id,bucket_id,name,owner,metadata)
  values (gen_random_uuid(),'svc-avatars', v_pu::text||'/avatar.webp', v_pu, '{"size":1000,"mimetype":"image/webp"}'::jsonb)
  returning id into own_id;
  insert into storage.objects (id,bucket_id,name,owner,metadata)
  values (gen_random_uuid(),'svc-avatars', gen_random_uuid()::text||'/avatar2.webp', gen_random_uuid(), '{"size":1000,"mimetype":"image/webp"}'::jsonb)
  returning id into other_id;

  -- storage.protect_delete بيمنع الحذف المباشر إلا بتفعيل الإعداد ده (بنعمله جوه الترانزكشن وبيترجع)
  perform set_config('storage.allow_delete_query','true', true);
  perform set_config('request.jwt.claims', json_build_object('sub',v_pu,'role','authenticated')::text, true);
  execute 'set local role authenticated';
  delete from storage.objects where id = other_id;
  get diagnostics n = row_count;
  n_other := n;
  delete from storage.objects where id = own_id;
  get diagnostics n = row_count;
  execute 'reset role';
  perform pg_temp.chk('07 cannot delete others file', n_other = 0, 'deleted='||n_other);
  perform pg_temp.chk('08 can delete own file', n = 1, 'deleted='||n);
  exception when others then
    execute 'reset role';
    insert into acc values ('07/08 delete policy', 'FAIL', sqlerrm);
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
