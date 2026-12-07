-- =====================================================================
-- 147_auth_ban_enforcement.sql
-- بيخلّي «قفل الحساب» حقيقي على مستوى المصادقة، مش فلاج في جدول بس.
--
-- المشكلة اللي بيعالجها (مكتشفة من فحص الـschema):
--   `svc_profiles.is_blocked` بيتكتب من لوحة الإدارة، بس **مفيش أي حاجة في
--   القاعدة بتنفّذه**: مفيش سياسة RLS بتقراه، ومفيش دالة بتفحصه، ومفيش
--   helper اسمه svc_is_blocked. وكل الكتابة عندنا بتمر من دوال SECURITY
--   DEFINER — يعني حتى لو حطينا الشرط في RLS، الـDEFINER بيتخطاه.
--   النتيجة: حساب «مقفول» بيفضل يشتغل عادي لو التطبيق مش بيفحص الفلاج بنفسه.
--
-- الحل هنا: القفل عند بوابة المصادقة (`auth.users.banned_until`) — نقطة
-- واحدة، بيوقف تسجيل الدخول وتجديد التوكن، ومش محتاج نلمس أي دالة قائمة.
-- وبيرتبط تلقائيًا بجدول طلبات الحذف (144) عن طريق trigger.
--
-- مفيش دالة موجودة اتغير توقيعها. آمن للتشغيل أكثر من مرة.
-- =====================================================================

begin;

-- ---------------------------------------------------------------- ١) المساعد
create or replace function public.svc_ban_user(
  p_user   uuid,
  p_banned boolean
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_has_banned boolean;
  v_done       boolean := false;
begin
  if p_user is null then
    return jsonb_build_object('ok', false, 'error', 'no_user');
  end if;

  select exists (select 1 from information_schema.columns
                  where table_schema = 'auth' and table_name = 'users'
                    and column_name = 'banned_until') into v_has_banned;

  if v_has_banned then
    update auth.users
       set banned_until = case when p_banned then 'infinity'::timestamptz else null end
     where id = p_user;
    v_done := true;
  end if;

  -- دايمًا: اقطع الجلسات الحالية
  begin
    if p_banned then
      delete from auth.refresh_tokens where user_id = p_user;
      delete from auth.sessions       where user_id = p_user;
    end if;
  exception when others then null;
  end;

  return jsonb_build_object('ok', true, 'banned', p_banned,
                            'auth_ban_applied', v_done);
end $$;

revoke all on function public.svc_ban_user(uuid, boolean) from public;
-- داخلية: مش ممنوحة لأي دور عميل

-- ---------------------------------------------------------------- ٢) مزامنة القفل مع طلبات الحذف
create or replace function public.svc_account_deletions_sync_ban()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.user_id is null then
    return new;
  end if;

  if tg_op = 'INSERT' and new.status = 'requested' then
    perform public.svc_ban_user(new.user_id, true);
  elsif tg_op = 'UPDATE' then
    if new.status = 'cancelled' and old.status <> 'cancelled' then
      perform public.svc_ban_user(new.user_id, false);
    elsif new.status = 'done' and old.status <> 'done' then
      perform public.svc_ban_user(new.user_id, true);
    end if;
  end if;

  return new;
end $$;

drop trigger if exists svc_account_deletions_ban_trg on public.svc_account_deletions;
create trigger svc_account_deletions_ban_trg
  after insert or update of status on public.svc_account_deletions
  for each row execute function public.svc_account_deletions_sync_ban();

-- ---------------------------------------------------------------- ٣) قفل/فتح يدوي من اللوحة
create or replace function public.svc_admin_set_user_ban(
  p_user   uuid,
  p_banned boolean,
  p_reason text default null
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_res jsonb;
begin
  perform public.svc_require_permission('users.block');

  v_res := public.svc_ban_user(p_user, p_banned);

  update public.svc_profiles
     set is_blocked = p_banned, updated_at = now()
   where user_id = p_user;

  begin
    perform public.svc_audit_write(
      case when p_banned then 'user_ban' else 'user_unban' end,
      'svc_profiles', p_user::text, null,
      jsonb_build_object('is_blocked', p_banned), p_reason);
  exception when others then null;
  end;

  return v_res || jsonb_build_object('is_blocked', p_banned);
end $$;

revoke all on function public.svc_admin_set_user_ban(uuid, boolean, text) from public;
grant execute on function public.svc_admin_set_user_ban(uuid, boolean, text) to authenticated;

commit;

-- =====================================================================
-- تقرير التشغيل — آخر جملة في الملف
-- =====================================================================
select 'item' as item, kk as k, v from (
  select 'function' as k, 'svc_ban_user' as kk,
         case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                            where n.nspname='public' and p.proname='svc_ban_user')
              then 'موجودة' else 'مفقودة' end as v
  union all
  select 'function', 'svc_admin_set_user_ban',
         case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                            where n.nspname='public' and p.proname='svc_admin_set_user_ban')
              then 'موجودة' else 'مفقودة' end
  union all
  select 'trigger', 'svc_account_deletions_ban_trg',
         case when exists (select 1 from pg_trigger t join pg_class c on c.oid=t.tgrelid
                            where c.relname='svc_account_deletions'
                              and t.tgname='svc_account_deletions_ban_trg')
              then 'موجود' else 'مفقود' end
  union all
  select 'auth', 'auth.users.banned_until',
         case when exists (select 1 from information_schema.columns
                            where table_schema='auth' and table_name='users'
                              and column_name='banned_until')
              then 'موجود — القفل هيشتغل على مستوى المصادقة'
              else 'مفقود — القفل هيعتمد على قطع الجلسات بس' end
) x
order by 1, 2;
