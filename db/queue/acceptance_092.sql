-- acceptance_092.sql — 4 بنود قبول لمنع الطلب في منطقة مقفولة
begin;
create temp table _t092(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  u uuid := '11111111-1111-1111-1111-111111111101';
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  a uuid; sid uuid; cid uuid; err text; r jsonb;
begin
  select id, category_id into sid, cid from public.svc_services where is_active limit 1;
  select id into a from public.svc_areas where kind in ('markaz','city') and not is_test order by name_ar limit 1;
  if a is null or sid is null then
    insert into _t092(name, ok, detail) values ('كل البنود', null, 'SKIP: مفيش مناطق أو خدمات');
    return;
  end if;

  -- S1 منطقة مفتوحة: الطلب بيعدي
  update public.svc_areas set is_open = true where id = a;
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    insert into public.svc_orders(code, resident_id, service_id, category_id, area_id, description, is_test)
    values ('ACC092-OPEN-'||substr(replace(gen_random_uuid()::text,'-',''),1,6), u, sid, cid, a, 'اختبار 092', true);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t092(name, ok, detail) values ('S1 المنطقة المفتوحة: الطلب بيعدي', err = 'NO_ERROR', err);

  -- S2 منطقة مقفولة: الطلب بيترفض
  perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
  perform public.svc_admin_area_set_open(a, false, 'اختبار 092');

  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    insert into public.svc_orders(code, resident_id, service_id, category_id, area_id, description, is_test)
    values ('ACC092-CLOSED-'||substr(replace(gen_random_uuid()::text,'-',''),1,6), u, sid, cid, a, 'اختبار 092', true);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t092(name, ok, detail) values ('S2 المنطقة المقفولة: الطلب بيترفض برسالة عربية',
    err like '%مش مفتوحة%', err);

  -- S3 القرية اللي مركزها مقفول بترفض كمان
  declare v uuid;
  begin
    select id into v from public.svc_villages where area_id = a limit 1;
    if v is null then
      insert into _t092(name, ok, detail) values ('S3 القرية التابعة لمنطقة مقفولة', null, 'SKIP: مفيش قرى');
    else
      begin
        insert into public.svc_orders(code, resident_id, service_id, category_id, village_id, description, is_test)
        values ('ACC092-VIL-'||substr(replace(gen_random_uuid()::text,'-',''),1,6), u, sid, cid, v, 'اختبار 092', true);
        err := 'NO_ERROR';
      exception when others then err := sqlerrm;
      end;
      insert into _t092(name, ok, detail) values ('S3 القرية التابعة لمنطقة مقفولة بترفض',
        err like '%مش مفتوحة%', err);
    end if;
  end;

  -- S4 الطلبات القديمة مش بتتأثر: التريجر على الإدخال بس.
  --    `update/delete-guard=off` في التفصيل = **نجاح** (يعني مفيش تريجر بيلقط تحديث/حذف)،
  --    والشرط بيتأكد إن التريجر موجود وبيلقط INSERT.
  insert into _t092(name, ok, detail) values ('S4 التريجر على الإدخال بس — الطلبات القديمة مش بتتأثر (off = PASS)',
    exists (select 1 from pg_trigger t join pg_class c on c.oid = t.tgrelid
             where c.relname = 'svc_orders' and t.tgname = 'svc_orders_area_open'
               and (t.tgtype & 4) <> 0    -- INSERT
               and (t.tgtype & 16) = 0    -- مفيش UPDATE
               and (t.tgtype & 8) = 0),   -- مفيش DELETE
    'insert=on, update/delete-guard=off (ده الصح)');

  -- S5 جلسة بدون مستخدم (service_role/داخلي) بتعدي
  perform set_config('request.jwt.claims', '', true);
  begin
    insert into public.svc_orders(code, resident_id, service_id, category_id, area_id, description, is_test)
    values ('ACC092-SVC-'||substr(replace(gen_random_uuid()::text,'-',''),1,6), u, sid, cid, a, 'اختبار 092', true);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t092(name, ok, detail) values ('S5 الجلسات الداخلية مش متأثرة', err = 'NO_ERROR', err);
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, detail from _t092 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t092;
rollback;
