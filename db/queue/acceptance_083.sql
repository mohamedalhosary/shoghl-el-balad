-- acceptance_083.sql — 6 بنود قبول للمناطق المفتوحة/المقفولة
begin;
create temp table _t083(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  u uuid := '11111111-1111-1111-1111-111111111101';
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  a uuid; v uuid; r jsonb; err text; n int;
begin
  select id into a from public.svc_areas where kind in ('markaz','city') and not is_test order by name_ar limit 1;
  select id into v from public.svc_villages where area_id = a and is_active limit 1;
  if a is null then
    insert into _t083(name, ok, detail) values ('كل البنود', null, 'SKIP: مفيش مناطق');
    return;
  end if;

  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);

  -- S1 حالة المنطقة (شكل 093: array مسطّح لكل المراكز)
  r := public.svc_area_open_status();
  insert into _t083(name, ok, detail) values ('S1 svc_area_open_status() بترجّع صف لكل مركز',
    jsonb_typeof(r) = 'array'
    and jsonb_array_length(r) > 0
    and exists (select 1 from jsonb_array_elements(r) x
                 where x->>'id' = a::text and (x->>'providers_count') is not null),
    'rows=' || jsonb_array_length(r));

  -- S2 قرية بترجع للمركز
  if v is null then
    insert into _t083(name, ok, detail) values ('S2 القرية بترجع لمركزها', null, 'SKIP: مفيش قرى');
  else
    r := public.svc_area_open_status(v);
    insert into _t083(name, ok, detail) values ('S2 طلب حالة قرية بيرجع لمركزها',
      (r->>'ok')::boolean and (r->>'area_id') = a::text, r::text);
  end if;

  -- S3 تسجيل اهتمام
  r := public.svc_area_interest_register(a, 'محتاجين سباك');
  insert into _t083(name, ok, detail) values ('S3 تسجيل الاهتمام بينجح ومرة واحدة بس',
    (r->>'ok')::boolean and (select count(*) from public.svc_area_interest where user_id = u and area_id = a) = 1, r::text);

  -- S4 منطقة غلط
  r := public.svc_area_interest_register(gen_random_uuid(), null);
  insert into _t083(name, ok, detail) values ('S4 منطقة مش موجودة بترفض',
    (r->>'ok')::boolean = false and (r->>'error') = 'invalid_area', r->>'error');

  -- S5 مستخدم عادي ميقدرش يقفل/يفتح
  begin
    perform public.svc_admin_area_set_open(a, false, 'اختبار');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t083(name, ok, detail) values ('S5 مستخدم عادي ميقدرش يفتح/يقفل منطقة', err <> 'NO_ERROR', err);

  -- S6 الأدمن: قفل + تدقيق + تقرير + قفل تلقائي dry-run
  perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
  r := public.svc_admin_area_set_open(a, false, 'اختبار 083');
  insert into _t083(name, ok, detail) values ('S6a الأدمن بيقفل المنطقة والتدقيق بيتسجل',
    (r->>'ok')::boolean
    and (select is_open from public.svc_areas where id = a) = false
    and exists (select 1 from public.svc_audit where action = 'area_set_open' and entity_id = a::text), r::text);

  n := (select count(*) from public.svc_areas where kind in ('markaz','city') and not is_test and is_open);
  r := public.svc_admin_areas_autoclose(true);
  insert into _t083(name, ok, detail) values ('S6b القفل التلقائي dry-run مبيغيّرش حاجة',
    jsonb_typeof(r) = 'array'
    and (select count(*) from public.svc_areas where kind in ('markaz','city') and not is_test and is_open) = n,
    'before='||n||' rows='||jsonb_array_length(r)||' will_close='||
      (select count(*) from jsonb_array_elements(r) x where (x->>'will_close')::boolean));

  r := public.svc_admin_providers_per_area();
  insert into _t083(name, ok, detail) values ('S6c تقرير المزوّدين لكل مركز بيرجّع صفوف',
    jsonb_array_length(r) >= 1, 'areas='||jsonb_array_length(r));
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, detail from _t083 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t083;
rollback;
