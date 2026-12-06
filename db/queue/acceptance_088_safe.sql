-- acceptance_088_safe.sql — 5 بنود قبول آمنة (مفيش أي حذف فعلي)
--
-- ده بديل `acceptance_088.sql` للاستخدام على القاعدة اللي فيها بيانات حقيقية:
-- كل البنود جوه ترانزاكشن واحدة وبتعمل rollback، ومفيش أي `delete` — المسح
-- بيتجرّب بـ`p_dry_run = true` بس.
begin;
create temp table _t088s(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  ops uuid;
  r jsonb; r2 jsonb; err text; pid uuid; total1 bigint; total2 bigint; posts_test bigint;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);

  -- S1 حفظ منشور تجريبي: is_test لازم يتثبت في الجدول
  r := public.svc_admin_local_post_save_v2(jsonb_build_object(
        'kind','announcement','title','منشور اختبار 088-safe','body','نص','status','published',
        'audience_scope','area','is_test', true), 'اختبار 088-safe');
  pid := (r->>'post_id')::uuid;
  insert into _t088s(name, ok, detail) values ('S1 is_test=true بيتحفظ فعلاً',
    pid is not null and (r->>'is_test')::boolean
    and (select is_test from public.svc_local_posts where id = pid) = true,
    'post=' || coalesce(pid::text, '?') || ' رد=' || coalesce(r->>'is_test', '?'));

  -- S2 المسح من غير p_confirm=true بيترفض، والمنشور بيفضل زي ما هو
  begin
    perform public.svc_admin_purge_test_content(false, true);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t088s(name, ok, detail) values ('S2 المسح من غير تأكيد بيترفض',
    err <> 'NO_ERROR' and err like '%تأكيد%'
    and exists (select 1 from public.svc_local_posts where id = pid),
    err);

  -- S3 الـdry run بيعدّ بس ومبيغيّرش أي عدد
  select count(*) into posts_test from public.svc_local_posts where is_test;
  r := public.svc_admin_purge_test_content(true, true);
  r2 := public.svc_admin_purge_test_content(true, true);
  total1 := (r->>'total')::bigint;
  total2 := (r2->>'total')::bigint;
  insert into _t088s(name, ok, detail) values ('S3 dry run بيعدّ بس ومبيغيّرش حاجة',
    (r->>'dry_run')::boolean = true
    and (r2->>'dry_run')::boolean = true
    and total1 = total2
    and (select count(*) from public.svc_local_posts where is_test) = posts_test
    and exists (select 1 from public.svc_local_posts where id = pid),
    'test_posts=' || posts_test || ' dry_total=' || total1 || ' (تاني مرة ' || total2 || ')');

  -- S4 dry run بيرجّع تفصيل بالجدول
  insert into _t088s(name, ok, detail) values ('S4 dry run بيرجّع تفصيل بالجدول',
    jsonb_typeof(r->'deleted') = 'object' and (r->'deleted') ? 'svc_local_posts',
    left(coalesce(r->'deleted', '{}')::text, 150));

  -- S5 أدمن مش super بيترفض (لو مفيش، بنعمل واحد مؤقت جوه الترانزاكشن)
  select user_id into ops from public.svc_admins where level <> 'super' limit 1;
  if ops is null then
    insert into public.svc_admins(user_id, level) values (gen_random_uuid(), 'ops') returning user_id into ops;
  end if;
  perform set_config('request.jwt.claims', json_build_object('sub', ops::text, 'role','authenticated')::text, true);
  begin
    perform public.svc_admin_purge_test_content(true, true);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t088s(name, ok, detail) values ('S5 أدمن مش super بيترفض',
    err <> 'NO_ERROR',
    'user=' || ops::text || ' → ' || err);
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, left(detail, 180) detail
  from _t088s order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t088s;
rollback;
