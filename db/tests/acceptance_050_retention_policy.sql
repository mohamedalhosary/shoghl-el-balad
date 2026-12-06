-- acceptance_050_retention_policy.sql — سياسة الاحتفاظ: معاينة فقط، مفيش أي مسح. كله rollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_admin uuid; v_res uuid; r jsonb; t text; n int; before_orders int; after_orders int;
begin
  select coalesce((select user_id from public.svc_admins where user_id='6157f60b-d18c-48a3-b189-a3d737cdee5d'),
                  (select user_id from public.svc_admins order by user_id limit 1)) into v_admin;
  select user_id into v_res from public.svc_profiles where role='resident' order by user_id limit 1;
  select count(*) into before_orders from public.svc_orders;

  -- 01 الأدمن يعمل معاينة
  perform set_config('request.jwt.claims', json_build_object('sub',v_admin,'role','authenticated')::text, true);
  begin
    r := public.svc_admin_retention_preview();
    perform pg_temp.chk('01 admin preview ok', (r->>'ok')::boolean and (r->>'dry_run')::boolean
      and jsonb_array_length(r->'items') = 17, (r->>'total_would_affect')||' / items='||jsonb_array_length(r->'items'));
  exception when others then perform pg_temp.chk('01 admin preview ok', false, sqlerrm); end;

  -- 02 السويتش مقفول
  perform pg_temp.chk('02 retention switch off', (r->>'retention_enabled')::boolean = false, (r->>'retention_enabled'));

  -- 03 الأرقام مطابقة للقرار: الطلبات 24، المرفقات 12، الإشعارات 3، التدقيق 36
  select string_agg(months::text, ',' order by code) into t from public.svc_retention_policy
   where code in ('orders_anonymize','order_media_files','notifications','audit_log');
  perform pg_temp.chk('03 approved months', t = '36,3,12,24', t);

  -- 04 الجداول المالية keep (ممنوع المسح)
  select count(*) into n from public.svc_retention_policy where action='keep';
  perform pg_temp.chk('04 financial tables are keep', n = 7, n::text);

  -- 05 run(true) = معاينة
  begin
    r := public.svc_admin_retention_run(true);
    perform pg_temp.chk('05 run dry_run ok', (r->>'dry_run')::boolean, (r->>'total_would_affect'));
  exception when others then perform pg_temp.chk('05 run dry_run ok', false, sqlerrm); end;

  -- 06 run(false) مرفوض لأن السويتش مقفول
  begin
    r := public.svc_admin_retention_run(false);
    perform pg_temp.chk('06 real run blocked by switch', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('06 real run blocked by switch', true, sqlerrm); end;

  -- 07 مواطن عادي ممنوع من المعاينة
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  begin
    r := public.svc_admin_retention_preview();
    perform pg_temp.chk('07 non-admin rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('07 non-admin rejected', true, sqlerrm); end;

  -- 08 مفيش أي صف اتغير
  select count(*) into after_orders from public.svc_orders;
  perform pg_temp.chk('08 no rows changed', before_orders = after_orders, before_orders||' -> '||after_orders);
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
