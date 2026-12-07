-- =====================================================================
-- 209_signup_gate.sql
--
--   بوابة تفعيل الحساب:
--   (١) svc_profiles: account_status · verified_at · verified_by ·
--       verification_method. الحسابات الحالية تفضل active (العمود
--       بيتضاف بـdefault 'active' وبعدها الـdefault يتحوّل 'pending').
--   (٢) svc_settings.auto_approve_signups boolean default true —
--       سلوك النهاردة مايتغيّرش؛ أول ما يتحوّل false البوابة تشتغل.
--   (٣) جدول svc_account_verifications للكود (6 أرقام · 15 دقيقة ·
--       5 محاولات) — منفصل عن svc_profiles عشان صاحب الحساب مايقراهوش
--       أبدًا: مفيش عليه أي سياسة ولا صلاحية لـauthenticated.
--   (٤) svc_account_verify(p_code) · svc_account_active() ·
--       svc_require_active_account().
--   (٥) svc_ensure_profile: بيحدد الحالة وبيولّد الكود.
--   (٦) مشغّل بيمنع أي كتابة على الطلبات/العروض/الرسائل/المزوّدين
--       لحساب لسه مش مفعّل — في الطبقة نفسها مش في الواجهة.
--   (٧) RLS: الحساب غير المفعّل مايشوفش بيانات الطلبات/العروض/الرسائل.
--   (٨) دوال الإدارة: قايمة الـpending بالكود · تجديد الكود · تفعيل يدوي.
-- =====================================================================

begin;

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (٠) قبل
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 5, '(٠) قبل', 'أعمدة التفعيل في svc_profiles',
       coalesce((select string_agg(column_name, ', ' order by column_name)
                   from information_schema.columns
                  where table_schema='public' and table_name='svc_profiles'
                    and column_name in ('account_status','verified_at','verified_by','verification_method')),
                'مفيش — هتتضاف');

insert into _r (ord, sec, item, detail)
select 6, '(٠) قبل', 'auto_approve_signups',
       case when exists (select 1 from information_schema.columns
                          where table_schema='public' and table_name='svc_settings'
                            and column_name='auto_approve_signups')
            then 'موجود' else 'مش موجود — هيتضاف بـdefault true' end;

insert into _r (ord, sec, item, detail)
select 7, '(٠) قبل', 'عدد الحسابات وحالاتها',
       (select count(*)::text from public.svc_profiles) || ' حساب';

-- ---------------------------------------------------------------------
-- (١) الأعمدة
-- ---------------------------------------------------------------------
alter table public.svc_profiles add column if not exists account_status text not null default 'active';
alter table public.svc_profiles add column if not exists verified_at timestamptz;
alter table public.svc_profiles add column if not exists verified_by uuid;
alter table public.svc_profiles add column if not exists verification_method text;

alter table public.svc_profiles alter column account_status set default 'pending';

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'svc_profiles_account_status_chk') then
    alter table public.svc_profiles
      add constraint svc_profiles_account_status_chk
      check (account_status in ('pending','active','rejected'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'svc_profiles_verification_method_chk') then
    alter table public.svc_profiles
      add constraint svc_profiles_verification_method_chk
      check (verification_method is null or verification_method in ('code','manual','auto'));
  end if;
end $$;

alter table public.svc_settings add column if not exists auto_approve_signups boolean not null default true;

insert into _r (ord, sec, item, detail)
select 10, '(١) الأعمدة', 'بعد الإضافة',
       (select string_agg(column_name || '=' || coalesce(column_default,'—'), ' · ' order by column_name)
          from information_schema.columns
         where table_schema='public' and table_name='svc_profiles'
           and column_name in ('account_status','verified_at','verified_by','verification_method'));

insert into _r (ord, sec, item, detail)
select 11, '(١) الأعمدة', 'الحسابات الحالية بعد الإضافة',
       coalesce((select string_agg(account_status || '=' || n, ' · ')
                   from (select account_status, count(*) n from public.svc_profiles group by account_status) z), '—')
       || ' · (المتوقع: كلهم active)';

-- ---------------------------------------------------------------------
-- (٢) جدول الكود
-- ---------------------------------------------------------------------
create table if not exists public.svc_account_verifications (
  user_id     uuid primary key references public.svc_profiles(user_id) on delete cascade,
  code        text not null,
  expires_at  timestamptz not null,
  attempts    int not null default 0,
  created_at  timestamptz not null default now(),
  created_by  uuid
);

alter table public.svc_account_verifications enable row level security;
-- مفيش أي سياسة ومفيش أي صلاحية: الجدول بيتقرأ ويتكتب من الدوال بس
revoke all on public.svc_account_verifications from anon, authenticated;

insert into _r (ord, sec, item, detail)
select 20, '(٢) الكود', 'الجدول',
       case when to_regclass('public.svc_account_verifications') is not null then 'PASS — موجود' else 'FAIL' end
       || ' · rls=' || (select relrowsecurity::text from pg_class where oid='public.svc_account_verifications'::regclass)
       || ' · سياسات=' || (select count(*)::text from pg_policy where polrelid='public.svc_account_verifications'::regclass)
       || ' · authenticated=' || has_table_privilege('authenticated','public.svc_account_verifications','SELECT')::text;

-- ---------------------------------------------------------------------
-- (٣) الدوال المساعدة
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_account_active()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select coalesce((select p.account_status = 'active'
                     from public.svc_profiles p
                    where p.user_id = auth.uid()), false);
$function$;

CREATE OR REPLACE FUNCTION public.svc_require_active_account()
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_status text;
begin
  if auth.uid() is null then
    raise exception 'لازم تسجل دخول' using errcode = 'P0001';
  end if;
  select p.account_status into v_status from public.svc_profiles p where p.user_id = auth.uid();
  if v_status is null then
    raise exception 'مفيش ملف حساب — كمّل التسجيل الأول' using errcode = 'P0001';
  end if;
  if v_status <> 'active' then
    raise exception 'حسابك لسه مش مفعّل (%). فعّله بالكود اللي وصلك الأول.', v_status using errcode = 'P0001';
  end if;
end $function$;

-- ---------------------------------------------------------------------
-- (٤) svc_ensure_profile — بيحدد الحالة وبيولّد الكود
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_ensure_profile(p_name text DEFAULT NULL::text, p_phone text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  uid uuid := auth.uid();
  p public.svc_profiles;
  v_auto boolean;
  v_code text;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;

  select coalesce(s.auto_approve_signups, true) into v_auto from public.svc_settings s where s.id = 1;
  v_auto := coalesce(v_auto, true);

  insert into public.svc_profiles(user_id, full_name, phone, account_status, verified_at, verification_method)
  values (uid, coalesce(p_name,''), p_phone,
          case when v_auto then 'active' else 'pending' end,
          case when v_auto then now() else null end,
          case when v_auto then 'auto' else null end)
  on conflict (user_id) do update
    set full_name = case when coalesce(p_name,'') <> '' then p_name else public.svc_profiles.full_name end,
        phone = coalesce(p_phone, public.svc_profiles.phone),
        updated_at = now();

  select * into p from public.svc_profiles where user_id = uid;

  -- حساب لسه مش مفعّل: كود 6 أرقام صالح 15 دقيقة، لو مفيش كود ساري
  if p.account_status <> 'active' then
    if not exists (select 1 from public.svc_account_verifications v
                    where v.user_id = uid and v.expires_at > now()) then
      v_code := lpad((floor(random() * 1000000))::int::text, 6, '0');
      insert into public.svc_account_verifications(user_id, code, expires_at, attempts, created_at, created_by)
      values (uid, v_code, now() + interval '15 minutes', 0, now(), uid)
      on conflict (user_id) do update
        set code = excluded.code, expires_at = excluded.expires_at,
            attempts = 0, created_at = now(), created_by = excluded.created_by;
    end if;
  end if;

  -- الكود عمره ما بيرجع لصاحب الحساب
  return to_jsonb(p) - 'verify_code' - 'verify_attempts' - 'verify_code_expires_at';
end $function$;

-- ---------------------------------------------------------------------
-- (٥) svc_account_verify — 6 أرقام · 15 دقيقة · 5 محاولات
--     بترجع نص: active · wrong_code · expired · too_many_attempts · not_pending
--     (بترجع مش بترمي، عشان عدّاد المحاولات يتسجل فعلًا — أي exception
--      بيرجّع التحديث بتاع العدّاد)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_account_verify(p_code text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  uid uuid := auth.uid();
  p public.svc_profiles;
  v public.svc_account_verifications;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;

  select * into p from public.svc_profiles where user_id = uid;
  if p.user_id is null then
    raise exception 'مفيش ملف حساب — كمّل التسجيل الأول' using errcode = 'P0001';
  end if;
  if p.account_status = 'active' then return 'active'; end if;
  if p.account_status <> 'pending' then return 'not_pending'; end if;

  select * into v from public.svc_account_verifications where user_id = uid;
  if v.user_id is null then return 'expired'; end if;
  if v.expires_at <= now() then return 'expired'; end if;
  if coalesce(v.attempts, 0) >= 5 then return 'too_many_attempts'; end if;

  if btrim(coalesce(p_code, '')) <> v.code then
    update public.svc_account_verifications set attempts = coalesce(attempts, 0) + 1 where user_id = uid;
    return 'wrong_code';
  end if;

  update public.svc_profiles
     set account_status = 'active', verified_at = now(), verified_by = uid,
         verification_method = 'code', updated_at = now()
   where user_id = uid;
  delete from public.svc_account_verifications where user_id = uid;

  return 'active';
end $function$;

-- ---------------------------------------------------------------------
-- (٦) دوال الإدارة
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_admin_accounts_pending()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_admin('ops');
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'user_id', p.user_id,
             'full_name', p.full_name,
             'phone', p.phone,
             'created_at', p.created_at,
             'account_status', p.account_status,
             'verified_at', p.verified_at,
             'verification_method', p.verification_method,
             'verify_code', v.code,
             'verify_code_expires_at', v.expires_at,
             'verify_attempts', v.attempts
           ) order by p.created_at)
      from public.svc_profiles p
      left join public.svc_account_verifications v on v.user_id = p.user_id
     where p.account_status = 'pending'
  ), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_account_regenerate_code(p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_code text; v_exp timestamptz; p public.svc_profiles;
begin
  perform public.svc_require_admin('ops');
  select * into p from public.svc_profiles where user_id = p_user;
  if p.user_id is null then raise exception 'الحساب مش موجود' using errcode = 'P0001'; end if;
  if p.account_status = 'active' then
    raise exception 'الحساب مفعّل بالفعل' using errcode = 'P0001';
  end if;

  v_code := lpad((floor(random() * 1000000))::int::text, 6, '0');
  v_exp  := now() + interval '15 minutes';

  insert into public.svc_account_verifications(user_id, code, expires_at, attempts, created_at, created_by)
  values (p_user, v_code, v_exp, 0, now(), auth.uid())
  on conflict (user_id) do update
    set code = excluded.code, expires_at = excluded.expires_at,
        attempts = 0, created_at = now(), created_by = excluded.created_by;

  return jsonb_build_object('ok', true, 'user_id', p_user, 'verify_code', v_code,
                            'expires_at', v_exp, 'attempts', 0);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_account_activate(p_user uuid, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p public.svc_profiles;
begin
  perform public.svc_require_admin('ops');
  select * into p from public.svc_profiles where user_id = p_user;
  if p.user_id is null then raise exception 'الحساب مش موجود' using errcode = 'P0001'; end if;

  update public.svc_profiles
     set account_status = 'active', verified_at = now(), verified_by = auth.uid(),
         verification_method = 'manual', updated_at = now()
   where user_id = p_user;

  delete from public.svc_account_verifications where user_id = p_user;

  perform public.svc_audit_write('account_activate', 'profile', p_user::text, null,
    jsonb_build_object('method', 'manual', 'reason', nullif(btrim(coalesce(p_reason,'')),'')),
    'تفعيل يدوي من الإدارة');

  return jsonb_build_object('ok', true, 'user_id', p_user, 'account_status', 'active',
                            'verification_method', 'manual');
end $function$;

insert into _r values (60,'(٦) الإدارة','الدوال',
  'svc_admin_accounts_pending() · svc_admin_account_regenerate_code(uuid) · svc_admin_account_activate(uuid, text)');

-- ---------------------------------------------------------------------
-- (٧) مشغّل: مفيش كتابة من حساب غير مفعّل
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_trg_require_active()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  -- استدعاء داخلي/نظامي بدون مستخدم: مايتحجبش
  if auth.uid() is null then return new; end if;
  if public.svc_is_admin() then return new; end if;
  if not public.svc_account_active() then
    raise exception 'حسابك لسه مش مفعّل — فعّله بالكود اللي وصلك الأول.' using errcode = 'P0001';
  end if;
  return new;
end $function$;

do $$
declare t text;
begin
  foreach t in array array['svc_orders','svc_quotes','svc_messages','svc_providers'] loop
    if to_regclass('public.' || t) is null then
      insert into _r values (70,'(٧) المشغّل','FAIL — جدول مش موجود', t);
      continue;
    end if;
    execute format('drop trigger if exists trg_%s_require_active on public.%I', t, t);
    execute format('create trigger trg_%s_require_active before insert on public.%I for each row execute function public.svc_trg_require_active()', t, t);
    insert into _r values (71,'(٧) المشغّل','PASS — مشغّل على', t);
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- (٨) RLS: الحساب غير المفعّل مايشوفش بيانات الطلبات/العروض/الرسائل
-- ---------------------------------------------------------------------
alter policy svc_orders_read on public.svc_orders using (
  ((resident_id = auth.uid()) OR svc_is_admin() OR (EXISTS ( SELECT 1
     FROM svc_providers p
    WHERE ((p.id = svc_orders.provider_id) AND (p.user_id = auth.uid()))))
   OR (EXISTS ( SELECT 1
     FROM (svc_order_targets t JOIN svc_providers p2 ON ((p2.id = t.provider_id)))
    WHERE ((t.order_id = svc_orders.id) AND (p2.user_id = auth.uid())))))
  AND (svc_account_active() OR svc_is_admin())
);

alter policy svc_quotes_read on public.svc_quotes using (
  svc_order_visible(order_id) AND (svc_account_active() OR svc_is_admin())
);

alter policy svc_messages_read on public.svc_messages using (
  svc_order_visible(order_id) AND (svc_account_active() OR svc_is_admin())
);

alter policy svc_order_targets_read on public.svc_order_targets using (
  svc_order_visible(order_id) AND (svc_account_active() OR svc_is_admin())
);

insert into _r values (80,'(٨) RLS','السياسات المحدّثة','svc_orders_read · svc_quotes_read · svc_messages_read · svc_order_targets_read');

-- ---------------------------------------------------------------------
-- (٩) بعد
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 90, '(٩) بعد', 'أعمدة svc_profiles',
       coalesce((select string_agg(column_name || '=' || coalesce(column_default,'—'), ' · ' order by column_name)
                   from information_schema.columns
                  where table_schema='public' and table_name='svc_profiles'
                    and column_name in ('account_status','verified_at','verified_by','verification_method')), 'مفيش');

insert into _r (ord, sec, item, detail)
select 91, '(٩) بعد', 'auto_approve_signups',
       coalesce((select auto_approve_signups::text from public.svc_settings where id = 1), 'مفيش');

insert into _r (ord, sec, item, detail)
select 92, '(٩) بعد', 'الحسابات',
       coalesce((select string_agg(account_status || '=' || n, ' · ')
                   from (select account_status, count(*) n from public.svc_profiles group by account_status) z), '—');

insert into _r (ord, sec, item, detail)
select 93, '(٩) الكتالوج', 'الدوال المنشورة',
       string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', ' · ' order by p.proname)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public'
   and p.proname in ('svc_account_active','svc_require_active_account','svc_account_verify',
                     'svc_ensure_profile','svc_admin_accounts_pending',
                     'svc_admin_account_regenerate_code','svc_admin_account_activate','svc_trg_require_active');

insert into _r (ord, sec, item, detail)
select 94, '(٩) الكتالوج', 'المشغّلات',
       coalesce(string_agg(t.tgname || ' → ' || c.relname, ' · ' order by c.relname), 'مفيش')
  from pg_trigger t join pg_class c on c.oid = t.tgrelid
 where not t.tgisinternal and t.tgname like 'trg_%_require_active';

insert into _r (ord, sec, item, detail)
select 95, '(٩) الكتالوج', 'السياسات بعد التعديل',
       coalesce(string_agg(p.polname || ' → ' || coalesce(pg_get_expr(p.polqual,p.polrelid),'—'), E'\n' order by p.polname), 'مفيش')
  from pg_policy p
 where p.polrelid in ('public.svc_orders'::regclass,'public.svc_quotes'::regclass,
                      'public.svc_messages'::regclass,'public.svc_order_targets'::regclass);

insert into _r (ord, sec, item, detail)
select 96, '(٩) الكتالوج', 'جدول الكود مقفول',
       'authenticated SELECT=' || has_table_privilege('authenticated','public.svc_account_verifications','SELECT')::text
       || ' · anon SELECT=' || has_table_privilege('anon','public.svc_account_verifications','SELECT')::text
       || ' · ' || case when not has_table_privilege('authenticated','public.svc_account_verifications','SELECT')
                          and not has_table_privilege('anon','public.svc_account_verifications','SELECT')
                        then 'PASS' else 'FAIL' end;

select sec, item, detail from _r order by ord, item;

commit;
