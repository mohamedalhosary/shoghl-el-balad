-- acceptance_051_catalog_media_clear.sql — إزالة الصورة/الأيقونة + حالات القسم hidden/archived. كله rollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_admin uuid; v_res uuid; v_cat uuid; v_svc uuid; r jsonb; t text; b boolean; before_hidden boolean;
begin
  select coalesce((select user_id from public.svc_admins where user_id='6157f60b-d18c-48a3-b189-a3d737cdee5d'),
                  (select user_id from public.svc_admins order by user_id limit 1)) into v_admin;
  select user_id into v_res from public.svc_profiles where role='resident' order by user_id limit 1;
  select id into v_cat from public.svc_categories where status='active' order by sort limit 1;
  select id into v_svc from public.svc_services where is_active order by sort limit 1;
  select is_hidden into before_hidden from public.svc_categories where id = v_cat;

  perform set_config('request.jwt.claims', json_build_object('sub',v_admin,'role','authenticated')::text, true);

  -- 01 أيقونة: ربط ثم إزالة
  begin
    r := public.svc_admin_category_media_set(v_cat, 'icon', 'fa-solid fa-house', 'اختبار');
    r := public.svc_admin_category_media_clear(v_cat, 'icon', 'اختبار الإزالة');
    select icon into t from public.svc_categories where id = v_cat;
    perform pg_temp.chk('01 category icon clear', (r->>'ok')::boolean and t is null, coalesce(t,'null'));
  exception when others then perform pg_temp.chk('01 category icon clear', false, sqlerrm); end;

  -- 02 صورة: ربط (بملف مرفوع) ثم إزالة
  insert into storage.objects(id,bucket_id,name,owner,metadata)
  values (gen_random_uuid(),'svc-catalog-images','categories/test-051.png',v_admin,
          '{"size":120000,"mimetype":"image/png"}'::jsonb);
  begin
    r := public.svc_admin_category_media_set(v_cat, 'image', 'categories/test-051.png', 'اختبار');
    r := public.svc_admin_category_media_clear(v_cat, 'image', 'اختبار الإزالة');
    select image_url into t from public.svc_categories where id = v_cat;
    perform pg_temp.chk('02 category image clear', (r->>'ok')::boolean and t is null and (r->>'cleared')='categories/test-051.png', coalesce(t,'null'));
  exception when others then perform pg_temp.chk('02 category image clear', false, sqlerrm); end;

  -- 03 صورة خدمة: ربط ثم إزالة
  begin
    r := public.svc_admin_service_media_set(v_svc, 'image', 'categories/test-051.png', 'اختبار');
    r := public.svc_admin_service_media_clear(v_svc, 'image', 'اختبار الإزالة');
    select image_url into t from public.svc_services where id = v_svc;
    perform pg_temp.chk('03 service image clear', (r->>'ok')::boolean and t is null, coalesce(t,'null'));
  exception when others then perform pg_temp.chk('03 service image clear', false, sqlerrm); end;

  -- 04 صف تدقيق للإزالة
  select count(*)::text into t from public.svc_audit where action in ('category_media_clear','service_media_clear');
  perform pg_temp.chk('04 clear audited', t::int >= 3, t);

  -- 05 نوع غير معروف مرفوض
  begin
    r := public.svc_admin_category_media_clear(v_cat, 'banner', null);
    perform pg_temp.chk('05 bad kind rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('05 bad kind rejected', true, sqlerrm); end;

  -- 06 قسم مش موجود
  begin
    r := public.svc_admin_category_media_clear(gen_random_uuid(), 'icon', null);
    perform pg_temp.chk('06 missing category rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('06 missing category rejected', true, sqlerrm); end;

  -- 07 status='hidden' → is_hidden=true والحالة القديمة تفضل
  begin
    r := public.svc_admin_category_save(jsonb_build_object('id', v_cat, 'status', 'hidden'));
    select is_hidden, status into b, t from public.svc_categories where id = v_cat;
    perform pg_temp.chk('07 hidden maps to is_hidden', b and t = 'active', b::text||' / '||t);
  exception when others then perform pg_temp.chk('07 hidden maps to is_hidden', false, sqlerrm); end;

  -- 08 status='archived' → is_hidden=true و is_active=false
  begin
    r := public.svc_admin_category_save(jsonb_build_object('id', v_cat, 'status', 'archived'));
    select is_hidden, is_active, status into b, before_hidden, t from public.svc_categories where id = v_cat;
    perform pg_temp.chk('08 archived maps to hidden+inactive', b and not before_hidden and t='active', b::text||' / active='||before_hidden::text);
  exception when others then perform pg_temp.chk('08 archived maps to hidden+inactive', false, sqlerrm); end;

  -- 09 status غير معروف لسه مرفوض
  begin
    r := public.svc_admin_category_save(jsonb_build_object('id', v_cat, 'status', 'bogus'));
    perform pg_temp.chk('09 unknown status rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('09 unknown status rejected', true, sqlerrm); end;

  -- 10 status='active' بترجعه ظاهر
  begin
    r := public.svc_admin_category_save(jsonb_build_object('id', v_cat, 'status', 'active', 'is_hidden', false, 'is_active', true));
    select is_hidden, is_active into b, before_hidden from public.svc_categories where id = v_cat;
    perform pg_temp.chk('10 active restores visibility', not b and before_hidden, b::text||' / '||before_hidden::text);
  exception when others then perform pg_temp.chk('10 active restores visibility', false, sqlerrm); end;

  -- 11 مواطن عادي ممنوع
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  begin
    r := public.svc_admin_category_media_clear(v_cat, 'icon', null);
    perform pg_temp.chk('11 non-admin rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('11 non-admin rejected', true, sqlerrm); end;
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
