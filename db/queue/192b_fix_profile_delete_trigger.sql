-- =====================================================================
-- 192_fix_profile_delete_trigger.sql
--
-- تصحيح عاجل: في 191 دالة الـtrigger على svc_profiles كانت بتقرا OLD.id،
-- و svc_profiles مالهاش عمود id — المفتاح هو user_id.
-- النتيجة: الدالة اتعملت بنجاح (plpgsql مش بيتحقق من حقول السجل وقت الإنشاء)،
-- لكن أول ما الـtrigger يشتغل — أي حذف بروفايل — هيرمي
-- "record OLD has no field id" ويرجّع الحذف كله.
--
-- الملف ده:
--   (١) بيعيد تعريف دالة الـtrigger بـ OLD.user_id بس.
--   (٢) بيعيد إنشاء الـtrigger على svc_profiles (idempotent).
--   (٣) إثبات وظيفي حقيقي: جدول مؤقت بنفس شكل المفتاح، بنشغّل عليه نفس
--       الدالة، ونتأكد إن سطور السجل اتمسحت فعلًا.
--   (٤) إثبات من الكتالوج إن OLD.id اختفى من الجسم.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (١) التعريف الكامل الصحيح
-- ---------------------------------------------------------------------
create or replace function public.svc_trg_purge_push_tokens_on_profile_delete()
returns trigger
language plpgsql
security definer
set search_path = public
as $fn$
begin
  -- svc_profiles مفتاحها user_id — مفيش عمود id
  perform public.svc_account_purge_push_tokens(OLD.user_id);
  return OLD;
end $fn$;

revoke all on function public.svc_trg_purge_push_tokens_on_profile_delete() from public;
revoke all on function public.svc_trg_purge_push_tokens_on_profile_delete() from anon;
revoke all on function public.svc_trg_purge_push_tokens_on_profile_delete() from authenticated;

insert into _r values (10,'(١) الدالة','svc_trg_purge_push_tokens_on_profile_delete',
  'اتعاد تعريفها: OLD.user_id بس · ممنوعة على anon/authenticated');

-- ---------------------------------------------------------------------
-- (٢) الـtrigger
-- ---------------------------------------------------------------------
drop trigger if exists trg_purge_push_tokens_on_profile_delete on public.svc_profiles;
create trigger trg_purge_push_tokens_on_profile_delete
  after delete on public.svc_profiles
  for each row execute function public.svc_trg_purge_push_tokens_on_profile_delete();

insert into _r values (11,'(٢) trigger','trg_purge_push_tokens_on_profile_delete',
  'AFTER DELETE ON svc_profiles · FOR EACH ROW');

-- ---------------------------------------------------------------------
-- (٣) إثبات من الكتالوج
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 20, '(٣) الكتالوج', 'مفيش OLD.id في الجسم',
       case when p.prosrc ~* 'OLD\.id' then 'FAIL — لسه فيه OLD.id' else 'PASS — نضيف' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_trg_purge_push_tokens_on_profile_delete';

insert into _r (ord, sec, item, detail)
select 21, '(٣) الكتالوج', 'الجسم',
       btrim(regexp_replace(p.prosrc, '\s+', ' ', 'g'))
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_trg_purge_push_tokens_on_profile_delete';

insert into _r (ord, sec, item, detail)
select 22, '(٣) الكتالوج', 'الـtrigger',
       format('%s · enabled=%s', t.tgname, t.tgenabled)
  from pg_trigger t
 where not t.tgisinternal and t.tgname = 'trg_purge_push_tokens_on_profile_delete';

-- ---------------------------------------------------------------------
-- (٤) إثبات وظيفي: نفس الدالة على جدول مؤقت بنفس شكل المفتاح
-- ---------------------------------------------------------------------
do $$
declare
  v_a    uuid;
  v_left bigint;
begin
  select p.user_id into v_a from public.svc_profiles p where p.deleted_at is null order by p.user_id limit 1;
  if v_a is null then
    insert into _r values (30,'(٤) إثبات وظيفي','متخطى','مفيش مستخدم في svc_profiles');
    return;
  end if;

  create temp table _prof_fake (user_id uuid primary key) on commit drop;
  create trigger trg_fake_purge after delete on _prof_fake
    for each row execute function public.svc_trg_purge_push_tokens_on_profile_delete();

  insert into public.svc_push_token_log (user_id, platform, ok, token_prefix)
  values (v_a, 'android', true, 'trigtest00'),
         (v_a, 'android', true, 'trigtest01');

  insert into _prof_fake values (v_a);

  select count(*) into v_left from public.svc_push_token_log where user_id = v_a;
  insert into _r values (31,'(٤) إثبات وظيفي','قبل الحذف', format('سطور السجل=%s', v_left));

  delete from _prof_fake where user_id = v_a;   -- بيشغّل الدالة زي حذف البروفايل

  select count(*) into v_left from public.svc_push_token_log where user_id = v_a;
  insert into _r values (32,'(٤) إثبات وظيفي','بعد الحذف',
    case when v_left = 0 then 'PASS — الـtrigger مسح سطور السجل فعلًا'
         else format('FAIL — باقي %s سطر', v_left) end);

  raise exception 'qa_rollback' using errcode = 'ZB013';
exception
  when sqlstate 'ZB013' then null;
  when others then
    insert into _r values (39,'(٤) إثبات وظيفي','FAIL', sqlstate || ' · ' || sqlerrm);
end $$;

-- ---------------------------------------------------------------------
-- (٥) نظافة
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 40, '(٥) نظافة', 'سطور اختبار متبقية',
       case when count(*) = 0 then 'PASS — صفر' else 'FAIL — ' || count(*) end
  from public.svc_push_token_log where token_prefix like 'trigtest%';

select sec, item, detail from _r order by ord, item;
