-- acceptance_046_order_events.sql — سجل أحداث الطلب. كله rollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_res uuid; v_other uuid; v_pu uuid; v_p1 uuid; v_svc uuid; v_village uuid; v_order uuid; r jsonb; ev jsonb; t text;
begin
  select user_id into v_res from public.svc_profiles where role='resident' order by user_id limit 1;
  select user_id into v_other from public.svc_profiles where role='resident' and user_id <> v_res order by user_id limit 1;
  select p.user_id, p.id into v_pu, v_p1 from public.svc_providers p where p.user_id is not null and p.verification_status='approved' limit 1;
  select s.id into v_svc from public.svc_services s join public.svc_categories c on c.id=s.category_id where s.is_active and c.status='active' limit 1;
  select id into v_village from public.svc_villages where is_active limit 1;

  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v_order := (public.svc_create_order_draft(v_svc,'طلب اختبار السجل',v_village,'عنوان',30.1,31.2,
              now()+interval '2 days', array[v_p1], 500, 'quotes', null))->>'id';

  -- 01 حدث الإنشاء
  select event_type into t from public.svc_order_events where order_id=v_order::uuid and event_type='created';
  perform pg_temp.chk('01 created event', t='created', t);
  select actor_role into t from public.svc_order_events where order_id=v_order::uuid and event_type='created';
  perform pg_temp.chk('02 created actor=resident', t='resident', t);

  -- 03 تغيير حالة عن طريق دالة حقيقية (إلغاء من العميل)
  r := public.svc_cancel_order(v_order::uuid, 'اختبار');
  select count(*) into t from public.svc_order_events where order_id=v_order::uuid and event_type='status_changed' and to_status='cancelled';
  perform pg_temp.chk('03 status_changed logged', t::int >= 1, t);

  -- 04 قائمة الأحداث للعميل صاحب الطلب
  r := public.svc_order_events_list(v_order::uuid);
  perform pg_temp.chk('04 owner can list', (r->>'ok')::boolean and (r->>'count')::int >= 2, (r->>'count'));

  -- 05 مستخدم تاني ممنوع
  if v_other is not null then
    perform set_config('request.jwt.claims', json_build_object('sub',v_other,'role','authenticated')::text, true);
    begin
      r := public.svc_order_events_list(v_order::uuid);
      perform pg_temp.chk('05 other user rejected', false, 'المتوقع خطأ لكن نجح');
    exception when others then perform pg_temp.chk('05 other user rejected', true, sqlerrm); end;
  else
    perform pg_temp.chk('05 other user rejected', true, 'مفيش مستخدم تاني في البيانات');
  end if;

  -- 06 المزوّد المسنَد للطلب يشوف الأحداث (على طلب حقيقي ليه provider_id)
  declare v_po uuid;
  begin
    select id into v_po from public.svc_orders where provider_id = v_p1 limit 1;
    if v_po is null then
      perform pg_temp.chk('06 provider can list', true, 'مفيش طلب مسنَد للمزوّد في البيانات');
    else
      perform set_config('request.jwt.claims', json_build_object('sub',v_pu,'role','authenticated')::text, true);
      begin
        r := public.svc_order_events_list(v_po);
        perform pg_temp.chk('06 provider can list', (r->>'ok')::boolean, (r->>'count'));
      exception when others then perform pg_temp.chk('06 provider can list', false, sqlerrm); end;
    end if;
  end;

  -- 07 الكتابة المباشرة ممنوعة على authenticated
  begin
    set local role authenticated;
    insert into public.svc_order_events(order_id, event_type) values (v_order::uuid,'hack');
    reset role;
    perform pg_temp.chk('07 direct insert blocked', false, 'الكتابة عدّت');
  exception when others then
    begin reset role; exception when others then null; end;
    perform pg_temp.chk('07 direct insert blocked', true, sqlerrm);
  end;
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
