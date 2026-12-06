-- 081_single_role_enforcement.sql — الحساب بدور واحد (عميل أو مزوّد) ويفرض على مستوى القاعدة
--
-- ⚠ شغّل `db/ops/role_repair.sql` (الجزء أ للتقرير، والجزء ب للإصلاح) **قبل** الملف ده.
--    الملف ده بيقف بالعافية لو فيه حساب مزوّد دوره في svc_profiles مش provider،
--    عشان متحصلش وقفة مفاجئة للمزوّدين الموجودين.
--
-- الأسماء المخزّنة في القاعدة: 'resident' (العميل) / 'provider' / 'admin'.
-- المنتج بيقول «customer»، وده مرادف مقبول في الدوال الجديدة وبيتحوّل لـ'resident' في التخزين.
-- سبب عدم التغيير: عشرات الاستعلامات في الـbaseline بتفلتر `role = 'resident'`
-- (عدّادات اللوحة، فلتر جمهور الإشعارات) وتغيير القيمة يكسرها كلها.
--
-- مفيش دالة موجودة اتغيّر توقيعها. `svc_ensure_profile` اتغيّر **جسمها** فقط
-- (نفس التوقيع ونفس شكل الرد) وبيوقف إنشاء بروفايل جديد من غير دور.

begin;

-- ---------------------------------------------------------------------------
-- 1) مساعدات الدور
-- ---------------------------------------------------------------------------
create or replace function public.svc_role_canon(p text)
returns text
language sql
immutable
as $function$
  select case lower(btrim(coalesce(p, '')))
           when 'customer' then 'resident'
           when 'client'   then 'resident'
           when 'resident' then 'resident'
           when 'provider' then 'provider'
           else null
         end;
$function$;

create or replace function public.svc_profile_role(p_user uuid default null)
returns text
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
  select pf.role from public.svc_profiles pf where pf.user_id = coalesce(p_user, auth.uid());
$function$;

create or replace function public.svc_require_role(p_role text)
returns void
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_need text := public.svc_role_canon(p_role);
  v_have text;
begin
  if auth.uid() is null then
    raise exception 'لازم تسجل دخول' using errcode = 'P0001';
  end if;
  v_have := public.svc_profile_role(auth.uid());
  if v_have is null then
    raise exception 'لازم تختار دورك الأول (عميل أو مزوّد)' using errcode = 'P0001';
  end if;
  if v_need is not null and v_have <> v_need then
    if v_need = 'provider' then
      raise exception 'الحساب ده حساب عميل — الحاجات دي للمزوّدين بس. لو عايز تبقى مزوّد ابعت طلب تغيير الدور.', 'P0001';
    else
      raise exception 'الحساب ده حساب مزوّد — الحاجات دي للعملاء بس. لو عايز تبقى عميل ابعت طلب تغيير الدور.', 'P0001';
    end if;
  end if;
end $function$;

create or replace function public.svc_require_provider()
returns void language sql stable security definer set search_path to 'public', 'pg_temp'
as $function$ select public.svc_require_role('provider'); $function$;

create or replace function public.svc_require_customer()
returns void language sql stable security definer set search_path to 'public', 'pg_temp'
as $function$ select public.svc_require_role('customer'); $function$;

-- ---------------------------------------------------------------------------
-- 2) التسجيل بدور إلزامي (دالة جديدة — svc_ensure_profile مش بتاخد دور)
-- ---------------------------------------------------------------------------
create or replace function public.svc_register_role(p_role text, p_name text default null, p_phone text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  v_role text := public.svc_role_canon(p_role);
  v_have text;
  p public.svc_profiles;
begin
  if uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated', 'message', 'لازم تسجل دخول الأول');
  end if;
  if btrim(coalesce(p_role, '')) = '' then
    return jsonb_build_object('ok', false, 'error', 'role_required', 'message', 'لازم تختار: عميل ولا مزوّد');
  end if;
  if v_role is null then
    return jsonb_build_object('ok', false, 'error', 'invalid_role', 'message', 'الدور لازم يكون عميل (customer) أو مزوّد (provider)');
  end if;

  select * into p from public.svc_profiles where user_id = uid;
  if p is not null then
    if p.role = 'admin' then
      return jsonb_build_object('ok', false, 'error', 'admin_account', 'message', 'حساب الإدارة مش بيتسجل من هنا');
    end if;
    if p.role <> v_role then
      return jsonb_build_object('ok', false, 'error', 'role_locked', 'current_role', p.role,
                                'message', 'الدور بيتحدد مرة واحدة — ابعت طلب تغيير دور لو محتاج');
    end if;
    update public.svc_profiles
       set full_name = case when coalesce(p_name, '') <> '' then p_name else full_name end,
           phone = coalesce(p_phone, phone),
           updated_at = now()
     where user_id = uid;
    select * into p from public.svc_profiles where user_id = uid;
    return jsonb_build_object('ok', true, 'created', false, 'role', p.role, 'profile', to_jsonb(p));
  end if;

  insert into public.svc_profiles(user_id, full_name, phone, role)
  values (uid, coalesce(p_name, ''), p_phone, v_role)
  returning * into p;

  return jsonb_build_object('ok', true, 'created', true, 'role', p.role, 'profile', to_jsonb(p));
end $function$;

-- ---------------------------------------------------------------------------
-- 3) svc_ensure_profile: نفس التوقيع، بس مش بيعمل بروفايل جديد من غير دور
--    (حماية: لو التعريف الحي اتغيّر قبل كده، الملف بيقف بدل ما يدوس عليه)
-- ---------------------------------------------------------------------------
do $$
begin
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = 'svc_ensure_profile'
       and p.prosrc like '%insert into public.svc_profiles(user_id, full_name, phone)%') then
    raise exception 'توقفت: تعريف svc_ensure_profile الحي مش زي المتوقع — راجع قبل التطبيق';
  end if;
end $$;

create or replace function public.svc_ensure_profile(p_name text default null, p_phone text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare uid uuid := auth.uid(); p public.svc_profiles;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.svc_profiles where user_id = uid) then
    raise exception 'اختار دورك الأول (عميل أو مزوّد) قبل ما نكمل' using errcode = 'P0001';
  end if;
  update public.svc_profiles
     set full_name = case when coalesce(p_name,'') <> '' then p_name else public.svc_profiles.full_name end,
         phone = coalesce(p_phone, public.svc_profiles.phone), updated_at = now()
   where user_id = uid;
  select * into p from public.svc_profiles where user_id = uid;
  return to_jsonb(p);
end $function$;

-- ---------------------------------------------------------------------------
-- 4) طلبات تغيير الدور
-- ---------------------------------------------------------------------------
create table if not exists public.svc_role_change_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  current_role text,
  requested_role text not null,
  reason text,
  status text not null default 'pending',
  reviewed_by uuid,
  reviewed_at timestamp with time zone,
  review_reason text,
  is_test boolean not null default false,
  created_at timestamp with time zone not null default now()
);

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'svc_role_change_requests_status_chk') then
    alter table public.svc_role_change_requests add constraint svc_role_change_requests_status_chk
      check (status in ('pending','approved','rejected'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'svc_role_change_requests_role_chk') then
    alter table public.svc_role_change_requests add constraint svc_role_change_requests_role_chk
      check (requested_role in ('resident','provider'));
  end if;
end $$;

create unique index if not exists svc_role_change_requests_one_pending
  on public.svc_role_change_requests(user_id) where status = 'pending';
create index if not exists svc_role_change_requests_status_idx
  on public.svc_role_change_requests(status, created_at desc);

alter table public.svc_role_change_requests enable row level security;
drop policy if exists svc_role_change_requests_read_own on public.svc_role_change_requests;
create policy svc_role_change_requests_read_own on public.svc_role_change_requests for select to authenticated
  using (user_id = auth.uid());
grant select on public.svc_role_change_requests to authenticated;

create or replace function public.svc_request_role_change(p_new_role text, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  v_new text := public.svc_role_canon(p_new_role);
  v_have text;
  v_id uuid;
begin
  if uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;
  if v_new is null then
    return jsonb_build_object('ok', false, 'error', 'invalid_role', 'message', 'الدور المطلوب لازم يكون عميل أو مزوّد');
  end if;
  v_have := public.svc_profile_role(uid);
  if v_have is null then
    return jsonb_build_object('ok', false, 'error', 'no_profile', 'message', 'اختار دورك الأول قبل ما تطلب تغييره');
  end if;
  if v_have = 'admin' then
    return jsonb_build_object('ok', false, 'error', 'admin_account');
  end if;
  if v_have = v_new then
    return jsonb_build_object('ok', false, 'error', 'same_role', 'message', 'دورك بالفعل كده');
  end if;
  if exists (select 1 from public.svc_role_change_requests r where r.user_id = uid and r.status = 'pending') then
    return jsonb_build_object('ok', false, 'error', 'already_pending', 'message', 'عندك طلب مستني المراجعة');
  end if;

  insert into public.svc_role_change_requests(user_id, current_role, requested_role, reason)
  values (uid, v_have, v_new, nullif(btrim(coalesce(p_reason, '')), ''))
  returning id into v_id;

  return jsonb_build_object('ok', true, 'request_id', v_id, 'status', 'pending',
                            'current_role', v_have, 'requested_role', v_new);
end $function$;

create or replace function public.svc_admin_role_change_review(p_id uuid, p_approve boolean, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  r public.svc_role_change_requests;
begin
  perform public.svc_require_permission('users.roles');

  select * into r from public.svc_role_change_requests where id = p_id for update;
  if r is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if r.status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', 'already_reviewed', 'status', r.status);
  end if;

  if not coalesce(p_approve, false) then
    if btrim(coalesce(p_reason, '')) = '' then
      raise exception 'سبب الرفض إلزامي' using errcode = 'P0001';
    end if;
    update public.svc_role_change_requests
       set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(), review_reason = btrim(p_reason)
     where id = p_id;
    perform public.svc_audit_write('role_change_reject', 'svc_role_change_requests', p_id::text, to_jsonb(r), null, btrim(p_reason));
    return jsonb_build_object('ok', true, 'status', 'rejected');
  end if;

  update public.svc_profiles set role = r.requested_role, updated_at = now() where user_id = r.user_id;
  update public.svc_role_change_requests
     set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(),
         review_reason = nullif(btrim(coalesce(p_reason, '')), '')
   where id = p_id;

  perform public.svc_audit_write('role_change_approve', 'svc_role_change_requests', p_id::text, to_jsonb(r),
    jsonb_build_object('user_id', r.user_id, 'role', r.requested_role), null);

  return jsonb_build_object('ok', true, 'status', 'approved', 'user_id', r.user_id, 'role', r.requested_role);
end $function$;

create or replace function public.svc_admin_role_change_requests(p_status text default 'pending', p_limit integer default 100)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  perform public.svc_require_permission('users.read');
  return coalesce((select jsonb_agg(t order by t.created_at) from (
    select r.id, r.user_id, r.current_role, r.requested_role, r.reason, r.status, r.created_at,
           r.review_reason, r.reviewed_at, pf.full_name, pf.phone
      from public.svc_role_change_requests r
      left join public.svc_profiles pf on pf.user_id = r.user_id
     where (p_status is null or r.status = p_status)
     order by r.created_at
     limit greatest(coalesce(p_limit, 100), 1)) t), '[]'::jsonb);
end $function$;

-- ---------------------------------------------------------------------------
-- 5) الفرض الصارم على مستوى الجداول
--    التريجر بيتخطى: بدون جلسة مستخدم (service_role/الوظايف الداخلية) وللأدمن.
-- ---------------------------------------------------------------------------
create or replace function public.svc_role_guard_trg()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  v_have text;
  v_need text;
  v_owner uuid;
  v_resident uuid;
  v_provider_user uuid;
begin
  if uid is null then return coalesce(new, old); end if;
  if public.svc_is_admin() then return coalesce(new, old); end if;

  v_have := public.svc_profile_role(uid);

  if tg_table_name in ('svc_provider_services', 'svc_quotes', 'svc_providers') then
    v_need := 'provider';
  elsif tg_table_name in ('svc_orders', 'svc_favorites', 'svc_reviews') then
    v_need := 'resident';
  elsif tg_table_name = 'svc_jobs' then
    v_resident := coalesce(new.resident_id, old.resident_id);
    select p.user_id into v_provider_user from public.svc_providers p where p.id = coalesce(new.provider_id, old.provider_id);
    if v_resident = uid then
      v_need := 'resident';
    elsif v_provider_user = uid then
      v_need := 'provider';
    end if;
  end if;

  if v_need is null then return coalesce(new, old); end if;

  if v_have is null then
    raise exception 'لازم تختار دورك الأول (عميل أو مزوّد)' using errcode = 'P0001';
  end if;
  if v_have <> v_need then
    if v_need = 'provider' then
      raise exception 'الحساب ده حساب عميل — الحاجات دي للمزوّدين بس. لو عايز تبقى مزوّد ابعت طلب تغيير الدور.', 'P0001';
    else
      raise exception 'الحساب ده حساب مزوّد — الحاجات دي للعملاء بس. لو عايز تبقى عميل ابعت طلب تغيير الدور.', 'P0001';
    end if;
  end if;

  return coalesce(new, old);
end $function$;

-- الجداول اللي طرف واحد بس بيكتب فيها: كل العمليات
-- الجداول المشتركة (عروض/طلبات/تقييمات): الإدخال بس، لأن الطرف التاني بيحدّث بعد كده
--   (المزوّد بيعمل عرض والعميل بيقبله، العميل بيعمل طلب والمزوّد بياخده، المزوّد بيرد على تقييم).
drop trigger if exists svc_role_guard on public.svc_provider_services;
create trigger svc_role_guard before insert or update or delete on public.svc_provider_services
  for each row execute function public.svc_role_guard_trg();

drop trigger if exists svc_role_guard on public.svc_providers;
create trigger svc_role_guard before insert or update on public.svc_providers
  for each row execute function public.svc_role_guard_trg();

drop trigger if exists svc_role_guard on public.svc_quotes;
create trigger svc_role_guard before insert on public.svc_quotes
  for each row execute function public.svc_role_guard_trg();

drop trigger if exists svc_role_guard on public.svc_orders;
create trigger svc_role_guard before insert on public.svc_orders
  for each row execute function public.svc_role_guard_trg();

drop trigger if exists svc_role_guard on public.svc_favorites;
create trigger svc_role_guard before insert or delete on public.svc_favorites
  for each row execute function public.svc_role_guard_trg();

drop trigger if exists svc_role_guard on public.svc_reviews;
create trigger svc_role_guard before insert on public.svc_reviews
  for each row execute function public.svc_role_guard_trg();

drop trigger if exists svc_role_guard on public.svc_jobs;
create trigger svc_role_guard before update on public.svc_jobs
  for each row execute function public.svc_role_guard_trg();

-- ---------------------------------------------------------------------------
-- 6) حارس أخير: مفيش حساب مزوّد بدور عميل
-- ---------------------------------------------------------------------------
do $$
declare
  n int;
begin
  select count(*) into n
    from public.svc_providers p join public.svc_profiles pf on pf.user_id = p.user_id
   where pf.role <> 'provider';
  if n > 0 then
    raise exception 'فيه % حساب مزوّد دوره في svc_profiles مش provider — شغّل db/ops/role_repair.sql الأول وبعدين رجّع الملف ده', n;
  end if;
end $$;

grant execute on function public.svc_role_canon(text) to authenticated;
grant execute on function public.svc_profile_role(uuid) to authenticated;
grant execute on function public.svc_register_role(text, text, text) to authenticated;
grant execute on function public.svc_request_role_change(text, text) to authenticated;
grant execute on function public.svc_admin_role_change_review(uuid, boolean, text) to authenticated;
grant execute on function public.svc_admin_role_change_requests(text, integer) to authenticated;

commit;
