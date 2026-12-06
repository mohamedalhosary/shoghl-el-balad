-- 072_areas_search_and_tree.sql (v2)
-- شاشة اختيار المكان: بحث موحّد + شجرة مستوى مستوى + فحص سلامة الشجرة
--
-- ⚠ إصلاح في v2: الدالة `svc_area_search` كانت بتقرا عمودين `name_norm` على `svc_areas`
-- و`svc_villages` مش موجودين في الجدولين أصلاً (الـbaseline مفيهوش العمود ده)،
-- فكانت هتفشل وقت الإنشاء بـ "column name_norm does not exist".
-- الكتلة الجاية بتضيف العمودين وبتعبّيهم وبتحدّثهم بتريجر مع كل تغيير في الاسم.
--
-- ملاحظة: العزبة موجودة في القاعدة بالاسم `izba` (مش `ezba`). سايب `izba` هو القيمة المخزّنة،
-- وضفت `ezba` كمرادف مقبول في الـCHECK عشان مفيش عميل يتكسر.

-- ٠) أعمدة الاسم المطبّع (idempotent — مأمونة لو الملف اتنفّذ أكتر من مرة)
alter table public.svc_areas add column if not exists name_norm text;
alter table public.svc_villages add column if not exists name_norm text;

update public.svc_areas set name_norm = public.svc_norm_ar(name_ar) where name_norm is null;
update public.svc_villages set name_norm = public.svc_norm_ar(name_ar) where name_norm is null;

create index if not exists svc_areas_name_norm_trgm on public.svc_areas using gin (name_norm gin_trgm_ops);
create index if not exists svc_villages_name_norm_trgm on public.svc_villages using gin (name_norm gin_trgm_ops);

create or replace function public.svc_areas_name_norm_trg()
returns trigger
language plpgsql
as $function$
begin
  new.name_norm := public.svc_norm_ar(new.name_ar);
  return new;
end $function$;

create or replace function public.svc_villages_name_norm_trg()
returns trigger
language plpgsql
as $function$
begin
  new.name_norm := public.svc_norm_ar(new.name_ar);
  return new;
end $function$;

drop trigger if exists svc_areas_name_norm on public.svc_areas;
create trigger svc_areas_name_norm before insert or update of name_ar on public.svc_areas
  for each row execute function public.svc_areas_name_norm_trg();

drop trigger if exists svc_villages_name_norm on public.svc_villages;
create trigger svc_villages_name_norm before insert or update of name_ar on public.svc_villages
  for each row execute function public.svc_villages_name_norm_trg();

-- 072_areas_search_and_tree.sql — شاشة اختيار المكان: بحث موحّد + شجرة مستوى مستوى + فحص سلامة الشجرة
-- ملاحظة: العزبة موجودة في القاعدة بالاسم `izba` (مش `ezba`). سايب `izba` هو القيمة المخزّنة،
-- وضفت `ezba` كمرادف مقبول في الـCHECK عشان مفيش عميل يتكسر.

alter table public.svc_areas drop constraint if exists svc_areas_kind_check;
alter table public.svc_areas add constraint svc_areas_kind_check
  check (kind = any (array['governorate','markaz','city','izba','ezba','district','neighborhood']));

alter table public.svc_villages drop constraint if exists svc_villages_kind_check;
alter table public.svc_villages add constraint svc_villages_kind_check
  check (kind = any (array['village','izba','ezba','hamlet','neighborhood']));

-- ١) بحث موحّد: محافظات + مراكز/مدن/أحياء + قرى/عزب، بمسار كامل، بحث عربي مطبّع
create or replace function public.svc_area_search(p_query text, p_limit integer default 20)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare q text; qn text;
begin
  q := btrim(coalesce(p_query, ''));
  if q = '' then return '[]'::jsonb; end if;
  qn := public.svc_norm_ar(q);

  return coalesce((select jsonb_agg(t order by t.rank, t.path) from (
    -- المحافظات
    select g.id, g.name_ar as name, 'governorate'::text as kind, g.name_ar as path,
           case when public.svc_norm_ar(g.name_ar) = qn then 0 else 1 end as rank
      from public.svc_governorates g
     where public.svc_norm_ar(g.name_ar) like '%' || qn || '%'
    union all
    -- المناطق (مركز/مدينة/حي/عزبة)
    select a.id, a.name_ar as name, a.kind,
           g.name_ar || ' › ' || coalesce(pa.name_ar || ' › ', '') || a.name_ar as path,
           case when coalesce(a.name_norm, public.svc_norm_ar(a.name_ar)) = qn then 0 else 1 end as rank
      from public.svc_areas a
      join public.svc_governorates g on g.id = a.governorate_id
      left join public.svc_areas pa on pa.id = a.parent_area_id
     where coalesce(a.name_norm, public.svc_norm_ar(a.name_ar)) like '%' || qn || '%'
    union all
    -- القرى والعزب
    select v.id, v.name_ar as name, v.kind,
           g.name_ar || ' › ' || a.name_ar || ' › ' || coalesce(pv.name_ar || ' › ', '') || v.name_ar as path,
           case when coalesce(v.name_norm, public.svc_norm_ar(v.name_ar)) = qn then 0 else 1 end as rank
      from public.svc_villages v
      join public.svc_areas a on a.id = v.area_id
      join public.svc_governorates g on g.id = a.governorate_id
      left join public.svc_villages pv on pv.id = v.parent_village_id
     where coalesce(v.name_norm, public.svc_norm_ar(v.name_ar)) like '%' || qn || '%'
  ) t limit greatest(coalesce(p_limit,20), 1)), '[]'::jsonb);
end $function$;

-- ٢) شجرة: الأبناء المباشرين لمستوى واحد (p_parent = null → المحافظات)
create or replace function public.svc_areas_tree(p_parent uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  if p_parent is null then
    return coalesce((select jsonb_agg(jsonb_build_object(
      'id', g.id, 'name', g.name_ar, 'kind', 'governorate',
      'children_count', (select count(*) from public.svc_areas a where a.governorate_id = g.id and a.is_active)
    ) order by g.name_ar) from public.svc_governorates g where g.is_active), '[]'::jsonb);
  end if;

  if exists (select 1 from public.svc_governorates g where g.id = p_parent) then
    return coalesce((select jsonb_agg(jsonb_build_object(
      'id', a.id, 'name', a.name_ar, 'kind', a.kind,
      'children_count', (select count(*) from public.svc_villages v where v.area_id = a.id and v.is_active)
                      + (select count(*) from public.svc_areas ca where ca.parent_area_id = a.id and ca.is_active)
    ) order by a.name_ar) from public.svc_areas a
      where a.governorate_id = p_parent and a.parent_area_id is null and a.is_active), '[]'::jsonb);
  end if;

  if exists (select 1 from public.svc_areas a where a.id = p_parent) then
    return coalesce((select jsonb_agg(x order by x->>'name') from (
      select jsonb_build_object('id', ca.id, 'name', ca.name_ar, 'kind', ca.kind,
             'children_count', (select count(*) from public.svc_villages v where v.area_id = ca.id and v.is_active)) as x
        from public.svc_areas ca where ca.parent_area_id = p_parent and ca.is_active
      union all
      select jsonb_build_object('id', v.id, 'name', v.name_ar, 'kind', v.kind,
             'children_count', (select count(*) from public.svc_villages cv where cv.parent_village_id = v.id and cv.is_active)) as x
        from public.svc_villages v where v.area_id = p_parent and v.parent_village_id is null and v.is_active
    ) t), '[]'::jsonb);
  end if;

  if exists (select 1 from public.svc_villages v where v.id = p_parent) then
    return coalesce((select jsonb_agg(jsonb_build_object(
      'id', v.id, 'name', v.name_ar, 'kind', v.kind, 'children_count', 0
    ) order by v.name_ar) from public.svc_villages v where v.parent_village_id = p_parent and v.is_active), '[]'::jsonb);
  end if;

  return '[]'::jsonb;
end $function$;

-- ٣) فحص سلامة الشجرة (قبل زرع أي CSV)
create or replace function public.svc_areas_tree_audit()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  return jsonb_build_object(
    'villages_without_area', coalesce((select jsonb_agg(jsonb_build_object('id', v.id, 'name', v.name_ar))
        from public.svc_villages v where v.area_id is null), '[]'::jsonb),
    'areas_without_governorate', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name_ar))
        from public.svc_areas a where a.governorate_id is null), '[]'::jsonb),
    'duplicate_area_names', coalesce((select jsonb_agg(jsonb_build_object('governorate_id', governorate_id, 'name', name_ar, 'n', n))
        from (select a.governorate_id, a.name_ar, count(*) n from public.svc_areas a
               group by 1,2 having count(*) > 1) d), '[]'::jsonb),
    'duplicate_village_names', coalesce((select jsonb_agg(jsonb_build_object('area_id', area_id, 'name', name_ar, 'n', n))
        from (select v.area_id, v.name_ar, count(*) n from public.svc_villages v
               group by 1,2 having count(*) > 1) d), '[]'::jsonb),
    'counts', jsonb_build_object(
      'governorates', (select count(*) from public.svc_governorates),
      'areas', (select count(*) from public.svc_areas),
      'villages', (select count(*) from public.svc_villages))
  );
end $function$;

grant execute on function public.svc_area_search(text, integer) to anon, authenticated;
grant execute on function public.svc_areas_tree(uuid) to anon, authenticated;
grant execute on function public.svc_areas_tree_audit() to authenticated;
