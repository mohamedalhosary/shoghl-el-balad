-- =====================================================================
-- 166_device_tokens_delete_and_claim.sql
--
-- تكميل لـ165:
--   (١) DELETE لـ authenticated + سياسة svc_tokens_delete_own
--   (٢) دالة svc_device_token_claim(p_token, p_platform) security definer
--       بتنقل التوكن لـauth.uid() مهما كان صاحبه القديم — عشان حالة
--       تبديل الحساب على نفس الجهاز (اللي 165 سابها مكسورة: T8)
--   (٣) دليل حقيقي: (ب) ياخد توكن (أ) عن طريق الدالة · الصف يفضل واحد ·
--       anon مايقدرش ينفّذها · الحذف على صفّي يعدّي وعلى صف غيري لأ
--
-- كل حاجة idempotent. الاختبارات جوّه بلوك بيرجع — صفر أثر.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- =====================================================================
-- (١) DELETE
-- =====================================================================
grant delete on public.svc_device_tokens to authenticated;

drop policy if exists svc_tokens_delete_own on public.svc_device_tokens;
create policy svc_tokens_delete_own on public.svc_device_tokens
  for delete to authenticated
  using (user_id = auth.uid());

insert into _r values (10,'(١) حذف','صلاحية','GRANT DELETE ... TO authenticated');
insert into _r values (11,'(١) حذف','سياسة','svc_tokens_delete_own · FOR DELETE · USING (user_id = auth.uid())');

-- =====================================================================
-- (٢) دالة الاستحواذ على التوكن
-- =====================================================================
create or replace function public.svc_device_token_claim(
  p_token    text,
  p_platform text
) returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_uid      uuid := auth.uid();
  v_id       uuid;
  v_old      uuid;
  v_has_plat boolean;
  v_has_upd  boolean;
  v_cols     text;
  v_vals     text;
  v_sets     text;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;
  if p_token is null or btrim(p_token) = '' then
    return jsonb_build_object('ok', false, 'error', 'token_required');
  end if;

  select exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_device_tokens'
                    and column_name='platform') into v_has_plat;
  select exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_device_tokens'
                    and column_name='updated_at') into v_has_upd;

  select t.id, t.user_id into v_id, v_old
    from public.svc_device_tokens t
   where t.token = p_token
   for update;

  if v_id is null then
    v_cols := 'token, user_id';
    v_vals := format('%L, %L::uuid', p_token, v_uid);
    if v_has_plat and p_platform is not null then
      v_cols := v_cols || ', platform';
      v_vals := v_vals || format(', %L', p_platform);
    end if;
    execute format('insert into public.svc_device_tokens (%s) values (%s) returning id', v_cols, v_vals)
      into v_id;
    return jsonb_build_object('ok', true, 'action', 'inserted', 'id', v_id, 'user_id', v_uid);
  end if;

  v_sets := format('user_id = %L::uuid', v_uid);
  if v_has_plat and p_platform is not null then
    v_sets := v_sets || format(', platform = %L', p_platform);
  end if;
  if v_has_upd then
    v_sets := v_sets || ', updated_at = now()';
  end if;

  execute format('update public.svc_device_tokens set %s where id = %L', v_sets, v_id);

  return jsonb_build_object('ok', true, 'action', 'reassigned', 'id', v_id,
                            'previous_user', v_old, 'user_id', v_uid);
end $fn$;

revoke all on function public.svc_device_token_claim(text, text) from public;
revoke all on function public.svc_device_token_claim(text, text) from anon;
grant execute on function public.svc_device_token_claim(text, text) to authenticated;
grant execute on function public.svc_device_token_claim(text, text) to service_role;

-- ------------------------------------------------------------------ إثبات من الكتالوج
insert into _r (ord, sec, item, detail)
select 20, '(٢) الدالة', 'التعريف',
       format('(%s) → %s · security definer=%s · search_path=%s',
              pg_get_function_identity_arguments(p.oid),
              pg_get_function_result(p.oid),
              p.prosecdef,
              coalesce(array_to_string(p.proconfig, ', '), '⚠ مش مضبوط'))
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_device_token_claim';

insert into _r (ord, sec, item, detail)
select 21, '(٢) الدالة', 'ACL',
       coalesce(array_to_string(p.proacl::text[], ' | '), 'default (PUBLIC execute)')
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_device_token_claim';

insert into _r (ord, sec, item, detail)
select 22, '(٢) الدالة', 'anon مايقدرش ينفّذها',
       case when has_function_privilege('anon', 'public.svc_device_token_claim(text,text)', 'execute')
            then 'FAIL — anon عنده execute'
            else 'PASS — anon ممنوع' end;

insert into _r (ord, sec, item, detail)
select 23, '(٢) الدالة', 'authenticated تنفّذها',
       case when has_function_privilege('authenticated', 'public.svc_device_token_claim(text,text)', 'execute')
            then 'PASS' else 'FAIL — authenticated ممنوع' end;

-- =====================================================================
-- أداة بناء أعمدة الإدخال (نفس فكرة 165)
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
-- (٣) الاختبار
-- =====================================================================
do $$
declare
  v_a    uuid;
  v_b    uuid;
  v_tok  text;
  v_cols text;
  v_vals text;
  v_res  jsonb;
  v_out  text;
  v_ok   boolean;
  v_n    bigint;
  v_own  uuid;
begin
  select p.id into v_a from public.svc_profiles p where p.deleted_at is null order by p.id limit 1;
  select p.id into v_b from public.svc_profiles p where p.id <> v_a and p.deleted_at is null order by p.id limit 1;
  if v_a is null or v_b is null then
    insert into _r values (30,'(٣) اختبار','متخطى','محتاج مستخدمين اتنين');
    return;
  end if;

  v_tok := 'qa-166-' || replace(gen_random_uuid()::text, '-', '');

  -- توكن على اسم (أ) كـpostgres
  select cols, vals into v_cols, v_vals from pg_temp.tok_ins(v_a, v_tok);
  execute format('insert into public.svc_device_tokens (%s) values (%s)', v_cols, v_vals);
  insert into _r values (31,'(٣) اختبار','تحضير', format('توكن على اسم (أ) = %s', v_a));

  -- ---------------------------------------------------------------- V1 (ب) يستحوذ على التوكن عن طريق الدالة
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_b::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    select public.svc_device_token_claim(v_tok, 'android') into v_res;
    v_ok := coalesce((v_res->>'ok')::boolean, false);
    v_out := v_res::text;
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (32,'(٣) اختبار','V1 (ب) يستحوذ على توكن (أ) بالدالة',
    case when v_ok then 'PASS · ' else 'FAIL · ' end || v_out);

  -- ---------------------------------------------------------------- V2 الصف واحد وصاحبه (ب)
  select count(*) into v_n from public.svc_device_tokens where token = v_tok;
  select t.user_id into v_own from public.svc_device_tokens t where t.token = v_tok;
  insert into _r values (33,'(٣) اختبار','V2 الحالة بعد الاستحواذ',
    case when v_n = 1 and v_own = v_b then 'PASS · ' else 'FAIL · ' end ||
    format('عدد الصفوف=%s · الصاحب=%s · المتوقع=%s', v_n, v_own, v_b));

  -- ---------------------------------------------------------------- V3 anon
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('role','anon')::text, true);
    perform set_config('role','anon',true);
    select public.svc_device_token_claim(v_tok, 'android') into v_res;
    v_ok := true; v_out := '⚠ anon نفّذها — المفروض يترفض';
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (34,'(٣) اختبار','V3 anon ينفّذ الدالة — المفروض يترفض',
    case when v_ok then 'FAIL · ' else 'PASS · اترفض · ' end || v_out);

  -- ---------------------------------------------------------------- V4 حذف صفّي
  v_ok := false; v_out := ''; v_n := -1;
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_b::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    execute format('delete from public.svc_device_tokens where token = %L', v_tok);
    get diagnostics v_n = row_count;
    v_ok := (v_n = 1);
    v_out := format('عدد الصفوف المحذوفة=%s', v_n);
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (35,'(٣) اختبار','V4 (ب) يحذف صفّه — المفروض يعدّي',
    case when v_ok then 'PASS · ' else 'FAIL · ' end || v_out);

  -- ---------------------------------------------------------------- V5 حذف صف حد تاني
  select cols, vals into v_cols, v_vals from pg_temp.tok_ins(v_a, v_tok || '-x');
  execute format('insert into public.svc_device_tokens (%s) values (%s)', v_cols, v_vals);

  v_ok := false; v_out := ''; v_n := -1;
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_b::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    execute format('delete from public.svc_device_tokens where token = %L', v_tok || '-x');
    get diagnostics v_n = row_count;
    v_ok := (v_n = 0);
    v_out := format('عدد الصفوف المحذوفة=%s', v_n);
  exception when others then
    v_ok := true; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (36,'(٣) اختبار','V5 (ب) يحذف صف (أ) — المفروض صفر',
    case when v_ok then 'PASS · ' else 'FAIL · ' end || v_out);

  -- ---------------------------------------------------------------- V6 توكن جديد تمامًا عن طريق الدالة
  v_ok := false; v_out := '';
  begin
    perform set_config('role','none',true);
    perform set_config('request.jwt.claims', json_build_object('sub', v_b::text, 'role','authenticated')::text, true);
    perform set_config('role','authenticated',true);
    select public.svc_device_token_claim(v_tok || '-new', 'ios') into v_res;
    v_ok := coalesce((v_res->>'ok')::boolean, false) and v_res->>'action' = 'inserted';
    v_out := v_res::text;
  exception when others then
    v_ok := false; v_out := sqlstate || ' · ' || sqlerrm;
  end;
  perform set_config('role','none',true);
  insert into _r values (37,'(٣) اختبار','V6 توكن جديد عن طريق الدالة',
    case when v_ok then 'PASS · ' else 'FAIL · ' end || v_out);

  raise exception 'qa_rollback' using errcode = 'ZB010';
exception
  when sqlstate 'ZB010' then null;
  when others then
    perform set_config('role','none',true);
    insert into _r values (39,'(٣) اختبار','FAIL عام', sqlstate || ' · ' || sqlerrm);
end $$;

-- =====================================================================
-- (٤) نظافة + الحالة النهائية
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 40, '(٤) نظافة', 'صفوف اختبار متبقية',
       case when count(*) = 0 then 'PASS — صفر' else 'FAIL — لسه ' || count(*) end
  from public.svc_device_tokens where token like 'qa-166%';

insert into _r (ord, sec, item, detail)
select 41, '(٤) نظافة', 'سياسة ' || polname,
       format('cmd=%s · using=%s · check=%s', polcmd,
              coalesce(pg_get_expr(polqual, polrelid),'—'),
              coalesce(pg_get_expr(polwithcheck, polrelid),'—'))
  from pg_policy where polrelid = 'public.svc_device_tokens'::regclass
 order by polname;

insert into _r (ord, sec, item, detail)
select 42, '(٤) نظافة', 'صلاحيات ' || grantee,
       string_agg(privilege_type, ', ' order by privilege_type)
  from information_schema.role_table_grants
 where table_schema='public' and table_name='svc_device_tokens'
 group by grantee;

-- =====================================================================
select sec, item, detail from _r order by ord, item;
