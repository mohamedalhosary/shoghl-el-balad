-- 115_admin_reset.sql — إعادة تعيين كلمة السر بواسطة الإدارة (من غير SMS)
--
-- محمد وافق على المسار ده: الأدمن يولّد باسورد مؤقت ويديه للمستخدم بنفسه.
-- الباسورد **مش بيتخزن** في أي مكان عندنا ولا في الـaudit — بيترجع مرة واحدة في الرد.
--
-- قبل أي تعديل، الملف بيتأكد إن الأدوات موجودة: pgcrypto (crypt + gen_salt) وصلاحية
-- الكتابة على `auth.users`. لو أي واحدة ناقصة، بيرمي رسالة واضحة **قبل** ما يلمس أي حاجة.
--
-- الصلاحية: `users.roles` — المدير العام بس (مش أي أدمن)، لأن إعادة تعيين باسورد
-- معناها الدخول على حساب حد تاني.
--
-- **تحذير مهم:** تغيير الباسورد مابيلغيش الجلسات المفتوحة (الـJWT الحالي بيفضل شغال
-- لحد ما ينتهي). لو عايز قطع الجلسات فورًا، ده محتاج حذف refresh tokens من مخطط auth —
-- خطوة زيادة محتاجة موافقة منفصلة.

begin;

-- ═══ ٠) فحص الأدوات قبل أي تعديل ═══
do $$
declare v_crypt regprocedure; v_salt regprocedure;
begin
  v_crypt := coalesce(to_regprocedure('extensions.crypt(text,text)'), to_regprocedure('public.crypt(text,text)'));
  v_salt  := coalesce(to_regprocedure('extensions.gen_salt(text)'),  to_regprocedure('public.gen_salt(text)'));
  if v_crypt is null or v_salt is null then
    raise exception '115: pgcrypto مش متاح (crypt/gen_salt) — التنفيذ متوقف، مفيش أي تعديل اتعمل';
  end if;
  if to_regclass('auth.users') is null then
    raise exception '115: جدول auth.users مش موجود — التنفيذ متوقف';
  end if;
  if not has_table_privilege(current_user, 'auth.users', 'UPDATE') then
    raise exception '115: الدور % مش قادر يعدّل auth.users — التنفيذ متوقف', current_user;
  end if;
  raise notice '115: الفحص تمام (pgcrypto + auth.users قابل للكتابة).';
end $$;

-- ═══ ١) عمود تغيير الباسورد الإجباري ═══
alter table public.svc_profiles add column if not exists must_change_password boolean not null default false;

-- ═══ ٢) الدالة ═══
create or replace function public.svc_admin_reset_password(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare
  v_alphabet text := 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_letters  text := 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ';
  v_digits   text := '23456789';
  v_pwd text := '';
  v_old text;
  v_new text;
  v_i int;
begin
  perform public.svc_require_permission('users.roles');
  if p_user is null then raise exception 'حدّد المستخدم' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.svc_profiles where user_id = p_user) then
    raise exception 'المستخدم مش موجود' using errcode = 'P0001';
  end if;
  if not exists (select 1 from auth.users where id = p_user) then
    raise exception 'حساب الدخول مش موجود' using errcode = 'P0001';
  end if;

  -- ١٠ خانات: حرف + رقم مضمونين، والباقي عشوائي من الأبجدية
  v_pwd := substr(v_letters, 1 + floor(random() * length(v_letters))::int, 1)
        || substr(v_digits,  1 + floor(random() * length(v_digits))::int, 1);
  for v_i in 1..8 loop
    v_pwd := v_pwd || substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1);
  end loop;
  -- نقلب أول خانتين لآخر النص عشان ميبقوش في مكان ثابت
  v_pwd := substr(v_pwd, 3) || substr(v_pwd, 1, 2);

  select encrypted_password into v_old from auth.users where id = p_user;

  execute 'update auth.users set encrypted_password = crypt($1, gen_salt(''bf'')), updated_at = now() where id = $2'
    using v_pwd, p_user;

  select encrypted_password into v_new from auth.users where id = p_user;
  if v_new is null then raise exception 'التحقق فشل: كلمة السر ماتكتبتش' using errcode = 'P0001'; end if;
  if v_new = v_old then raise exception 'التحقق فشل: كلمة السر مابتغيّرتش' using errcode = 'P0001'; end if;

  update public.svc_profiles set must_change_password = true where user_id = p_user;

  -- سجل تدقيق: مين عملها ولمين وامتى — من غير الباسورد
  perform public.svc_audit_write('admin_reset_password', 'profile', p_user::text,
    null, jsonb_build_object('must_change_password', true),
    'إعادة تعيين كلمة السر بواسطة الإدارة');

  return jsonb_build_object(
    'ok', true,
    'user_id', p_user,
    'temp_password', v_pwd,
    'must_change_password', true
  );
end $function$;

grant execute on function public.svc_admin_reset_password(uuid) to authenticated;
revoke all on function public.svc_admin_reset_password(uuid) from public;

-- ═══ بلوك تحقق ═══
do $$
declare
  u uuid := '11111111-1111-1111-1111-111111111101';
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  r jsonb; err text; pwd text; h_old text; h_new text; ok boolean;
begin
  begin
    perform set_config('search_path', 'public,extensions', true);

    if not exists (select 1 from auth.users where id = u) then
      raise notice '115: التحقق متخطّى — حساب الاختبار مش موجود في auth.users';
      raise exception using errcode = 'P0001', message = '__OK__';
    end if;

    -- ١. المستخدم العادي ممنوع
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_admin_reset_password(u);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'التحقق فشل: مستخدم عادي عيّن كلمة سر!'; end if;

    -- ٢. الأدمن ينفّذ
    select encrypted_password into h_old from auth.users where id = u;
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
    r := public.svc_admin_reset_password(u);
    if (r->>'ok')::boolean is not true then raise exception 'التحقق فشل: الرد مش ok'; end if;
    pwd := r->>'temp_password';
    if pwd is null or length(pwd) < 8 then raise exception 'التحقق فشل: الباسورد المؤقت قصير (%)', pwd; end if;
    if pwd !~ '[A-Za-z]' then raise exception 'التحقق فشل: مفيش حروف في الباسورد'; end if;
    if pwd !~ '[0-9]' then raise exception 'التحقق فشل: مفيش أرقام في الباسورد'; end if;

    -- ٣. الباسورد المؤقت بيدخل فعلاً، والقديم مابقاش شغال
    select encrypted_password into h_new from auth.users where id = u;
    if h_new = h_old then raise exception 'التحقق فشل: الهاش ماتغيّرش'; end if;
    execute 'select crypt($1, $2) = $2' into ok using pwd, h_new;
    if not ok then raise exception 'التحقق فشل: الباسورد المؤقت مش مطابق للهاش'; end if;
    -- الهاش القديم مابقاش يطابق الباسورد الجديد (يعني القديم باطل)
    execute 'select crypt($1, $2) = $2' into ok using pwd, h_old;
    if ok then raise exception 'التحقق فشل: الهاش القديم لسه بيطابق'; end if;

    -- ٤. العلم اتحدد
    if not (select must_change_password from public.svc_profiles where user_id = u) then
      raise exception 'التحقق فشل: must_change_password ماتحددش';
    end if;

    -- ٥. الـaudit اتسجل من غير الباسورد
    if not exists (select 1 from public.svc_audit
                    where action = 'admin_reset_password' and entity_id = u::text) then
      raise exception 'التحقق فشل: مفيش سطر تدقيق';
    end if;
    if exists (select 1 from public.svc_audit
                where action = 'admin_reset_password' and entity_id = u::text
                  and meta::text like '%' || pwd || '%') then
      raise exception 'التحقق فشل: الباسورد اتسجل في التدقيق!';
    end if;

    raise notice '115: التحقق نجح — الأدمن بس، الباسورد المؤقت بيدخل، القديم باطل، العلم والتدقيق تمام.';
    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm = '__OK__' then
      raise notice '115: خلص التحقق ورجّع كل بياناته (مفيش أي تعديل دائم).';
    else
      raise exception '115: التحقق فشل — %', sqlerrm;
    end if;
  end;
end $$;

commit;
