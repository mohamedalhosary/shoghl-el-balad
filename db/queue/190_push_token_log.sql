-- =====================================================================
-- 190_push_token_log.sql
--
-- جدول تشخيص لمحاولات تسجيل توكن الإشعارات: بنعرف منه هل التسجيل نجح
-- ولا فشل، ولإيه — من غير ما نخزّن التوكن الكامل.
--
--   • أول ١٠ حروف بس (وقيد check بيمنع أي نص أطول من كده)
--   • RLS مفعّل · المستخدم يشوف ويكتب صفّه بس · service_role كامل
--   • idempotent: create table if not exists + drop policy if exists
--
-- الدليل في آخر الملف: إدخال على صفّي ينجح · على صف حد تاني يترفض ·
-- anon مرفوض · القراءة على صفوفي بس · التوكن الطويل مرفوض.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (١) الجدول
-- ---------------------------------------------------------------------
create table if not exists public.svc_push_token_log (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid,
  platform     text,
  ok           boolean,
  token_prefix text,
  app_version  text,
  error        text,
  created_at   timestamptz not null default now(),
  constraint svc_push_token_log_prefix_len check (token_prefix is null or length(token_prefix) <= 10)
);

create index if not exists svc_push_token_log_user_created_idx
  on public.svc_push_token_log (user_id, created_at desc);

create index if not exists svc_push_token_log_created_idx
  on public.svc_push_token_log (created_at desc);

-- ---------------------------------------------------------------------
-- (٢) الصلاحيات
-- ---------------------------------------------------------------------
alter table public.svc_push_token_log enable row level security;

revoke all on public.svc_push_token_log from anon;
grant select, insert on public.svc_push_token_log to authenticated;
grant all on public.svc_push_token_log to service_role;

-- مفيش update ولا delete للمستخدم: الجدول سجل، بيتكتب ويتقري بس
revoke update, delete, truncate on public.svc_push_token_log from authenticated;

-- ---------------------------------------------------------------------
-- (٣) السياسات
-- ---------------------------------------------------------------------
drop policy if exists svc_push_token_log_insert_own on public.svc_push_token_log;
create policy svc_push_token_log_insert_own on public.svc_push_token_log
  for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists svc_push_token_log_select_own on public.svc_push_token_log;
create policy svc_push_token_log_select_own on public.svc_push_token_log
  for select to authenticated
  using (user_id = auth.uid());

insert into _r values (10,'(١) الجدول','اتعمل','svc_push_token_log + قيد طول token_prefix ≤ 10 + فهرسين');
insert into _r values (11,'(٢) صلاحيات','authenticated','select, insert · مفيش update/delete/truncate');
insert into _r values (12,'(٢) صلاحيات','anon','ممنوع تمامًا');
insert into _r values (13,'(٢) صلاحيات','service_role','all');

-- ---------------------------------------------------------------------
-- (٤) إثبات من الكتالوج
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 20, '(٤) الكتالوج', 'RLS',
       case when relrowsecurity then 'PASS — مفعّل' else 'FAIL' end
  from pg_class where oid = 'public.svc_push_token_log'::regclass;

insert into _r (ord, sec, item, detail)
select 21, '(٤) الكتالوج', 'سياسة ' || polname,
       format('cmd=%s · roles=%s · using=%s · check=%s', polcmd,
              (select string_agg(r.rolname, ',') from pg_roles r where r.oid = any(polroles)),
              coalesce(pg_get_expr(polqual, polrelid),'—'),
              coalesce(pg_get_expr(polwithcheck, polrelid),'—'))
  from pg_policy where polrelid = 'public.svc_push_token_log'::regclass
 order by polname;

insert into _r (ord, sec, item, detail)
select 22, '(٤) الكتالوج', 'صلاحيات ' || grantee,
       string_agg(privilege_type, ', ' order by privilege_type)
  from information_schema.role_table_grants
 where table_schema='public' and table_name='svc_push_token_log'
 group by grantee;

insert into _r (ord, sec, item, detail)
select 23, '(٤) الكتالوج', 'قيد طول التوكن',
       coalesce((select pg_get_constraintdef(con.oid) from pg_constraint con
                  where con.conrelid='public.svc_push_token_log'::regclass
                    and con.conname='svc_push_token_log_prefix_len'), 'FAIL — مش موجود');

-- ---------------------------------------------------------------------
-- (٥) الاختبار السلوكي — جوّه بلوك بيرجع
-- ---------------------------------------------------------------------
do $$
declare
  v_a   uuid;
  v_b   uuid;
  v_out text;
  v_ok  boolean;
  v_n   bigint;
  v_n2  bigint;
begin
  select p.id into v_a from public.svc_profiles p where p.deleted_at is null order by p.id limit 1;
  select p.id into v_b from public.svc_profiles p where p.id <> v_a and p.deleted_at is null order by p.id limit 1;
  if v_a is null or v_b is null then
    insert into _r values (30,'(٥) اختبار','متخطى','محتاج مستخدمين اتنين');
    return;
  end if;

  -- T1 إدخال على صفّي
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    insert into public.svc_push_token_log (user_id, platform, ok, token_prefix, app_version)
    values (v_a, 'android', true, 'abcdefghij', '1.0.0');
    v_ok := true; v_out := 'الإدخال نجح';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (40,'(٥) اختبار','T1 إدخال على صفّي (أ)',
    case when v_ok then 'PASS · ' else 'FAIL · ' end || v_out);

  -- T2 إدخال على صف (ب)
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    insert into public.svc_push_token_log (user_id, platform, ok, token_prefix)
    values (v_b, 'android', true, 'zzzzzzzzzz');
    v_ok := true; v_out := '⚠ عدّى — المفروض يترفض';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (41,'(٥) اختبار','T2 إدخال على صف (ب) — المفروض يترفض',
    case when v_ok then 'FAIL · ' else 'PASS · اترفض · ' end || v_out);

  -- T3 anon
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('role','anon')::text, true);
    perform set_config('role','anon',true);
    insert into public.svc_push_token_log (user_id, platform, ok, token_prefix)
    values (v_a, 'android', true, 'anonanonan');
    v_ok := true; v_out := '⚠ عدّى — anon المفروض ممنوع';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (42,'(٥) اختبار','T3 anon إدخال — المفروض يترفض',
    case when v_ok then 'FAIL · ' else 'PASS · اترفض · ' end || v_out);

  -- تحضير صف لـ(ب) كـpostgres
  insert into public.svc_push_token_log (user_id, platform, ok, token_prefix)
  values (v_b, 'ios', false, 'bbbbbbbbbb');

  -- T4 قراءة (أ) — صفوفه بس
  v_ok := false; v_out := ''; v_n := -1;
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    select count(*) filter (where token_prefix = 'abcdefghij'),
           count(*) filter (where token_prefix = 'bbbbbbbbbb')
      into v_n, v_n2
      from public.svc_push_token_log;
    v_ok := (v_n = 1 and v_n2 = 0);
    v_out := format('صفّه=%s (المتوقع 1) · صف (ب)=%s (المتوقع 0)', v_n, v_n2);
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (43,'(٥) اختبار','T4 قراءة (أ) — صفوفه بس',
    case when v_ok then 'PASS · ' else 'FAIL · ' end || v_out);

  -- T5 قراءة (ب) — ميشوفش صف (أ)
  v_ok := false; v_out := ''; v_n := -1;
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_b::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    select count(*) into v_n from public.svc_push_token_log where user_id = v_a;
    v_ok := (v_n = 0);
    v_out := format('صفوف (أ) اللي شافها (ب)=%s', v_n);
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (44,'(٥) اختبار','T5 (ب) ميشوفش صفوف (أ)',
    case when v_ok then 'PASS · ' else 'FAIL · ' end || v_out);

  -- T6 توكن طويل — القيد يرفضه
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    insert into public.svc_push_token_log (user_id, platform, ok, token_prefix)
    values (v_a, 'android', true, repeat('x', 40));
    v_ok := true; v_out := '⚠ عدّى — المفروض القيد يرفضه';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (45,'(٥) اختبار','T6 توكن 40 حرف — المفروض يترفض',
    case when v_ok then 'FAIL · ' else 'PASS · اترفض · ' end || v_out);

  -- T7 تعديل صفّي — مفيش update
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    update public.svc_push_token_log set ok = false where user_id = v_a;
    v_ok := true; v_out := '⚠ عدّى — السجل المفروض يتكتب ويتقري بس';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (46,'(٥) اختبار','T7 تعديل صفّي — المفروض يترفض',
    case when v_ok then 'FAIL · ' else 'PASS · اترفض · ' end || v_out);

  raise exception 'qa_rollback' using errcode = 'ZB011';
exception
  when sqlstate 'ZB011' then null;
  when others then
    perform set_config('role','none',true);
    insert into _r values (49,'(٥) اختبار','FAIL عام', sqlstate || ' · ' || sqlerrm);
end $$;

-- ---------------------------------------------------------------------
-- (٦) نظافة
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 50, '(٦) نظافة', 'عدد الصفوف في الجدول', count(*)::text
  from public.svc_push_token_log;

select sec, item, detail from _r order by ord, item;
