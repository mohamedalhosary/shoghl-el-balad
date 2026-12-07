-- =====================================================================
-- 165_device_tokens_grants_and_rls.sql
--
-- المشكلة: svc_device_tokens عليها RLS وسياسة SELECT بس، و authenticated
-- معاها SELECT/REFERENCES/TRIGGER من غير INSERT ولا UPDATE.
-- فالتطبيق بياخد توكن FCM، يحاول upsert(onConflict: 'token')، يترفض،
-- والخطأ بيروح debugPrint — يعني التوكن بيضيع بصمت.
--
-- الملف بيعمل:
--   (٠) قراءة الحالة قبل: الأعمدة · الفهارس · RLS · السياسات · الصلاحيات
--   (١) GRANT INSERT/UPDATE لـ authenticated + صلاحيات كاملة لـ service_role
--   (٢) سياسة INSERT (مع user_id = auth.uid())
--   (٣) سياسة UPDATE (USING + WITH CHECK على نفس الشرط)
--   (٤) قراءة الحالة بعد من الكتالوج — إثبات
--   (٥) اختبار سلوكي حقيقي: إدخال/تحديث على صفّي يعدّي، وعلى صف غيري يترفض
--       + سيناريو upsert onConflict: 'token' بالظبط
--   (٦) تأكيد إن مفيش صف اختبار فضل
--
-- كل حاجة idempotent. الاختبارات كلها جوّه بلوك بيرجع — صفر أثر على القاعدة.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- =====================================================================
-- (٠) قبل
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 10, '(٠) قبل', 'RLS', format('مفعّل=%s · إجباري=%s', relrowsecurity, relforcerowsecurity)
  from pg_class where oid = 'public.svc_device_tokens'::regclass;

insert into _r (ord, sec, item, detail)
select 11, '(٠) قبل', 'عمود ' || column_name,
       format('%s · %s%s', data_type,
              case when is_nullable='NO' then 'NOT NULL' else 'nullable' end,
              coalesce(' · default ' || left(column_default,40), ''))
  from information_schema.columns
 where table_schema='public' and table_name='svc_device_tokens'
 order by ordinal_position;

insert into _r (ord, sec, item, detail)
select 12, '(٠) قبل', 'فهرس ' || indexname, indexdef
  from pg_indexes where schemaname='public' and tablename='svc_device_tokens';

insert into _r (ord, sec, item, detail)
select 13, '(٠) قبل', 'سياسة ' || polname,
       format('cmd=%s · using=%s · check=%s',
              polcmd,
              coalesce(pg_get_expr(polqual, polrelid), '—'),
              coalesce(pg_get_expr(polwithcheck, polrelid), '—'))
  from pg_policy where polrelid = 'public.svc_device_tokens'::regclass;

insert into _r (ord, sec, item, detail)
select 14, '(٠) قبل', 'صلاحيات ' || grantee,
       string_agg(privilege_type, ', ' order by privilege_type)
  from information_schema.role_table_grants
 where table_schema='public' and table_name='svc_device_tokens'
 group by grantee;

-- هل فيه unique على token؟ الـupsert من غيرها مش هيعرف يشتغل أصلاً
insert into _r (ord, sec, item, detail)
select 15, '(٠) قبل', 'unique على token',
       case when exists (
              select 1 from pg_indexes
               where schemaname='public' and tablename='svc_device_tokens'
                 and indexdef ilike '%unique%' and indexdef ilike '%(token)%')
            then 'PASS — موجود'
            else 'FAIL — مفيش unique على token، الـupsert هيفشل مهما كانت الصلاحيات'
       end;

-- =====================================================================
-- (١) الصلاحيات
-- =====================================================================
grant select, insert, update on public.svc_device_tokens to authenticated;
grant all on public.svc_device_tokens to service_role;

-- أي sequence مرتبط بالجدول (لو الـid serial)
do $$
declare s record;
begin
  for s in
    select distinct quote_ident(n.nspname)||'.'||quote_ident(c.relname) as seq
      from pg_class t
      join pg_depend d on d.refobjid = t.oid and d.refclassid = 'pg_class'::regclass
      join pg_class c on c.oid = d.objid and c.relkind = 'S'
      join pg_namespace n on n.oid = c.relnamespace
     where t.oid = 'public.svc_device_tokens'::regclass
  loop
    execute format('grant usage, select on sequence %s to authenticated', s.seq);
    execute format('grant all on sequence %s to service_role', s.seq);
    insert into _r values (20,'(١) صلاحيات','sequence', s.seq || ' → authenticated usage+select · service_role all');
  end loop;
end $$;

insert into _r values (21,'(١) صلاحيات','جدول',
  'authenticated: select, insert, update · service_role: all');

-- =====================================================================
-- (٢) + (٣) السياسات
-- =====================================================================
alter table public.svc_device_tokens enable row level security;

drop policy if exists svc_tokens_insert_own on public.svc_device_tokens;
create policy svc_tokens_insert_own on public.svc_device_tokens
  for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists svc_tokens_update_own on public.svc_device_tokens;
create policy svc_tokens_update_own on public.svc_device_tokens
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

insert into _r values (30,'(٢/٣) سياسات','svc_tokens_insert_own',
  'FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid())');
insert into _r values (31,'(٢/٣) سياسات','svc_tokens_update_own',
  'FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid())');

-- =====================================================================
-- (٤) بعد — من الكتالوج
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 40, '(٤) بعد', 'سياسة ' || polname,
       format('cmd=%s · using=%s · check=%s',
              polcmd,
              coalesce(pg_get_expr(polqual, polrelid), '—'),
              coalesce(pg_get_expr(polwithcheck, polrelid), '—'))
  from pg_policy where polrelid = 'public.svc_device_tokens'::regclass
 order by polname;

insert into _r (ord, sec, item, detail)
select 41, '(٤) بعد', 'صلاحيات ' || grantee,
       string_agg(privilege_type, ', ' order by privilege_type)
  from information_schema.role_table_grants
 where table_schema='public' and table_name='svc_device_tokens'
 group by grantee;

-- إثبات إن authenticated معاها فعلاً insert+update (مش بالنية)
insert into _r (ord, sec, item, detail)
select 42, '(٤) بعد', 'تأكيد الصلاحيات',
       case when (select count(*) from information_schema.role_table_grants
                   where table_schema='public' and table_name='svc_device_tokens'
                     and grantee='authenticated'
                     and privilege_type in ('INSERT','UPDATE','SELECT')) = 3
            then 'PASS — authenticated عندها SELECT + INSERT + UPDATE'
            else 'FAIL — لسه ناقص: ' || coalesce((select string_agg(privilege_type, ',')
                     from information_schema.role_table_grants
                    where table_schema='public' and table_name='svc_device_tokens'
                      and grantee='authenticated'), 'مفيش')
       end;

insert into _r (ord, sec, item, detail)
select 43, '(٤) بعد', 'تأكيد السياسات',
       case when (select count(*) from pg_policy
                   where polrelid='public.svc_device_tokens'::regclass
                     and polname in ('svc_tokens_insert_own','svc_tokens_update_own')) = 2
            then 'PASS — السياستين موجودتين'
            else 'FAIL — واحدة منهم مش موجودة' end;

-- =====================================================================
-- أداة: بناء أعمدة وقيم الإدخال (token + user_id + أي عمود إلزامي من غير default)
-- =====================================================================
create or replace function pg_temp.tok_ins(p_uid uuid, p_tok text, out cols text, out vals text)
language sql as $fn$
  with base as (
    select 'user_id' as c, 0 as ord, quote_literal(p_uid::text) || '::uuid' as v
    union all
    select 'token', 1, quote_literal(coalesce(p_tok,''))
    union all
    select column_name, 2,
           case
             when data_type in ('text','character varying','character') then quote_literal('qa')
             when data_type = 'boolean' then 'false'
             when data_type like 'timestamp%' then 'now()'
             when data_type = 'uuid' then 'gen_random_uuid()'
             when data_type in ('integer','bigint','smallint','numeric') then '0'
             when data_type = 'jsonb' then quote_literal('{}') || '::jsonb'
             else 'null'
           end
      from information_schema.columns
     where table_schema='public' and table_name='svc_device_tokens'
       and is_nullable='NO' and column_default is null
       and column_name not in ('user_id','token')
  )
  select string_agg(quote_ident(c), ', ' order by ord, c),
         string_agg(v, ', ' order by ord, c)
    from base;
$fn$;

-- =====================================================================
-- (٥) الاختبار السلوكي — جوّه بلوك بيرجع
-- =====================================================================
do $$
declare
  v_a    uuid;
  v_b    uuid;
  v_tok  text;
  v_tokb text;
  v_cols text;
  v_vals text;
  v_uid  uuid;
  v_out  text;
  v_ok   boolean;
  v_n    bigint;
begin
  select p.id into v_a from public.svc_profiles p where p.deleted_at is null order by p.id limit 1;
  select p.id into v_b from public.svc_profiles p where p.id <> v_a and p.deleted_at is null order by p.id limit 1;

  if v_a is null or v_b is null then
    insert into _r values (50,'(٥) اختبار','متخطى','محتاج مستخدمين اتنين على الحي');
    return;
  end if;

  v_tok  := 'qa-165-'   || replace(gen_random_uuid()::text, '-', '');
  v_tokb := 'qa-165-b-' || replace(gen_random_uuid()::text, '-', '');

  insert into _r values (51,'(٥) اختبار','مستخدم أ', v_a::text);
  insert into _r values (52,'(٥) اختبار','مستخدم ب', v_b::text);

  -- ---------------------------------------------------------------- T1 إدخال على صفّي
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    select auth.uid() into v_uid;
    select cols, vals into v_cols, v_vals from pg_temp.tok_ins(v_a, v_tok);
    execute format('insert into public.svc_device_tokens (%s) values (%s)', v_cols, v_vals);
    v_ok := true; v_out := 'الإدخال نجح';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (60,'(٥) اختبار','T1 إدخال توكن على صفّي (أ)',
    case when v_ok then 'PASS · ' else 'FAIL · ' end || v_out ||
    case when v_uid is null then ' · ⚠ auth.uid() رجعت null'
         when v_uid <> v_a then ' · ⚠ auth.uid()=' || v_uid
         else ' · auth.uid()=' || v_uid end);

  -- ---------------------------------------------------------------- T2 upsert onConflict token — نفس المستخدم
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    select cols, vals into v_cols, v_vals from pg_temp.tok_ins(v_a, v_tok);
    perform set_config('role','authenticated',true);
    execute format('insert into public.svc_device_tokens (%s) values (%s) on conflict (token) do update set user_id = excluded.user_id', v_cols, v_vals);
    v_ok := true; v_out := 'الـupsert نجح';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  select count(*) into v_n from public.svc_device_tokens where token = v_tok;
  insert into _r values (61,'(٥) اختبار','T2 upsert onConflict: token (نفس المستخدم)',
    case when v_ok then 'PASS · ' else 'FAIL · ' end || v_out || format(' · عدد الصفوف بالتوكن=%s', v_n));

  -- ---------------------------------------------------------------- T3 إدخال على صف حد تاني
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    select cols, vals into v_cols, v_vals from pg_temp.tok_ins(v_b, 'qa-165-x-' || v_tok);
    perform set_config('role','authenticated',true);
    execute format('insert into public.svc_device_tokens (%s) values (%s)', v_cols, v_vals);
    v_ok := true; v_out := '⚠ عدّى — المفروض يترفض';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (62,'(٥) اختبار','T3 إدخال على صف (ب) — المفروض يترفض',
    case when v_ok then 'FAIL · ' else 'PASS · اترفض · ' end || v_out);

  -- ---------------------------------------------------------------- تحضير صف لـ(ب) كـpostgres
  begin
    perform set_config('role','none',true);
    select cols, vals into v_cols, v_vals from pg_temp.tok_ins(v_b, v_tokb);
    execute format('insert into public.svc_device_tokens (%s) values (%s)', v_cols, v_vals);
    insert into _r values (63,'(٥) اختبار','تحضير صف (ب)','اتزرع');
  exception when others then
    insert into _r values (63,'(٥) اختبار','تحضير صف (ب)','تعذر: ' || sqlstate || ' · ' || sqlerrm);
  end;

  -- ---------------------------------------------------------------- T4 تحديث صف حد تاني
  v_ok := false; v_out := ''; v_n := -1;
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    execute format('update public.svc_device_tokens set user_id = user_id where token = %L', v_tokb);
    get diagnostics v_n = row_count;
    v_ok := (v_n = 0);
    v_out := format('عدد الصفوف المتأثرة=%s', v_n);
  exception when others then
    v_ok := true; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (64,'(٥) اختبار','T4 تحديث صف (ب) — المفروض صفر صفوف',
    case when v_ok then 'PASS · ' else 'FAIL · ' end || v_out);

  -- ---------------------------------------------------------------- T5 نقل صفّي لمستخدم تاني (WITH CHECK)
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    execute format('update public.svc_device_tokens set user_id = %L::uuid where token = %L', v_b, v_tok);
    v_ok := true; v_out := '⚠ عدّى — المفروض يترفض بالـWITH CHECK';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (65,'(٥) اختبار','T5 نقل صفّي لمستخدم تاني — المفروض يترفض',
    case when v_ok then 'FAIL · ' else 'PASS · اترفض · ' end || v_out);

  -- ---------------------------------------------------------------- T6 anon
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('role','anon')::text, true);
    select cols, vals into v_cols, v_vals from pg_temp.tok_ins(v_a, 'qa-165-anon-' || v_tok);
    perform set_config('role','anon',true);
    execute format('insert into public.svc_device_tokens (%s) values (%s)', v_cols, v_vals);
    v_ok := true; v_out := '⚠ عدّى — anon المفروض ممنوع';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (66,'(٥) اختبار','T6 anon إدخال — المفروض يترفض',
    case when v_ok then 'FAIL · ' else 'PASS · اترفض · ' end || v_out);

  -- ---------------------------------------------------------------- T7 تحديث صفّي أنا — المفروض يعدّي
  v_ok := false; v_out := ''; v_n := -1;
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    execute format('update public.svc_device_tokens set user_id = user_id where token = %L', v_tok);
    get diagnostics v_n = row_count;
    v_ok := (v_n = 1);
    v_out := format('عدد الصفوف المتأثرة=%s', v_n);
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (67,'(٥) اختبار','T7 تحديث صفّي أنا — المفروض صف واحد',
    case when v_ok then 'PASS · ' else 'FAIL · ' end || v_out);

  -- ---------------------------------------------------------------- T8 upsert على توكن ملك مستخدم تاني
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_a::text, 'role','authenticated')::text, true);
    select cols, vals into v_cols, v_vals from pg_temp.tok_ins(v_a, v_tokb);
    perform set_config('role','authenticated',true);
    execute format('insert into public.svc_device_tokens (%s) values (%s) on conflict (token) do update set user_id = excluded.user_id', v_cols, v_vals);
    v_ok := true; v_out := 'عدّى';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (68,'(٥) اختبار','T8 upsert على توكن ملك (ب) من (أ)',
    case when v_ok then 'PASS · عدّى' else 'FAIL · اترفض · ' end || v_out);

  raise exception 'qa_rollback' using errcode = 'ZB009';
exception
  when sqlstate 'ZB009' then null;
  when others then
    perform set_config('role','none',true);
    insert into _r values (69,'(٥) اختبار','FAIL عام', sqlstate || ' · ' || sqlerrm);
end $$;

-- =====================================================================
-- (٦) تأكيد إن مفيش صف اختبار فضل
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 70, '(٦) نظافة', 'صفوف اختبار متبقية',
       case when count(*) = 0 then 'PASS — صفر'
            else 'FAIL — لسه ' || count(*) || ' صف' end
  from public.svc_device_tokens where token like 'qa-165%';

insert into _r (ord, sec, item, detail)
select 71, '(٦) نظافة', 'عدد التوكنات الكلي', count(*)::text from public.svc_device_tokens;

-- =====================================================================
select sec, item, detail from _r order by ord, item;
