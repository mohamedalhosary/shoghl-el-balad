-- 096_areas_audit_fix.sql — إصلاح `svc_areas_tree_audit()`: `min(uuid)` مش موجودة في Postgres
--
-- الخطأ اللي ظهر على الحي:
--   ERROR 42883: function min(uuid) does not exist
--   QUERY: select a.governorate_id, a.name_ar, count(*) as n, min(a.id) as first_id ...
--   CONTEXT: PL/pgSQL function svc_areas_tree_audit() line 36
--
-- السبب: `min()`/`max()` معرّفين على الأنواع اللي ليها مقارنة ترتيبية. `uuid` في Postgres
-- مش منها (فيه `=` بس، مفيش `<`). البديل الصح: `(array_agg(x))[1]` أو `min(x::text)::uuid`.
--
-- الملف بيلف على كل ملفات الميجريشن عندي — مفيش `min(uuid)`/`max(uuid)` تانية.
-- (اتفحص: `069`, `073`, `082`, `084`, `094` كلهم على numeric/timestamp — سليمين.)
--
-- في آخر الملف بتشتغل الدالة نفسها مرة، فلو فيها أي عيب تاني بيبان هنا مش في شاشة اللوحة.

begin;

create or replace function public.svc_areas_tree_audit()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v jsonb := '[]'::jsonb;
begin
  perform public.svc_require_permission('places.read');

  -- ١) قرى من غير مركز (احتياطي — العمود NOT NULL أصلاً)
  v := v || coalesce((
    select jsonb_agg(jsonb_build_object(
      'issue', 'قرية من غير مركز',
      'detail', 'القرية «' || v.name_ar || '» مش مربوطة بأي مركز',
      'area_name', null,
      'village_name', v.name_ar,
      'governorate_name', null,
      'area_id', null,
      'count', 1) order by v.name_ar)
    from public.svc_villages v
   where v.area_id is null and not v.is_test), '[]'::jsonb);

  -- ٢) عزبة من غير قرية أب
  v := v || coalesce((
    select jsonb_agg(jsonb_build_object(
      'issue', 'عزبة من غير قرية',
      'detail', 'العزبة «' || v.name_ar || '» في مركز «' || coalesce(a.name_ar, '؟') || '» مش مربوطة بقرية',
      'area_name', a.name_ar,
      'village_name', v.name_ar,
      'governorate_name', g.name_ar,
      'area_id', a.id,
      'count', 1) order by a.name_ar, v.name_ar)
    from public.svc_villages v
    left join public.svc_areas a on a.id = v.area_id
    left join public.svc_governorates g on g.id = a.governorate_id
   where v.kind = 'izba' and v.parent_village_id is null and not v.is_test), '[]'::jsonb);

  -- ٣) أسماء مراكز/مدن مكرّرة جوه نفس المحافظة
  v := v || coalesce((
    select jsonb_agg(jsonb_build_object(
      'issue', 'اسم مركز مكرّر',
      'detail', 'الاسم «' || d.name_ar || '» متكرر ' || d.n || ' مرات في محافظة «' || coalesce(g.name_ar, '؟') || '»',
      'area_name', d.name_ar,
      'village_name', null,
      'governorate_name', g.name_ar,
      'area_id', d.first_id,
      'count', d.n) order by g.name_ar, d.name_ar)
    from (
      select a.governorate_id, a.name_ar, count(*) as n, (array_agg(a.id))[1] as first_id
        from public.svc_areas a
       where not a.is_test
       group by a.governorate_id, a.name_ar
      having count(*) > 1) d
    left join public.svc_governorates g on g.id = d.governorate_id), '[]'::jsonb);

  -- ٤) أسماء قرى مكرّرة جوه نفس المركز
  v := v || coalesce((
    select jsonb_agg(jsonb_build_object(
      'issue', 'اسم قرية مكرّر',
      'detail', 'الاسم «' || d.name_ar || '» متكرر ' || d.n || ' مرات في مركز «' || coalesce(a.name_ar, '؟') || '»',
      'area_name', a.name_ar,
      'village_name', d.name_ar,
      'governorate_name', g.name_ar,
      'area_id', d.area_id,
      'count', d.n) order by a.name_ar, d.name_ar)
    from (
      select v.area_id, v.name_ar, count(*) as n
        from public.svc_villages v
       where not v.is_test
       group by v.area_id, v.name_ar
      having count(*) > 1) d
    left join public.svc_areas a on a.id = d.area_id
    left join public.svc_governorates g on g.id = a.governorate_id), '[]'::jsonb);

  -- ٥) مراكز/مدن من غير إحداثيات
  v := v || coalesce((
    select jsonb_agg(jsonb_build_object(
      'issue', 'إحداثيات ناقصة',
      'detail', 'المركز «' || a.name_ar || '» مفيهوش lat/lng',
      'area_name', a.name_ar,
      'village_name', null,
      'governorate_name', g.name_ar,
      'area_id', a.id,
      'count', 1) order by a.name_ar)
    from public.svc_areas a
    left join public.svc_governorates g on g.id = a.governorate_id
   where (a.lat is null or a.lng is null) and not a.is_test), '[]'::jsonb);

  -- ٦) قرى/عزب من غير إحداثيات (صف واحد لكل مركز بعدد الناقص)
  v := v || coalesce((
    select jsonb_agg(jsonb_build_object(
      'issue', 'قرى من غير إحداثيات',
      'detail', d.n || ' قرية/عزبة في مركز «' || coalesce(a.name_ar, '؟') || '» مفيهاش lat/lng',
      'area_name', a.name_ar,
      'village_name', null,
      'governorate_name', g.name_ar,
      'area_id', d.area_id,
      'count', d.n) order by a.name_ar)
    from (
      select v.area_id, count(*) as n
        from public.svc_villages v
       where (v.lat is null or v.lng is null) and not v.is_test
       group by v.area_id) d
    left join public.svc_areas a on a.id = d.area_id
    left join public.svc_governorates g on g.id = a.governorate_id), '[]'::jsonb);

  -- ٧) مراكز مفيهاش ولا قرية
  v := v || coalesce((
    select jsonb_agg(jsonb_build_object(
      'issue', 'مركز من غير قرى',
      'detail', 'المركز «' || a.name_ar || '» مفيهوش ولا قرية',
      'area_name', a.name_ar,
      'village_name', null,
      'governorate_name', g.name_ar,
      'area_id', a.id,
      'count', 0) order by a.name_ar)
    from public.svc_areas a
    left join public.svc_governorates g on g.id = a.governorate_id
   where not a.is_test
     and a.kind in ('markaz', 'city')
     and not exists (select 1 from public.svc_villages v where v.area_id = a.id and v.is_active)), '[]'::jsonb);

  return v;
end $function$;

-- نفس الصلاحيات (الملف مستقل عن 093)
grant execute on function public.svc_areas_tree_audit() to authenticated;
revoke all on function public.svc_areas_tree_audit() from public;

-- ---------------------------------------------------------------------------
-- تشغيل الدالة مرة جوه الملف: لو فيها عيب تاني، الترانزاكشن هتفشل هنا
-- ---------------------------------------------------------------------------
do $check$
declare
  n bigint;
  r jsonb;
begin
  -- الحساب التجريبي: الدالة محتاجة places.read
  perform set_config('request.jwt.claims',
    json_build_object('sub', '6157f60b-d18c-48a3-b189-a3d737cdee5d', 'role', 'authenticated')::text, true);

  begin
    r := public.svc_areas_tree_audit();
    n := jsonb_array_length(r);
    if jsonb_typeof(r) <> 'array' then
      raise exception 'الرد مش array (نوعه %)', jsonb_typeof(r);
    end if;
    raise notice 'OK: svc_areas_tree_audit رجّعت % صف', n;
  exception when others then
    if sqlerrm like '%صلاحية%' then
      raise notice 'تحذير: الحساب التجريبي مالوش places.read — الدالة اتعملت بس متجرّبتش (%). اتنفّذ select count(*) من svc_areas_tree_audit() بحساب أدمن.', sqlerrm;
    else
      raise exception 'svc_areas_tree_audit فشلت وقت التشغيل: %', sqlerrm;
    end if;
  end;
end $check$;

commit;
