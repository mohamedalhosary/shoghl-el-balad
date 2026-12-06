-- 080_place_suggestions.sql — اقتراح مكان من المستخدم + موافقة الأدمن
-- السبب: تغطية العزب الرسمية 8% بس، وفيه قرى مش في الجداول. المستخدم يقول «مكاني مش موجود»
-- والأدمن يوافق فيدخل الشجرة ويبقى متاح للكل.
--
-- ملاحظة هيكلية مهمة (قرار محتاج تأكيد):
--   في القاعدة، القرية بتتخزن في `svc_villages` (area_id → svc_areas)، والعزبة ممكن تكون
--   إما `svc_villages.kind='izba'` أو `svc_areas.kind='izba'`.
--   القيد `svc_areas_kind_check` **مفيهوش 'village'**، فمينفعش نحط قرية في svc_areas.
--   عشان كده:
--     kind='village' → صف جديد في `svc_villages` (area_id = المركز) و`created_village_id` بيتسجل.
--     kind='izba'    → صف جديد في `svc_areas` (kind='izba', parent_area_id = المركز) و`created_area_id` بيتسجل.
--   الاتنين بيظهروا في `svc_areas_tree` و`svc_area_search` على طول.
--
-- مفيش دالة موجودة اتغيّر توقيعها أو شكل ردّها.

begin;

-- ---------------------------------------------------------------------------
-- 1) الجدول
-- ---------------------------------------------------------------------------
create table if not exists public.svc_place_suggestions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  governorate_id uuid,
  markaz_id uuid,
  kind text not null,
  name text not null,
  name_norm text,
  note text,
  status text not null default 'pending',
  reviewed_by uuid,
  reviewed_at timestamp with time zone,
  review_reason text,
  created_area_id uuid,
  created_village_id uuid,
  is_test boolean not null default false,
  created_at timestamp with time zone not null default now()
);

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'svc_place_suggestions_kind_chk') then
    alter table public.svc_place_suggestions add constraint svc_place_suggestions_kind_chk
      check (kind in ('village','izba'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'svc_place_suggestions_status_chk') then
    alter table public.svc_place_suggestions add constraint svc_place_suggestions_status_chk
      check (status in ('pending','approved','rejected'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'svc_place_suggestions_gov_fk') then
    alter table public.svc_place_suggestions add constraint svc_place_suggestions_gov_fk
      foreign key (governorate_id) references public.svc_governorates(id) on delete set null;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'svc_place_suggestions_markaz_fk') then
    alter table public.svc_place_suggestions add constraint svc_place_suggestions_markaz_fk
      foreign key (markaz_id) references public.svc_areas(id) on delete set null;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'svc_place_suggestions_area_fk') then
    alter table public.svc_place_suggestions add constraint svc_place_suggestions_area_fk
      foreign key (created_area_id) references public.svc_areas(id) on delete set null;
  end if;
  if not exists (select 1 from pg_constraint where conname = 'svc_place_suggestions_village_fk') then
    alter table public.svc_place_suggestions add constraint svc_place_suggestions_village_fk
      foreign key (created_village_id) references public.svc_villages(id) on delete set null;
  end if;
end $$;

create index if not exists svc_place_suggestions_status_idx on public.svc_place_suggestions(status, created_at desc);
create index if not exists svc_place_suggestions_user_idx on public.svc_place_suggestions(user_id, created_at desc);
create index if not exists svc_place_suggestions_norm_idx on public.svc_place_suggestions(name_norm, markaz_id);

alter table public.svc_place_suggestions enable row level security;

drop policy if exists svc_place_suggestions_read_own on public.svc_place_suggestions;
create policy svc_place_suggestions_read_own on public.svc_place_suggestions for select to authenticated
  using (user_id = auth.uid());

grant select on public.svc_place_suggestions to authenticated;

-- ---------------------------------------------------------------------------
-- 2) اقتراح المستخدم
--    بيرفض: اسم قصير/طويل، محافظة أو مركز غلط، مكان موجود أصلاً، اقتراح مطابق معلّق،
--            وأكتر من اقتراحين معلّقين في آخر 24 ساعة.
-- ---------------------------------------------------------------------------
create or replace function public.svc_place_suggest(
  p_governorate uuid,
  p_markaz uuid,
  p_kind text,
  p_name text,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  v_name text := btrim(coalesce(p_name, ''));
  v_norm text;
  v_dup uuid;
  v_pending int;
  v_id uuid;
begin
  if uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated', 'message', 'لازم تسجل دخول الأول');
  end if;
  if p_kind is null or p_kind not in ('village','izba') then
    return jsonb_build_object('ok', false, 'error', 'invalid_kind', 'message', 'نوع المكان لازم يكون قرية أو عزبة');
  end if;
  if length(v_name) < 2 or length(v_name) > 80 then
    return jsonb_build_object('ok', false, 'error', 'invalid_name', 'message', 'اكتب اسم المكان (من حرفين لـ80 حرف)');
  end if;
  if p_governorate is null or not exists (select 1 from public.svc_governorates g where g.id = p_governorate and g.is_active) then
    return jsonb_build_object('ok', false, 'error', 'invalid_governorate', 'message', 'اختار المحافظة الأول');
  end if;
  if p_markaz is null or not exists (
       select 1 from public.svc_areas a
        where a.id = p_markaz and a.governorate_id = p_governorate and a.is_active) then
    return jsonb_build_object('ok', false, 'error', 'invalid_markaz', 'message', 'اختار المركز أو المدينة الأول');
  end if;

  v_norm := public.svc_norm_ar(v_name);

  -- موجود أصلاً في الشجرة؟
  select v.id into v_dup from public.svc_villages v
   where v.area_id = p_markaz and public.svc_norm_ar(v.name_ar) = v_norm limit 1;
  if v_dup is null then
    select a.id into v_dup from public.svc_areas a
     where public.svc_norm_ar(a.name_ar) = v_norm
       and (a.parent_area_id = p_markaz or (a.governorate_id = p_governorate and a.parent_area_id is null))
     limit 1;
  end if;
  if v_dup is not null then
    return jsonb_build_object('ok', false, 'error', 'already_exists', 'existing_id', v_dup,
                              'message', 'المكان ده موجود بالفعل — اختاره من القايمة');
  end if;

  -- اقتراح مطابق معلّق من حد تاني؟
  select s.id into v_dup from public.svc_place_suggestions s
   where s.status = 'pending' and s.name_norm = v_norm and s.kind = p_kind and s.markaz_id = p_markaz
   limit 1;
  if v_dup is not null then
    return jsonb_build_object('ok', false, 'error', 'duplicate_suggestion', 'suggestion_id', v_dup,
                              'message', 'فيه اقتراح مطابق مستني المراجعة');
  end if;

  -- الحد اليومي
  select count(*) into v_pending from public.svc_place_suggestions s
   where s.user_id = uid and s.status = 'pending' and s.created_at > now() - interval '24 hours';
  if v_pending >= 2 then
    return jsonb_build_object('ok', false, 'error', 'daily_limit', 'limit', 2,
                              'message', 'وصلت للحد: اقتراحين في اليوم — استنى ردنا على الاقتراحات اللي بعتها');
  end if;

  insert into public.svc_place_suggestions(user_id, governorate_id, markaz_id, kind, name, name_norm, note)
  values (uid, p_governorate, p_markaz, p_kind, v_name, v_norm, nullif(btrim(coalesce(p_note, '')), ''))
  returning id into v_id;

  return jsonb_build_object('ok', true, 'suggestion_id', v_id, 'status', 'pending',
                            'name', v_name, 'kind', p_kind);
end $function$;

-- ---------------------------------------------------------------------------
-- 3) اقتراحات المستخدم (شاشة «أماكن مقترحة»)
-- ---------------------------------------------------------------------------
create or replace function public.svc_my_place_suggestions(p_limit integer default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
begin
  -- الشكل ثابت: array دايماً. من غير تسجيل دخول = array فاضية (مش object)
  if uid is null then
    return '[]'::jsonb;
  end if;
  return coalesce((select jsonb_agg(t order by t.created_at desc) from (
    select s.id, s.kind, s.name, s.status, s.note, s.review_reason, s.created_at, s.reviewed_at,
           g.name_ar as governorate, a.name_ar as markaz,
           case when s.created_village_id is not null then s.created_village_id else s.created_area_id end as created_place_id,
           v.name_ar as created_village_name, ca.name_ar as created_area_name
      from public.svc_place_suggestions s
      left join public.svc_governorates g on g.id = s.governorate_id
      left join public.svc_areas a on a.id = s.markaz_id
      left join public.svc_villages v on v.id = s.created_village_id
      left join public.svc_areas ca on ca.id = s.created_area_id
     where s.user_id = uid
     order by s.created_at desc
     limit greatest(coalesce(p_limit, 50), 1)) t), '[]'::jsonb);
end $function$;

-- ---------------------------------------------------------------------------
-- 4) لوحة الأدمن: القايمة
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_place_suggestions(p_status text default 'pending', p_limit integer default 100)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  perform public.svc_require_permission('places.read');
  return coalesce((select jsonb_agg(t order by t.created_at) from (
    select s.id, s.kind, s.name, s.note, s.status, s.created_at,
           g.name_ar as governorate, a.name_ar as markaz,
           pf.full_name as by_name, pf.phone as by_phone, s.user_id,
           s.review_reason, s.reviewed_at, s.created_area_id, s.created_village_id
      from public.svc_place_suggestions s
      left join public.svc_governorates g on g.id = s.governorate_id
      left join public.svc_areas a on a.id = s.markaz_id
      left join public.svc_profiles pf on pf.user_id = s.user_id
     where (p_status is null or s.status = p_status)
     order by s.created_at
     limit greatest(coalesce(p_limit, 100), 1)) t), '[]'::jsonb);
end $function$;

-- ---------------------------------------------------------------------------
-- 5) لوحة الأدمن: موافقة/رفض
--    الموافقة بتنشئ المكان، وبتعتمد كمان أي اقتراح مطابق معلّق (نفس الاسم/النوع/المركز)
--    عشان ميبقاش فيه تكرار في الشجرة.
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_place_suggestion_review(
  p_id uuid,
  p_approve boolean,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  s public.svc_place_suggestions;
  v_slug text;
  v_try int := 0;
  v_area uuid;
  v_village uuid;
  v_merged int := 0;
  v_existing uuid;
begin
  perform public.svc_require_permission('places.write');

  select * into s from public.svc_place_suggestions where id = p_id for update;
  if s is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if s.status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', 'already_reviewed', 'status', s.status);
  end if;

  if not coalesce(p_approve, false) then
    if btrim(coalesce(p_reason, '')) = '' then
      raise exception 'سبب الرفض إلزامي' using errcode = 'P0001';
    end if;
    update public.svc_place_suggestions
       set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(), review_reason = btrim(p_reason)
     where id = p_id;
    perform public.svc_audit_write('place_suggestion_reject', 'svc_place_suggestions', p_id::text,
      to_jsonb(s), null, btrim(p_reason));
    return jsonb_build_object('ok', true, 'status', 'rejected');
  end if;

  -- المكان بقى موجود بين الموافقة والمراجعة؟ نربطه بدل ما نعمل نسخة تانية
  select v.id into v_existing from public.svc_villages v
   where v.area_id = s.markaz_id and public.svc_norm_ar(v.name_ar) = s.name_norm limit 1;
  if v_existing is null then
    select a.id into v_existing from public.svc_areas a
     where public.svc_norm_ar(a.name_ar) = s.name_norm
       and (a.parent_area_id = s.markaz_id or (a.governorate_id = s.governorate_id and a.parent_area_id is null))
     limit 1;
  end if;

  if v_existing is not null then
    if s.kind = 'village' then v_village := v_existing; else v_area := v_existing; end if;
    update public.svc_place_suggestions
       set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(),
           review_reason = coalesce(nullif(btrim(coalesce(p_reason,'')), ''), 'مطابق لمكان موجود'),
           created_area_id = v_area, created_village_id = v_village
     where id = p_id;
    perform public.svc_audit_write('place_suggestion_approve', 'svc_place_suggestions', p_id::text,
      to_jsonb(s), null, 'matched_existing');
    return jsonb_build_object('ok', true, 'status', 'approved', 'matched_existing', true,
                              'created_area_id', v_area, 'created_village_id', v_village, 'merged', 0);
  end if;

  if s.kind = 'izba' then
    loop
      v_try := v_try + 1;
      v_slug := 'sug-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 10);
      exit when not exists (select 1 from public.svc_areas a where a.governorate_id = s.governorate_id and a.slug = v_slug)
                or v_try > 5;
    end loop;
    insert into public.svc_areas(governorate_id, kind, slug, name_ar, parent_area_id, is_open, is_test)
    values (s.governorate_id, 'izba', v_slug, s.name, s.markaz_id, true, s.is_test)
    returning id into v_area;
  else
    loop
      v_try := v_try + 1;
      v_slug := 'sug-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 10);
      exit when not exists (select 1 from public.svc_villages v where v.area_id = s.markaz_id and v.slug = v_slug)
                or v_try > 5;
    end loop;
    insert into public.svc_villages(area_id, slug, name_ar, kind, is_open, is_test)
    values (s.markaz_id, v_slug, s.name, 'village', true, s.is_test)
    returning id into v_village;
  end if;

  update public.svc_place_suggestions
     set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(),
         review_reason = nullif(btrim(coalesce(p_reason, '')), ''),
         created_area_id = v_area, created_village_id = v_village
   where id = p_id;

  -- أي اقتراح مطابق معلّق بيتعتمد معاه على نفس المكان
  with m as (
    update public.svc_place_suggestions s2
       set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(),
           review_reason = 'اتعتمدت مع اقتراح مطابق',
           created_area_id = v_area, created_village_id = v_village
     where s2.status = 'pending' and s2.id <> p_id
       and s2.name_norm = s.name_norm and s2.kind = s.kind and s2.markaz_id = s.markaz_id
     returning 1
  ) select count(*) into v_merged from m;

  perform public.svc_audit_write('place_suggestion_approve', 'svc_place_suggestions', p_id::text,
    to_jsonb(s), jsonb_build_object('area_id', v_area, 'village_id', v_village, 'merged', v_merged), null);

  return jsonb_build_object('ok', true, 'status', 'approved',
                            'created_area_id', v_area, 'created_village_id', v_village,
                            'merged', v_merged);
end $function$;

grant execute on function public.svc_place_suggest(uuid, uuid, text, text, text) to authenticated;
grant execute on function public.svc_my_place_suggestions(integer) to authenticated;
grant execute on function public.svc_admin_place_suggestions(text, integer) to authenticated;
grant execute on function public.svc_admin_place_suggestion_review(uuid, boolean, text) to authenticated;

commit;
