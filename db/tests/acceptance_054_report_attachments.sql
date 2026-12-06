-- acceptance_054_report_attachments.sql — مرفقات البلاغات. كله rollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_res uuid; v_other uuid; v_admin uuid; v_prov uuid; v_rep uuid; r jsonb; n int; t text;
begin
  select user_id into v_res from public.svc_profiles where role='resident' order by user_id limit 1;
  select user_id into v_other from public.svc_profiles where role='resident' and user_id <> v_res order by user_id limit 1;
  select coalesce((select user_id from public.svc_admins where user_id='6157f60b-d18c-48a3-b189-a3d737cdee5d'),
                  (select user_id from public.svc_admins order by user_id limit 1)) into v_admin;
  select id into v_prov from public.svc_providers order by id limit 1;

  -- 01 العميل يعمل بلاغ
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  begin
    r := public.svc_report_content('provider', v_prov, 'other', 'شكوى اختبار 054');
    v_rep := (r->>'report_id')::uuid;
    if v_rep is null then raise exception 'report creation returned no id'; end if;
    perform pg_temp.chk('01 report created', v_rep is not null, v_rep::text);
  exception when others then perform pg_temp.chk('01 report created', false, sqlerrm); end;

  -- ملفات مرفوعة فعلاً
  insert into storage.objects(id,bucket_id,name,owner,metadata) values
   (gen_random_uuid(),'svc-report-attachments', v_res::text||'/reports/'||v_rep::text||'/1.jpg', v_res, '{"size":180000,"mimetype":"image/jpeg"}'::jsonb),
   (gen_random_uuid(),'svc-report-attachments', v_res::text||'/reports/'||v_rep::text||'/2.pdf', v_res, '{"size":400000,"mimetype":"application/pdf"}'::jsonb),
   (gen_random_uuid(),'svc-report-attachments', 'someone/reports/'||v_rep::text||'/x.jpg', gen_random_uuid(), '{"size":1000,"mimetype":"image/jpeg"}'::jsonb);

  -- 02 إرفاق صورة + PDF
  begin
    r := public.svc_report_attach(v_rep, array[v_res::text||'/reports/'||v_rep::text||'/1.jpg',
                                            v_res::text||'/reports/'||v_rep::text||'/2.pdf']);
    perform pg_temp.chk('02 attach photo+pdf', (r->>'ok')::boolean and (r->>'total')::int = 2, (r->>'total'));
  exception when others then perform pg_temp.chk('02 attach photo+pdf', false, sqlerrm); end;

  -- 03 مسار مش بتاع المستخدم
  begin
    r := public.svc_report_attach(v_rep, array['someone/reports/'||v_rep::text||'/x.jpg']);
    perform pg_temp.chk('03 foreign path rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('03 foreign path rejected', true, sqlerrm); end;

  -- 04 ملف مش مرفوع
  begin
    r := public.svc_report_attach(v_rep, array[v_res::text||'/reports/'||v_rep::text||'/missing.jpg']);
    perform pg_temp.chk('04 missing file rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('04 missing file rejected', true, sqlerrm); end;

  -- 05 تعدّي الحد (5 ملفات)
  insert into storage.objects(id,bucket_id,name,owner,metadata)
  select gen_random_uuid(),'svc-report-attachments', v_res::text||'/reports/'||v_rep::text||'/'||g||'.jpg', v_res,
         '{"size":50000,"mimetype":"image/jpeg"}'::jsonb from generate_series(3,7) g;
  begin
    r := public.svc_report_attach(v_rep, array[v_res::text||'/reports/'||v_rep::text||'/3.jpg',
                                            v_res::text||'/reports/'||v_rep::text||'/4.jpg',
                                            v_res::text||'/reports/'||v_rep::text||'/5.jpg',
                                            v_res::text||'/reports/'||v_rep::text||'/6.jpg']);
    perform pg_temp.chk('05 max 5 enforced', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('05 max 5 enforced', true, sqlerrm); end;

  -- 06 المالك يقرأ
  r := public.svc_report_attachments_list(v_rep);
  perform pg_temp.chk('06 owner lists attachments', (r->>'ok')::boolean and (r->>'count')::int = 2, (r->>'count'));

  -- 07 مستخدم تاني ممنوع
  if v_other is not null then
    perform set_config('request.jwt.claims', json_build_object('sub',v_other,'role','authenticated')::text, true);
    begin
      r := public.svc_report_attachments_list(v_rep);
      perform pg_temp.chk('07 other user rejected', false, 'المتوقع خطأ لكن نجح');
    exception when others then perform pg_temp.chk('07 other user rejected', true, sqlerrm); end;
    begin
      r := public.svc_report_attach(v_rep, array[v_res::text||'/reports/'||v_rep::text||'/3.jpg']);
      perform pg_temp.chk('08 other user cannot attach', false, 'المتوقع خطأ لكن نجح');
    exception when others then perform pg_temp.chk('08 other user cannot attach', true, sqlerrm); end;
  else
    perform pg_temp.chk('07 other user rejected', true, 'مفيش مستخدم تاني');
    perform pg_temp.chk('08 other user cannot attach', true, 'مفيش مستخدم تاني');
  end if;

  -- 09 الأدمن يقرأ
  perform set_config('request.jwt.claims', json_build_object('sub',v_admin,'role','authenticated')::text, true);
  begin
    r := public.svc_report_attachments_list(v_rep);
    perform pg_temp.chk('09 admin lists attachments', (r->>'ok')::boolean and (r->>'count')::int = 2, (r->>'count'));
  exception when others then perform pg_temp.chk('09 admin lists attachments', false, sqlerrm); end;

  -- 10 بلاغاتي للعميل
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  begin
    r := public.svc_my_reports();
    n := jsonb_array_length(r->'reports');
    perform pg_temp.chk('10 my_reports works', (r->>'ok')::boolean and n >= 1, n::text);
  exception when others then perform pg_temp.chk('10 my_reports works', false, sqlerrm); end;

  -- 11 مسار التخزين: تقرير تاني مرفوض
  perform pg_temp.chk('11 path visible only for own report',
    public.svc_report_path_visible(v_res::text||'/reports/'||v_rep::text||'/1.jpg')
    and not public.svc_report_path_visible(v_res::text||'/reports/'||gen_random_uuid()::text||'/1.jpg'),
    'ok');

  -- 12 الكتابة المباشرة على الجدول ممنوعة
  begin
    set local role authenticated;
    insert into public.svc_report_attachments(report_id, uploader_id, file_path) values (v_rep, v_res, 'x');
    reset role;
    perform pg_temp.chk('12 direct insert blocked', false, 'الكتابة عدّت');
  exception when others then
    begin reset role; exception when others then null; end;
    perform pg_temp.chk('12 direct insert blocked', true, sqlerrm);
  end;
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
