-- إثبات وظيفي لـ192 بدون rollback (الـrollback في 192b مسح سطور الإثبات نفسها)
create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- (٠) شكل الجدول والقيود
insert into _r (ord, sec, item, detail)
select 5, '(٠) الجدول', 'FK/قيود', coalesce(string_agg(c.conname || ' → ' || pg_get_constraintdef(c.oid), ' | '), 'مفيش قيود')
  from pg_constraint c where c.conrelid = 'public.svc_push_token_log'::regclass;

insert into _r (ord, sec, item, detail)
select 6, '(٠) الجدول', 'سطور حالية', (select count(*)::text from public.svc_push_token_log);

do $$
declare
  v_a    uuid;
  v_left bigint;
  v_before bigint;
begin
  select p.user_id into v_a from public.svc_profiles p where p.deleted_at is null order by p.user_id limit 1;
  if v_a is null then
    insert into _r values (30,'(٤) إثبات وظيفي','متخطى','مفيش مستخدم في svc_profiles');
    return;
  end if;

  insert into public.svc_push_token_log (user_id, platform, ok, token_prefix)
  values (v_a, 'android', true, 'trigtest00'),
         (v_a, 'android', true, 'trigtest01');

  create temp table _prof_fake (user_id uuid primary key) on commit drop;
  create trigger trg_fake_purge after delete on _prof_fake
    for each row execute function public.svc_trg_purge_push_tokens_on_profile_delete();

  insert into _prof_fake values (v_a);

  select count(*) into v_left from public.svc_push_token_log where user_id = v_a;
  insert into _r values (31,'(٤) إثبات وظيفي','قبل الحذف', format('سطور السجل للمستخدم=%s', v_left));

  delete from _prof_fake where user_id = v_a;

  select count(*) into v_left from public.svc_push_token_log where user_id = v_a;
  insert into _r values (32,'(٤) إثبات وظيفي','بعد الحذف',
    case when v_left = 0 then 'PASS — الـtrigger مسح سطور السجل فعلًا'
         else format('FAIL — باقي %s سطر', v_left) end);

  -- الحذف الحقيقي من svc_profiles كمان: نجرّبه على سطر وهمي في جدول وهمي فقط،
  -- مش بنلمس svc_profiles نفسه
  insert into _r values (33,'(٤) إثبات وظيفي','svc_profiles', 'مالمسناهوش — الإثبات على جدول بنفس شكل المفتاح');
exception
  when others then
    insert into _r values (39,'(٤) إثبات وظيفي','FAIL', sqlstate || ' · ' || sqlerrm);
end $$;

-- (٥) نظافة
insert into _r (ord, sec, item, detail)
select 40, '(٥) نظافة', 'سطور متبقية في السجل',
       case when count(*) = 0 then 'PASS — صفر' else 'FAIL — ' || count(*) end
  from public.svc_push_token_log;

select sec, item, detail from _r order by ord;
