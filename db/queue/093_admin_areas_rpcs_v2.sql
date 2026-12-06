-- 093_admin_areas_rpcs.sql — دوال شاشة «الأماكن» في اللوحة
--
-- الخمس دوال اللي اللوحة بتناديها بالحرف. الأشكال مسطّحة (array of flat objects)
-- لأن اللوحة بتشيل أي object متداخل جوه الصف.
--
-- ملاحظات تنفيذ:
-- * كل الدوال SECURITY DEFINER وبتبدأ بـsvc_require_permission.
-- * `svc_admin_area_set_open` بترمي exception عربي عند الفشل (اللوحة بتعتبر أي رد
--   ناجح = نجاح، فمفيش `{ok:false}`).
-- * الملف مستقل: بيعمل جدول `svc_area_interest` لو مش موجود (نفس تعريف 083)،
--   فلو 093 اتنفّذ لوحده الشاشة بتشتغل.
-- * ترتيب: 093 بعد 072 وبعد 083. ولو 072 أو 083 اتنفّذوا بعده هيرجّعوا الشكل
--   القديم — الملفين اتعدّلوا لشكل 093 عشان الترتيب ميفرقش.

begin;

-- ---------------------------------------------------------------------------
-- 0) جدول الاهتمام (زي 083 بالحرف — idempotent)
-- ---------------------------------------------------------------------------
create table if not exists public.svc_area_interest (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  area_id uuid not null,
  note text,
  is_test boolean not null default false,
  created_at timestamp with time zone not null default now()
);

create unique index if not exists svc_area_interest_uq on public.svc_area_interest(user_id, area_id);
create index if not exists svc_area_interest_area_idx on public.svc_area_interest(area_id, created_at desc);

alter table public.svc_area_interest enable row level security;
drop policy if exists svc_area_interest_read_own on public.svc_area_interest;
create policy svc_area_interest_read_own on public.svc_area_interest for select to authenticated
  using (user_id = auth.uid());
grant select on public.svc_area_interest to authenticated;

-- ---------------------------------------------------------------------------
-- 1) فحص الشجرة — array من الصفوف
--    [{issue, detail, area_name, village_name, governorate_name, area_id, count}]
-- ---------------------------------------------------------------------------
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

-- ---------------------------------------------------------------------------
-- 2) حالة كل المناطق — array من الصفوف
--    [{id, name_ar, is_open, providers_count, interest_count, message,
--      governorate_name, orders_count}]
-- ---------------------------------------------------------------------------
create or replace function public.svc_area_open_status()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', a.id,
      'name_ar', a.name_ar,
      'is_open', a.is_open,
      'providers_count', coalesce(pc.n, 0),
      'interest_count', coalesce(ic.n, 0),
      'message', case when a.is_open then null
                      else 'لسه مشينا في المكان ده. سجّل اهتمامك وهنبلغك أول ما مزوّدين يشتغلوا فيه.' end,
      'governorate_name', g.name_ar,
      'orders_count', coalesce(oc.n, 0))
      order by g.sort, g.name_ar, a.sort, a.name_ar)
    from public.svc_areas a
    left join public.svc_governorates g on g.id = a.governorate_id
    left join lateral (
      select count(*) as n
        from public.svc_providers p
       where p.verification_status = 'approved' and p.is_available and not p.is_test
         and (p.area_id = a.id
              or p.village_id in (select v.id from public.svc_villages v where v.area_id = a.id))) pc on true
    left join lateral (
      select count(*) as n from public.svc_area_interest i where i.area_id = a.id) ic on true
    left join lateral (
      select count(*) as n from public.svc_orders o
       where (o.area_id = a.id
              or o.village_id in (select v.id from public.svc_villages v where v.area_id = a.id))) oc on true
   where not a.is_test
     and a.kind in ('markaz', 'city')), '[]'::jsonb);
end $function$;

-- ---------------------------------------------------------------------------
-- 3) فتح/قفل منطقة (أدمن) — بترمي exception عربي عند الفشل
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_area_set_open(p_area uuid, p_open boolean, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  a public.svc_areas;
  v_before jsonb;
  v_villages int := 0;
begin
  perform public.svc_require_permission('places.write');

  select * into a from public.svc_areas where id = p_area;
  if a is null then
    raise exception 'المنطقة مش موجودة' using errcode = 'P0001';
  end if;
  if p_open is null then
    raise exception 'لازم تحدد الحالة: فتح ولا قفل' using errcode = 'P0001';
  end if;

  v_before := jsonb_build_object('is_open', a.is_open);

  update public.svc_areas set is_open = p_open where id = a.id;

  -- القرى بتتبع مركزها: قفل المركز بيقفل قراه، وفتحه بيفتحها
  update public.svc_villages set is_open = p_open where area_id = a.id;
  get diagnostics v_villages = row_count;

  perform public.svc_audit_write('area_set_open', 'svc_areas', a.id::text, v_before,
    jsonb_build_object('is_open', p_open, 'villages_updated', v_villages),
    nullif(btrim(coalesce(p_reason, '')), ''));

  return jsonb_build_object(
    'ok', true,
    'area_id', a.id,
    'name_ar', a.name_ar,
    'is_open', p_open,
    'villages_updated', v_villages);
end $function$;

-- ---------------------------------------------------------------------------
-- 4) قفل تلقائي للمناطق اللي مفيهاش ولا مزوّد نشط — array من الصفوف
--    [{area_id, name_ar, governorate_name, providers_count, last_seen,
--      will_close, message}]
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_areas_autoclose(p_dry_run boolean default true)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  r record;
  v_rows jsonb := '[]'::jsonb;
  v_closed int := 0;
begin
  perform public.svc_require_permission('places.write');

  for r in
    select a.id, a.name_ar, a.is_open, g.name_ar as gov,
           coalesce(pc.n, 0) as providers,
           greatest(pc.last_seen, oc.last_seen) as last_seen
      from public.svc_areas a
      left join public.svc_governorates g on g.id = a.governorate_id
      left join lateral (
        select count(*) as n, max(p.updated_at) as last_seen
          from public.svc_providers p
         where p.verification_status = 'approved' and not p.is_test
           and (p.area_id = a.id
                or p.village_id in (select v.id from public.svc_villages v where v.area_id = a.id))) pc on true
      left join lateral (
        select max(o.created_at) as last_seen
          from public.svc_orders o
         where o.area_id = a.id
            or o.village_id in (select v.id from public.svc_villages v where v.area_id = a.id)) oc on true
     where not a.is_test and a.kind in ('markaz', 'city')
     order by g.sort, g.name_ar, a.sort, a.name_ar
  loop
    v_rows := v_rows || jsonb_build_object(
      'area_id', r.id,
      'name_ar', r.name_ar,
      'governorate_name', r.gov,
      'providers_count', r.providers,
      'last_seen', r.last_seen,
      'will_close', (r.is_open and r.providers = 0),
      'message', case
                   when not r.is_open then 'مقفولة بالفعل'
                   when r.providers > 0 then null
                   else 'هتتقفل: مفيهاش ولا مزوّد نشط'
                 end);

    if r.is_open and r.providers = 0 and not p_dry_run then
      update public.svc_areas set is_open = false where id = r.id;
      update public.svc_villages set is_open = false where area_id = r.id;
      v_closed := v_closed + 1;
    end if;
  end loop;

  if not p_dry_run and v_closed > 0 then
    perform public.svc_audit_write('areas_autoclose', 'svc_areas', null, null,
      jsonb_build_object('closed', v_closed), null);
  end if;

  return v_rows;
end $function$;

-- ---------------------------------------------------------------------------
-- 5) عدد المزوّدين لكل منطقة — array من الصفوف
--    [{area_id, name_ar, governorate_name, providers_count, is_open}]
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_providers_per_area()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  perform public.svc_require_permission('places.read');
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'area_id', a.id,
      'name_ar', a.name_ar,
      'governorate_name', g.name_ar,
      'providers_count', coalesce(pc.n, 0),
      'is_open', a.is_open)
      order by coalesce(pc.n, 0) desc, g.sort, a.name_ar)
    from public.svc_areas a
    left join public.svc_governorates g on g.id = a.governorate_id
    left join lateral (
      select count(distinct p.id) as n
        from public.svc_providers p
       where p.verification_status = 'approved' and not p.is_test
         and (p.area_id = a.id
              or p.village_id in (select v.id from public.svc_villages v where v.area_id = a.id))) pc on true
   where not a.is_test and a.kind in ('markaz', 'city')), '[]'::jsonb);
end $function$;

-- ---------------------------------------------------------------------------
-- الصلاحيات
-- ---------------------------------------------------------------------------
grant execute on function public.svc_areas_tree_audit() to authenticated;
grant execute on function public.svc_area_open_status() to authenticated;
grant execute on function public.svc_admin_area_set_open(uuid, boolean, text) to authenticated;
grant execute on function public.svc_admin_areas_autoclose(boolean) to authenticated;
grant execute on function public.svc_admin_providers_per_area() to authenticated;

-- دوال الأدمن مش متاحة لـpublic/anon (الافتراضي في Postgres بيسند EXECUTE لـPUBLIC)
revoke all on function public.svc_admin_area_set_open(uuid, boolean, text) from public;
revoke all on function public.svc_admin_areas_autoclose(boolean) from public;
revoke all on function public.svc_admin_providers_per_area() from public;
revoke all on function public.svc_areas_tree_audit() from public;

commit;
