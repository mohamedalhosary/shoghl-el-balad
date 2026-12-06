-- acceptance_088.sql — 7 بنود قبول لإصلاحات لوحة المنشورات والمسح النهائي
begin;
create temp table _t088(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  u uuid := '11111111-1111-1111-1111-111111111101';
  r jsonb; err text; pid uuid; n int; before_n int;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);

  -- S1 حفظ منشور تجريبي: is_test لازم يتثبت
  r := public.svc_admin_local_post_save_v2(jsonb_build_object(
        'kind','announcement','title','منشور اختبار 088','body','نص المنشور','status','published',
        'audience_scope','area','is_test', true), 'اختبار 088');
  pid := (r->>'post_id')::uuid;
  insert into _t088(name, ok, detail) values ('S1 is_test=true بيتحفظ فعلاً في الجدول',
    (r->>'is_test')::boolean and (select is_test from public.svc_local_posts where id = pid),
    'رد='||coalesce(r->>'is_test','?')||' داتابيز='||coalesce((select is_test::text from public.svc_local_posts where id = pid),'?'));

  -- S2 القيم الغلط بترفض
  begin
    perform public.svc_admin_local_post_save_v2(jsonb_build_object('kind','نوع-مش-موجود','title','x'), null);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t088(name, ok, detail) values ('S2 نوع منشور غلط بيترفض', err like '%نوع المنشور%', err);

  -- S3 القايمة بترجّع body و area_id و is_test
  r := public.svc_admin_local_posts_v2('all', 50, 0);
  insert into _t088(name, ok, detail) values ('S3 قايمة المنشورات فيها body و area_id و is_test',
    jsonb_array_length(r) >= 1 and (r->0 ? 'body') and (r->0 ? 'area_id') and (r->0 ? 'is_test'),
    'keys='||(select string_agg(k, ',') from jsonb_object_keys(r->0) k));

  -- S4 المسح من غير تأكيد بيترفض
  begin
    perform public.svc_admin_purge_test_content(false);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t088(name, ok, detail) values ('S4 المسح من غير p_confirm=true بيترفض',
    err like '%تأكيد%' and exists (select 1 from public.svc_local_posts where id = pid), err);

  -- S5 مستخدم عادي ميقدرش يمسح
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    perform public.svc_admin_purge_test_content(true);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t088(name, ok, detail) values ('S5 مستخدم عادي ميقدرش يمسح', err <> 'NO_ERROR', err);

  -- S6 الأدمن الأعلى بيمسح فعلاً وبيرجّع أعداد
  perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
  select count(*) into before_n from public.svc_local_posts where is_test;
  r := public.svc_admin_purge_test_content(true);
  insert into _t088(name, ok, detail) values ('S6 المسح النهائي بيمسح التجريبي وبيرجّع أعداد',
    (r->>'ok')::boolean and (r->>'total')::int >= 1
    and not exists (select 1 from public.svc_local_posts where id = pid)
    and (r->'deleted' ? 'svc_local_posts'),
    'before='||before_n||' deleted='||coalesce(r->'deleted','{}')::text);

  -- S7 المسح مسجّل في التدقيق
  insert into _t088(name, ok, detail) values ('S7 المسح مسجّل في التدقيق',
    exists (select 1 from public.svc_audit where action = 'purge_test_content'), 'ok');
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, detail from _t088 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t088;
rollback;
