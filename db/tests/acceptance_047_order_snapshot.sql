-- acceptance_047_order_snapshot.sql — تجميد بيانات الخدمة والنموذج وقت الطلب. كله rollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_res uuid; v_other uuid; v_pu uuid; v_p1 uuid; v_svc uuid; v_village uuid; v_order uuid; r jsonb; s jsonb; t text; t2 text;
begin
  select user_id into v_res from public.svc_profiles where role='resident' order by user_id limit 1;
  select user_id into v_other from public.svc_profiles where role='resident' and user_id <> v_res order by user_id limit 1;
  select p.user_id, p.id into v_pu, v_p1 from public.svc_providers p where p.user_id is not null and p.verification_status='approved' limit 1;
  select s.id into v_svc from public.svc_services s join public.svc_categories c on c.id=s.category_id where s.is_active and c.status='active' limit 1;
  select id into v_village from public.svc_villages where is_active limit 1;

  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v_order := (public.svc_create_order_draft(v_svc,'طلب اختبار الـsnapshot',v_village,'عنوان',30.1,31.2,
              now()+interval '2 days', array[v_p1], 500, 'quotes', null))->>'id';

  -- 01 snapshot اتكوّن تلقائي
  select count(*) into t from public.svc_order_snapshots where order_id=v_order::uuid;
  perform pg_temp.chk('01 snapshot created by trigger', t::int=1, t);

  -- 02 فيه اسم الخدمة والقسم
  select service->>'name_ar', category->>'name_ar' into t, t2 from public.svc_order_snapshots where order_id=v_order::uuid;
  perform pg_temp.chk('02 service+category captured', t is not null and t2 is not null, coalesce(t,'-')||' / '||coalesce(t2,'-'));

  -- 03 تغيير الكتالوج بعد الطلب ما يغيّرش الـsnapshot
  update public.svc_services set name_ar = name_ar || ' (معدّل)' where id = v_svc;
  select service->>'name_ar' into t2 from public.svc_order_snapshots where order_id=v_order::uuid;
  perform pg_temp.chk('03 catalog edit does not alter snapshot', t2 = t, t2);

  -- 04 العميل صاحب الطلب يقرأ
  r := public.svc_order_snapshot_get(v_order::uuid);
  perform pg_temp.chk('04 owner can read', (r->>'ok')::boolean and (r->>'found')::boolean, (r->>'found'));

  -- 05 مستخدم تاني ممنوع
  if v_other is not null then
    perform set_config('request.jwt.claims', json_build_object('sub',v_other,'role','authenticated')::text, true);
    begin
      r := public.svc_order_snapshot_get(v_order::uuid);
      perform pg_temp.chk('05 other user rejected', false, 'المتوقع خطأ لكن نجح');
    exception when others then perform pg_temp.chk('05 other user rejected', true, sqlerrm); end;
    perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  else
    perform pg_temp.chk('05 other user rejected', true, 'مفيش مستخدم تاني في البيانات');
  end if;

  -- 06 الإجابات بتتجمّد أول مرة
  update public.svc_orders set answers = '{"rooms":3}'::jsonb where id = v_order::uuid;
  update public.svc_orders set answers = '{"rooms":9}'::jsonb where id = v_order::uuid;
  select answers->>'rooms' into t from public.svc_order_snapshots where order_id=v_order::uuid;
  perform pg_temp.chk('06 answers frozen at first save', t='3', t);

  -- 07 الكتابة المباشرة ممنوعة
  begin
    set local role authenticated;
    insert into public.svc_order_snapshots(order_id) values (v_order::uuid);
    reset role;
    perform pg_temp.chk('07 direct insert blocked', false, 'الكتابة عدّت');
  exception when others then
    begin reset role; exception when others then null; end;
    perform pg_temp.chk('07 direct insert blocked', true, sqlerrm);
  end;
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
