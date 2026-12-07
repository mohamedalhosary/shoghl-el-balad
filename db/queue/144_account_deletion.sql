-- =====================================================================
-- 144_account_deletion.sql
-- مسار حذف الحساب الكامل — اللي طلبه Google Play + اللي وعدت بيه في
-- صفحة «سياسة الاحتفاظ بالبيانات» (142).
--
--  ١) طلب من داخل التطبيق   → إقفال فوري + ٣٠ يوم مهلة للتراجع
--  ٢) إلغاء الطلب           → رجوع الحساب زي ما كان
--  ٣) صفحة حذف بدون تسجيل دخول → طلب بالرقم، من غير ما نكشف لو الرقم مسجل
--  ٤) تنفيذ الحذف (أدمن)     → شطب البيانات الشخصية + إلغاء الجلسات
--                              + الإبقاء على السجلات المالية بدون هوية
--
-- مفيش حذف لصفوف الطلبات أو العمولات أو المحفظة. مفيش دالة قائمة اتلمست.
-- آمن للتشغيل أكثر من مرة.
-- =====================================================================

begin;

-- ---------------------------------------------------------------- ١) الأعمدة والجدول
alter table public.svc_profiles
  add column if not exists deleted_at            timestamptz,
  add column if not exists deletion_scheduled_for timestamptz;

create table if not exists public.svc_account_deletions (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid,
  phone_last4   text,
  source        text not null default 'app' check (source in ('app','public','admin')),
  reason        text,
  status        text not null default 'requested' check (status in ('requested','cancelled','done')),
  requested_at  timestamptz not null default now(),
  scheduled_for timestamptz not null default (now() + interval '30 days'),
  processed_at  timestamptz,
  processed_by  uuid,
  note          text
);

create index if not exists svc_account_deletions_status_idx
  on public.svc_account_deletions (status, scheduled_for);

alter table public.svc_account_deletions enable row level security;
revoke all on public.svc_account_deletions from anon, authenticated;

-- ---------------------------------------------------------------- ٢) طلب المستخدم من التطبيق
create or replace function public.svc_account_delete_request(
  p_reason text default null
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid      uuid := auth.uid();
  v_id       uuid;
  v_open     uuid;
  v_last4    text;
  v_blocked  boolean;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;

  select p.is_blocked, right(regexp_replace(coalesce(p.phone,''), '\D', '', 'g'), 4)
    into v_blocked, v_last4
    from public.svc_profiles p where p.user_id = v_uid;

  if v_blocked is null then
    return jsonb_build_object('ok', false, 'error', 'profile_not_found');
  end if;

  select d.id into v_open
    from public.svc_account_deletions d
   where d.user_id = v_uid and d.status = 'requested'
   order by d.requested_at desc limit 1;

  if v_open is not null then
    return jsonb_build_object('ok', true, 'already', true, 'id', v_open);
  end if;

  insert into public.svc_account_deletions (user_id, phone_last4, source, reason)
  values (v_uid, v_last4, 'app', p_reason)
  returning id into v_id;

  -- إقفال فوري للحساب + تسجيل الموعد
  update public.svc_profiles
     set is_blocked = true,
         deletion_scheduled_for = now() + interval '30 days'
   where user_id = v_uid;

  -- إلغاء الجلسات من أول لحظة
  begin
    delete from auth.refresh_tokens where user_id = v_uid;
    delete from auth.sessions      where user_id = v_uid;
  exception when others then
    null;  -- السكيما مش متاحة؟ مش هنوقف الطلب
  end;

  return jsonb_build_object('ok', true, 'already', false, 'id', v_id,
                            'scheduled_for', now() + interval '30 days');
end $$;

-- ---------------------------------------------------------------- ٣) التراجع
create or replace function public.svc_account_delete_cancel()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_id  uuid;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;

  select d.id into v_id
    from public.svc_account_deletions d
   where d.user_id = v_uid and d.status = 'requested'
   order by d.requested_at desc limit 1;

  if v_id is null then
    return jsonb_build_object('ok', false, 'error', 'no_open_request');
  end if;

  update public.svc_account_deletions
     set status = 'cancelled', processed_at = now(), note = coalesce(note,'') || ' | رجع في الطلب'
   where id = v_id;

  update public.svc_profiles
     set is_blocked = false, deletion_scheduled_for = null
   where user_id = v_uid and deleted_at is null;

  return jsonb_build_object('ok', true, 'id', v_id);
end $$;

-- ---------------------------------------------------------------- ٤) طلب بدون تسجيل دخول
-- بيقبل أي رقم، وبيرجع نفس الرد دايمًا. مفيش أي طريقة تعرف منها
-- هل الرقم ده مسجل عندنا ولا لأ (منع تخمين الأرقام).
create or replace function public.svc_deletion_request_public(
  p_phone text,
  p_note  text default null
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_digits text;
  v_last4  text;
  v_exists boolean := false;
  v_uid    uuid;
  v_recent int;
begin
  v_digits := regexp_replace(coalesce(p_phone,''), '\D', '', 'g');
  if length(v_digits) < 10 then
    return jsonb_build_object('ok', false, 'error', 'invalid_phone');
  end if;
  v_last4 := right(v_digits, 4);

  select p.user_id into v_uid
    from public.svc_profiles p
   where right(regexp_replace(coalesce(p.phone,''), '\D', '', 'g'), 10) = right(v_digits, 10)
   limit 1;
  v_exists := v_uid is not null;

  -- حد: طلب واحد لكل رقم كل ٢٤ ساعة
  select count(*) into v_recent
    from public.svc_account_deletions d
   where d.source = 'public' and d.phone_last4 = v_last4
     and d.requested_at > now() - interval '24 hours';

  if v_recent > 0 then
    return jsonb_build_object('ok', true, 'message', 'request_received');
  end if;

  insert into public.svc_account_deletions (user_id, phone_last4, source, reason, note)
  values (case when v_exists then v_uid else null end, v_last4, 'public', null,
          case when v_exists then 'طلب من صفحة عامة' else 'رقم غير مسجل — للمراجعة' end);

  return jsonb_build_object('ok', true, 'message', 'request_received');
end $$;

-- ---------------------------------------------------------------- ٥) قايمة الطلبات (أدمن)
create or replace function public.svc_admin_account_deletions(
  p_status text default null,
  p_limit  integer default 100
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_rows jsonb;
begin
  perform public.svc_require_permission('users.block');

  select coalesce(jsonb_agg(t order by t.requested_at desc), '[]'::jsonb) into v_rows
    from (
      select d.id, d.user_id, d.phone_last4, d.source, d.status,
             d.requested_at, d.scheduled_for, d.processed_at, d.note,
             (select p.full_name from public.svc_profiles p where p.user_id = d.user_id) as full_name
        from public.svc_account_deletions d
       where p_status is null or d.status = p_status
       order by d.requested_at desc
       limit greatest(least(coalesce(p_limit, 100), 500), 1)
    ) t;

  return jsonb_build_object('ok', true, 'count', jsonb_array_length(v_rows), 'requests', v_rows);
end $$;

-- ---------------------------------------------------------------- ٦) تنفيذ الحذف (أدمن)
create or replace function public.svc_admin_account_delete_process(
  p_id      uuid,
  p_confirm text
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  d            record;
  v_phone_null boolean;
  v_name       text;
begin
  perform public.svc_require_permission('users.block');

  if p_confirm is distinct from 'تأكيد' then
    return jsonb_build_object('ok', false, 'error', 'need_confirm',
                              'hint', 'ابعت p_confirm = تأكيد');
  end if;

  select * into d from public.svc_account_deletions where id = p_id;
  if d.id is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if d.status = 'done' then
    return jsonb_build_object('ok', false, 'error', 'already_done');
  end if;
  if d.status = 'cancelled' then
    return jsonb_build_object('ok', false, 'error', 'cancelled');
  end if;
  if d.user_id is null then
    -- رقم مش مسجل: نقفل الطلب كمراجعة بشرية، مفيش حساب نشط
    update public.svc_account_deletions
       set status = 'done', processed_at = now(), processed_by = auth.uid(),
           note = coalesce(note,'') || ' | مفيش حساب مطابق للرقم'
     where id = p_id;
    return jsonb_build_object('ok', true, 'no_account', true);
  end if;

  select p.full_name into v_name from public.svc_profiles p where p.user_id = d.user_id;

  select (is_nullable = 'YES') into v_phone_null
    from information_schema.columns
   where table_schema='public' and table_name='svc_profiles' and column_name='phone';

  -- شطب البيانات الشخصية. السجلات المالية والطلبات مش بتتلمس.
  if coalesce(v_phone_null, true) then
    update public.svc_profiles
       set full_name = 'مستخدم محذوف', phone = null, avatar_url = null,
           is_blocked = true, deleted_at = now(), deletion_scheduled_for = null
     where user_id = d.user_id;
  else
    update public.svc_profiles
       set full_name = 'مستخدم محذوف', phone = '', avatar_url = null,
           is_blocked = true, deleted_at = now(), deletion_scheduled_for = null
     where user_id = d.user_id;
  end if;

  -- إلغاء كل الجلسات
  begin
    delete from auth.refresh_tokens where user_id = d.user_id;
    delete from auth.sessions      where user_id = d.user_id;
  exception when others then null;
  end;

  -- مستندات التوثيق: الصفوف والملفات
  begin
    perform set_config('storage.allow_delete_query', 'true', true);
    delete from storage.objects so
     where so.bucket_id = 'svc-provider-docs'
       and exists (select 1 from public.svc_provider_docs pd
                    join public.svc_providers pr on pr.id = pd.provider_id
                   where pr.user_id = d.user_id
                     and (so.name = pd.file_path or so.name = 'svc-provider-docs/' || pd.file_path));
    delete from public.svc_provider_docs pd
     using public.svc_providers pr
     where pr.id = pd.provider_id and pr.user_id = d.user_id;
  exception when others then null;
  end;

  update public.svc_account_deletions
     set status = 'done', processed_at = now(), processed_by = auth.uid()
   where id = p_id;

  begin
    perform public.svc_audit_write('account_delete', 'svc_profiles', d.user_id::text,
                                   jsonb_build_object('full_name', v_name), null,
                                   'حذف حساب بطلب المستخدم');
  exception when others then null;
  end;

  return jsonb_build_object('ok', true, 'user_id', d.user_id, 'anonymized', true);
end $$;

-- ---------------------------------------------------------------- ٧) الصلاحيات
revoke all on function public.svc_account_delete_request(text)            from public;
revoke all on function public.svc_account_delete_cancel()                 from public;
revoke all on function public.svc_deletion_request_public(text, text)     from public;
revoke all on function public.svc_admin_account_deletions(text, integer)  from public;
revoke all on function public.svc_admin_account_delete_process(uuid, text) from public;

grant execute on function public.svc_account_delete_request(text)        to authenticated;
grant execute on function public.svc_account_delete_cancel()             to authenticated;
grant execute on function public.svc_deletion_request_public(text, text) to anon, authenticated;
grant execute on function public.svc_admin_account_deletions(text, integer)   to authenticated;
grant execute on function public.svc_admin_account_delete_process(uuid, text) to authenticated;

commit;

-- =====================================================================
-- تقرير التشغيل — آخر جملة في الملف
-- =====================================================================
select 'function' as item, f as k,
       case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                          where n.nspname='public' and p.proname=f) then 'موجودة' else 'مفقودة' end as v
  from unnest(array['svc_account_delete_request','svc_account_delete_cancel',
                    'svc_deletion_request_public','svc_admin_account_deletions',
                    'svc_admin_account_delete_process']) f
union all
select 'table', 'svc_account_deletions',
       case when to_regclass('public.svc_account_deletions') is null then 'مفقود' else 'موجود' end
union all
select 'column', 'svc_profiles.deleted_at',
       case when exists (select 1 from information_schema.columns
                          where table_schema='public' and table_name='svc_profiles'
                            and column_name='deleted_at') then 'موجود' else 'مفقود' end
union all
select 'column', 'svc_profiles.deletion_scheduled_for',
       case when exists (select 1 from information_schema.columns
                          where table_schema='public' and table_name='svc_profiles'
                            and column_name='deletion_scheduled_for') then 'موجود' else 'مفقود' end
union all
select 'anon_execute', 'svc_deletion_request_public',
       case when has_function_privilege('anon','public.svc_deletion_request_public(text,text)','EXECUTE')
            then 'مسموح' else 'ممنوع' end
union all
select 'requests', 'حالة الطلبات', coalesce((
  select string_agg(status || '=' || n::text, ', ')
    from (select status, count(*) n from public.svc_account_deletions group by 1) x), 'مفيش طلبات')
order by 1, 2;
