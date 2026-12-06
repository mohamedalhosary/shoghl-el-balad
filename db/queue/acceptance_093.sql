-- acceptance_093.sql — 8 بنود قبول لدوال شاشة «الأماكن» (093)
begin;
create temp table _t093(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  u uuid := '11111111-1111-1111-1111-111111111101';
  a uuid; a2 uuid; r jsonb; err text; n_before int; n_after int; k text;
begin
  select id into a from public.svc_areas where kind in ('markaz','city') and not is_test order by name_ar limit 1;
  select id into a2 from public.svc_areas where kind in ('markaz','city') and not is_test and id <> a order by name_ar limit 1;

  -- S1 الدوال الخمسة موجودة بالتوقيعات الصحيحة
  insert into _t093(name, ok, detail) values ('S1 الخمس دوال موجودة بتوقيعاتها وبترجّع jsonb',
    (select count(*) from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
      where ns.nspname = 'public' and p.proname in
        ('svc_areas_tree_audit','svc_area_open_status','svc_admin_area_set_open',
         'svc_admin_areas_autoclose','svc_admin_providers_per_area')
        and p.prorettype = 'jsonb'::regtype) >= 5
    and to_regprocedure('public.svc_areas_tree_audit()') is not null
    and to_regprocedure('public.svc_area_open_status()') is not null
    and to_regprocedure('public.svc_admin_area_set_open(uuid,boolean,text)') is not null
    and to_regprocedure('public.svc_admin_areas_autoclose(boolean)') is not null
    and to_regprocedure('public.svc_admin_providers_per_area()') is not null,
    'ok');

  if a is null then
    insert into _t093(name, ok, detail) values ('باقي البنود', null, 'SKIP: مفيش مراكز في القاعدة');
    return;
  end if;

  perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);

  -- S2 فحص الشجرة: array من صفوف مسطّحة بالمفاتيح السبعة
  r := public.svc_areas_tree_audit();
  insert into _t093(name, ok, detail) values ('S2 svc_areas_tree_audit() array مسطّح بالمفاتيح السبعة',
    jsonb_typeof(r) = 'array'
    and not exists (
      select 1 from jsonb_array_elements(r) x
       where not (x ? 'issue' and x ? 'detail' and x ? 'area_name' and x ? 'village_name'
                  and x ? 'governorate_name' and x ? 'area_id' and x ? 'count'))
    and not exists (
      select 1 from jsonb_array_elements(r) x
       where jsonb_typeof(x->'area_name') = 'object' or jsonb_typeof(x->'count') = 'object'),
    'issues=' || jsonb_array_length(r) || ' kinds=' ||
      coalesce((select string_agg(distinct x->>'issue', ' | ') from jsonb_array_elements(r) x), '—'));

  -- S3 حالة المناطق: صف لكل مركز بالمفاتيح
  r := public.svc_area_open_status();
  insert into _t093(name, ok, detail) values ('S3 svc_area_open_status() صف لكل مركز غير تجريبي',
    jsonb_typeof(r) = 'array'
    and jsonb_array_length(r) = (select count(*) from public.svc_areas
                                  where not is_test and kind in ('markaz','city'))
    and not exists (
      select 1 from jsonb_array_elements(r) x
       where not (x ? 'id' and x ? 'name_ar' and x ? 'is_open' and x ? 'providers_count'
                  and x ? 'interest_count' and x ? 'message' and x ? 'governorate_name')),
    'rows=' || jsonb_array_length(r));

  -- S4 منطقة مش موجودة = exception عربي
  begin
    perform public.svc_admin_area_set_open(gen_random_uuid(), false);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t093(name, ok, detail) values ('S4 منطقة مش موجودة بترمي exception عربي',
    err <> 'NO_ERROR' and err like '%مش موجودة%', err);

  -- S5 قفل/فتح + تدقيق + القرى بتتبع المركز
  r := public.svc_admin_area_set_open(a, false, 'اختبار 093');
  insert into _t093(name, ok, detail) values ('S5a الأدمن بيقفل المركز والتدقيق بيتسجل',
    (r->>'ok')::boolean
    and (select is_open from public.svc_areas where id = a) = false
    and exists (select 1 from public.svc_audit where action = 'area_set_open' and entity_id = a::text),
    r::text);

  insert into _t093(name, ok, detail) values ('S5b قرى المركز اتبعتت في القفل',
    (select count(*) from public.svc_villages where area_id = a and is_open) = 0
    and (r->>'villages_updated')::int = (select count(*) from public.svc_villages where area_id = a),
    'villages_updated=' || coalesce(r->>'villages_updated','?'));

  r := public.svc_admin_area_set_open(a, true, 'اختبار 093 رجوع');
  insert into _t093(name, ok, detail) values ('S5c الفتح بيرجّع الحالة الجديدة',
    (r->>'is_open')::boolean and (select is_open from public.svc_areas where id = a), r::text);

  -- S6 قفل تلقائي: dry-run مبيغيّرش + will_close متسقة
  n_before := (select count(*) from public.svc_areas where not is_test and kind in ('markaz','city') and is_open);
  r := public.svc_admin_areas_autoclose(true);
  n_after := (select count(*) from public.svc_areas where not is_test and kind in ('markaz','city') and is_open);
  insert into _t093(name, ok, detail) values ('S6a القفل التلقائي dry-run مبيغيّرش حاجة',
    jsonb_typeof(r) = 'array' and n_before = n_after,
    'before=' || n_before || ' after=' || n_after || ' rows=' || jsonb_array_length(r));

  insert into _t093(name, ok, detail) values ('S6b will_close = (مفتوحة و مفيش مزوّدين)',
    not exists (
      select 1 from jsonb_array_elements(r) x
       where (x->>'will_close')::boolean
         and ((x->>'providers_count')::int > 0 or (select is_open from public.svc_areas where id = (x->>'area_id')::uuid) = false)),
    'will_close=' || (select count(*) from jsonb_array_elements(r) x where (x->>'will_close')::boolean));

  -- S7 تقرير المزوّدين لكل مركز
  r := public.svc_admin_providers_per_area();
  insert into _t093(name, ok, detail) values ('S7 svc_admin_providers_per_area() صف لكل مركز بالمفاتيح',
    jsonb_typeof(r) = 'array'
    and jsonb_array_length(r) = (select count(*) from public.svc_areas where not is_test and kind in ('markaz','city'))
    and not exists (
      select 1 from jsonb_array_elements(r) x
       where not (x ? 'area_id' and x ? 'name_ar' and x ? 'governorate_name'
                  and x ? 'providers_count' and x ? 'is_open')),
    'rows=' || jsonb_array_length(r));

  -- S8 الصلاحيات: anon مالوش وصول لدوال الأدمن
  insert into _t093(name, ok, detail) values ('S8 anon مالوش execute على دوال الأدمن',
    not has_function_privilege('anon', 'public.svc_admin_area_set_open(uuid,boolean,text)', 'execute')
    and not has_function_privilege('anon', 'public.svc_admin_areas_autoclose(boolean)', 'execute')
    and not has_function_privilege('anon', 'public.svc_admin_providers_per_area()', 'execute'),
    'checked');

  -- S9 مستخدم عادي ميقدرش يفتح/يقفل
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
  begin
    perform public.svc_admin_area_set_open(a, false, 'اختبار 093 مستخدم');
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t093(name, ok, detail) values ('S9 مستخدم عادي ميقدرش يفتح/يقفل منطقة',
    err <> 'NO_ERROR', left(err, 120));
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, left(detail, 160) detail
  from _t093 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t093;
rollback;
