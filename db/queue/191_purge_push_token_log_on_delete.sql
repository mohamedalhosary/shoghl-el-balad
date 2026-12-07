-- =====================================================================
-- 191_purge_push_token_log_on_delete.sql
--
-- سطور svc_push_token_log تتمسح مع حذف الحساب، بثلاث طرق متكاملة:
--   (١) دالة svc_account_purge_push_tokens(uuid) — للنداء المباشر من مسار
--       الحذف، بترجّع عدد السطور الممسوحة.
--   (٢) trigger على svc_account_deletions — بيمسح سطور المستخدم لحظة
--       تسجيل طلب الحذف (لو الجدول ده هو اللي مسار 144 بيكتب فيه).
--   (٣) trigger على svc_profiles AFTER DELETE — بيمسح سطوره لو البروفايل
--       نفسه اتحذف.
--
-- كل حاجة إضافية: مفيش أي تعديل على دوال 144 الموجودة، ومفيش تعريف نصي.
-- عمود المستخدم في svc_account_deletions بيتحدد من الكتالوج مش بالتخمين،
-- ولو مفيش عمود uuid مناسب بيتخطى بقول صريح.
--
-- idempotent: create or replace + drop trigger if exists.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (١) دالة المسح
-- ---------------------------------------------------------------------
create or replace function public.svc_account_purge_push_tokens(p_user uuid)
returns integer
language plpgsql
security definer
set search_path = public
as $fn$
declare
  n integer := 0;
begin
  if p_user is null then
    return 0;
  end if;
  delete from public.svc_push_token_log where user_id = p_user;
  get diagnostics n = row_count;
  return n;
end $fn$;

revoke all on function public.svc_account_purge_push_tokens(uuid) from public;
revoke all on function public.svc_account_purge_push_tokens(uuid) from anon;
revoke all on function public.svc_account_purge_push_tokens(uuid) from authenticated;
grant execute on function public.svc_account_purge_push_tokens(uuid) to service_role;

insert into _r values (10,'(١) دالة','svc_account_purge_push_tokens(uuid)',
  'بتمسح سطور السجل للمستخدم وترجّع العدد · service_role بس');

-- ---------------------------------------------------------------------
-- (٢) trigger على svc_account_deletions
-- ---------------------------------------------------------------------
do $$
declare
  v_col text;
  v_sql text;
begin
  if to_regclass('public.svc_account_deletions') is null then
    insert into _r values (20,'(٢) طلبات الحذف','متخطى','جدول svc_account_deletions مش موجود');
    return;
  end if;

  select column_name into v_col
    from information_schema.columns
   where table_schema='public' and table_name='svc_account_deletions' and data_type='uuid'
   order by (column_name = 'user_id') desc,
            (column_name = 'profile_id') desc,
            (column_name = 'id') asc,
            ordinal_position
   limit 1;

  if v_col is null then
    insert into _r values (21,'(٢) طلبات الحذف','متخطى','مفيش عمود uuid في svc_account_deletions');
    return;
  end if;

  v_sql := format($f$
create or replace function public.svc_trg_purge_push_tokens_on_deletion()
returns trigger
language plpgsql
security definer
set search_path = public
as $body$
begin
  perform public.svc_account_purge_push_tokens(NEW.%I);
  return NEW;
end $body$;
$f$, v_col);
  execute v_sql;

  drop trigger if exists trg_purge_push_tokens_on_deletion on public.svc_account_deletions;
  create trigger trg_purge_push_tokens_on_deletion
    after insert on public.svc_account_deletions
    for each row execute function public.svc_trg_purge_push_tokens_on_deletion();

  insert into _r values (22,'(٢) طلبات الحذف','PASS',
    format('trigger على INSERT في svc_account_deletions · العمود المستخدم = %s', v_col));
exception when others then
  insert into _r values (23,'(٢) طلبات الحذف','FAIL', sqlstate || ' · ' || sqlerrm);
end $$;

-- ---------------------------------------------------------------------
-- (٣) trigger على svc_profiles AFTER DELETE
-- ---------------------------------------------------------------------
do $$
declare
  v_has_uid boolean;
  v_expr    text;
  v_sql     text;
begin
  if to_regclass('public.svc_profiles') is null then
    insert into _r values (30,'(٣) البروفايل','متخطى','جدول svc_profiles مش موجود');
    return;
  end if;

  select exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_profiles'
                    and column_name='user_id') into v_has_uid;

  v_expr := case when v_has_uid then 'OLD.id, OLD.user_id' else 'OLD.id' end;

  v_sql := format($f$
create or replace function public.svc_trg_purge_push_tokens_on_profile_delete()
returns trigger
language plpgsql
security definer
set search_path = public
as $body$
begin
  perform public.svc_account_purge_push_tokens(%s);
  perform public.svc_account_purge_push_tokens(OLD.id);
  return OLD;
end $body$;
$f$, case when v_has_uid then 'OLD.user_id' else 'OLD.id' end);
  execute v_sql;

  drop trigger if exists trg_purge_push_tokens_on_profile_delete on public.svc_profiles;
  create trigger trg_purge_push_tokens_on_profile_delete
    after delete on public.svc_profiles
    for each row execute function public.svc_trg_purge_push_tokens_on_profile_delete();

  insert into _r values (31,'(٣) البروفايل','PASS',
    format('trigger على DELETE من svc_profiles · بيمسح id%s', case when v_has_uid then ' و user_id' else '' end));
exception when others then
  insert into _r values (32,'(٣) البروفايل','FAIL', sqlstate || ' · ' || sqlerrm);
end $$;

-- ---------------------------------------------------------------------
-- (٤) إثبات من الكتالوج
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 40, '(٤) الكتالوج', 'الدالة',
       format('(%s) → %s · security definer=%s',
              pg_get_function_identity_arguments(p.oid), pg_get_function_result(p.oid), p.prosecdef)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_account_purge_push_tokens';

insert into _r (ord, sec, item, detail)
select 41, '(٤) الكتالوج', 'trigger على ' || t.tgrelid::regclass::text,
       format('%s · enabled=%s · %s', t.tgname, t.tgenabled, pg_get_triggerdef(t.oid))
  from pg_trigger t
 where not t.tgisinternal
   and t.tgname in ('trg_purge_push_tokens_on_deletion','trg_purge_push_tokens_on_profile_delete');

insert into _r (ord, sec, item, detail)
select 42, '(٤) الكتالوج', 'anon مايقدرش ينفّذ المسح',
       case when has_function_privilege('anon','public.svc_account_purge_push_tokens(uuid)','execute')
            then 'FAIL — anon عنده execute' else 'PASS — ممنوع' end;

insert into _r (ord, sec, item, detail)
select 43, '(٤) الكتالوج', 'authenticated مايقدرش ينفّذ المسح',
       case when has_function_privilege('authenticated','public.svc_account_purge_push_tokens(uuid)','execute')
            then 'FAIL — authenticated عنده execute' else 'PASS — ممنوع' end;

-- ---------------------------------------------------------------------
-- (٥) اختبار وظيفي — جوّه بلوك بيرجع
-- ---------------------------------------------------------------------
do $$
declare
  v_a uuid;
  v_n int;
  v_left bigint;
begin
  select p.id into v_a from public.svc_profiles p where p.deleted_at is null order by p.id limit 1;
  if v_a is null then
    insert into _r values (50,'(٥) اختبار','متخطى','مفيش مستخدم');
    return;
  end if;

  insert into public.svc_push_token_log (user_id, platform, ok, token_prefix)
  values (v_a, 'android', true, 'purgetest0'),
         (v_a, 'android', false, 'purgetest1');

  select count(*) into v_left from public.svc_push_token_log where user_id = v_a;
  insert into _r values (51,'(٥) اختبار','قبل المسح', format('سطور=%s', v_left));

  v_n := public.svc_account_purge_push_tokens(v_a);
  insert into _r values (52,'(٥) اختبار','الدالة رجّعت', format('عدد السطور الممسوحة=%s', v_n));

  select count(*) into v_left from public.svc_push_token_log where user_id = v_a;
  insert into _r values (53,'(٥) اختبار','بعد المسح',
    case when v_left = 0 and v_n >= 2 then 'PASS — صفر سطور متبقية' else format('FAIL — باقي %s · رجّعت %s', v_left, v_n) end);

  raise exception 'qa_rollback' using errcode = 'ZB012';
exception
  when sqlstate 'ZB012' then null;
  when others then
    insert into _r values (59,'(٥) اختبار','FAIL عام', sqlstate || ' · ' || sqlerrm);
end $$;

-- ---------------------------------------------------------------------
-- (٦) نظافة
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 60, '(٦) نظافة', 'سطور اختبار متبقية',
       case when count(*) = 0 then 'PASS — صفر' else 'FAIL — ' || count(*) end
  from public.svc_push_token_log where token_prefix like 'purgetest%';

select sec, item, detail from _r order by ord, item;
