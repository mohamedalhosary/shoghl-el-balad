-- 141_push_service_role_grants_and_verify.sql
--
-- سبب الملف: دوال Push اتقفلت بـ`revoke all ... from public, anon, authenticated`،
-- والـrevoke من public بيشيل منح EXECUTE الافتراضي، فمفيش حد منح service_role تنفيذ.
-- النتيجة الفعلية: نداء push-send بصلاحية service_role رجع 403 / 42501.
--
-- الملف ده:
--   ١) بيمنح service_role تنفيذ على دوال Push بس، ويسيب anon/authenticated ممنوعين.
--   ٢) بيتحقق بالدليل من `has_function_privilege` — مش بيفترض.
--   ٣) بيعيد الفحوص الوظيفية للتلات أحداث + تسجيل الفشل، عشان يبقى فيه سطر PASS واحد نهائي
--      للـPush كله (الفحص (ب) القديم في 137c كان بيفشل لسبب في الفحص نفسه — 137d هو الصح).
--
-- كل المنح مكرّرة بأمان (idempotent): تشغيله أكتر من مرة مش بيغير حاجة.
--
-- 141 (بعد تشغيل 140): الفحص (د) كان بيكتب الفشل على صف بيختاره بدون ترتيب، وبعدها بيقرا
-- attempts من صف تاني (أول صف بالتاريخ) — والطلب الواحد ليه صفين (إشعار لكل مزوّد)،
-- فالقراءة كانت بترجع 0 وده FAIL في الفحص مش في النظام. الدالة سجلت المحاولة فعلًا.
-- الإصلاح: نختار الصف مرة واحدة بالـid، نكتب عليه، ونقرا من نفس الصف.

begin;

create temp table if not exists _r141 (ord integer, item text, result text, detail text);
truncate _r141;

-- ═══ ٠) حرس ═══
do $$
declare v_missing text;
begin
  if not exists (select 1 from pg_roles where rolname = 'service_role') then
    raise exception '140: دور service_role مش موجود على المشروع';
  end if;
  select string_agg(x, ' · ') into v_missing from (
    select 'svc_push_due' as x where not exists (select 1 from pg_proc p where p.pronamespace='public'::regnamespace and p.proname='svc_push_due')
    union all
    select 'svc_push_result' where not exists (select 1 from pg_proc p where p.pronamespace='public'::regnamespace and p.proname='svc_push_result')
    union all
    select 'svc_push_skip' where not exists (select 1 from pg_proc p where p.pronamespace='public'::regnamespace and p.proname='svc_push_skip')
    union all
    select 'svc_push_enqueue' where not exists (select 1 from pg_proc p where p.pronamespace='public'::regnamespace and p.proname='svc_push_enqueue')
  ) m;
  if v_missing is not null then
    raise exception '140: نفّذ 137c الأول — ناقص: %', v_missing;
  end if;
end $$;

-- ═══ ١) المنح: service_role بس ═══
revoke all on function public.svc_push_due(integer) from public, anon, authenticated;
grant execute on function public.svc_push_due(integer) to service_role;

revoke all on function public.svc_push_result(uuid, boolean, text) from public, anon, authenticated;
grant execute on function public.svc_push_result(uuid, boolean, text) to service_role;

revoke all on function public.svc_push_skip(uuid) from public, anon, authenticated;
grant execute on function public.svc_push_skip(uuid) to service_role;

revoke all on function public.svc_push_enqueue(uuid, text, text, text, jsonb, text, boolean) from public, anon, authenticated;
grant execute on function public.svc_push_enqueue(uuid, text, text, text, jsonb, text, boolean) to service_role;

-- دوال من نفس العائلة: بتمنح لو موجودة (137e بيعملها)
do $$
begin
  if exists (select 1 from pg_proc p where p.pronamespace='public'::regnamespace and p.proname='svc_push_purge') then
    execute 'revoke all on function public.svc_push_purge(integer, integer, integer, boolean) from public, anon, authenticated';
    execute 'grant execute on function public.svc_push_purge(integer, integer, integer, boolean) to service_role';
    insert into _r141 values (10, 'svc_push_purge', 'اتمنحت', 'service_role بس');
  end if;
  if exists (select 1 from pg_proc p where p.pronamespace='public'::regnamespace and p.proname='svc_push_kick_http') then
    execute 'revoke all on function public.svc_push_kick_http(text, text) from public, anon, authenticated';
    execute 'grant execute on function public.svc_push_kick_http(text, text) to service_role';
    insert into _r141 values (11, 'svc_push_kick_http', 'اتمنحت', 'service_role بس');
  end if;
end $$;

-- ═══ ٢) الدليل: has_function_privilege ═══
do $$
declare v_ok int; v_bad text;
begin
  select count(*) into v_ok
    from (values ('public.svc_push_due(integer)'),
                 ('public.svc_push_result(uuid,boolean,text)'),
                 ('public.svc_push_skip(uuid)'),
                 ('public.svc_push_enqueue(uuid,text,text,text,jsonb,text,boolean)')) f(sig)
   where has_function_privilege('service_role', f.sig, 'EXECUTE');
  if v_ok <> 4 then
    raise exception '140: service_role لسه مش قادر ينفّذ كل الدوال (% من ٤)', v_ok;
  end if;

  select string_agg(f.sig, ' · ') into v_bad
    from (values ('public.svc_push_due(integer)'),
                 ('public.svc_push_result(uuid,boolean,text)'),
                 ('public.svc_push_skip(uuid)'),
                 ('public.svc_push_enqueue(uuid,text,text,text,jsonb,text,boolean)')) f(sig)
   where has_function_privilege('authenticated', f.sig, 'EXECUTE')
      or has_function_privilege('anon', f.sig, 'EXECUTE');
  if v_bad is not null then
    raise exception '140: الدوال دي مفتوحة لغير service_role: %', v_bad;
  end if;

  insert into _r141 values (20, 'صلاحيات التنفيذ', 'PASS',
    'service_role بينفّذ الأربع دوال · anon و authenticated ممنوعين (بالدليل من has_function_privilege)');
end $$;

-- ═══ ٣) الفحوص الوظيفية (نفس 137d + الزيادة) ═══
do $$
declare
  prov1 uuid; prov2 uuid; u1 uuid; u2 uuid; res_user uuid; svc uuid; cat uuid; vil uuid; ar uuid;
  o uuid; j uuid; v_pick record; v_old text; n int; v_err text; v_lines int;
  v_row uuid; v_last text;
begin
  begin
    select p.id, p.user_id into prov1, u1 from public.svc_providers p
     where p.user_id is not null order by p.is_test, p.created_at limit 1;
    select p.id, p.user_id into prov2, u2 from public.svc_providers p
     where p.user_id is not null and p.id <> prov1 order by p.is_test, p.created_at limit 1;
    select s.id, s.category_id into svc, cat from public.svc_services s
      join public.svc_categories c on c.id = s.category_id
     where s.is_active and c.status = 'active' order by s.name_ar limit 1;
    select v.id, v.area_id into vil, ar from public.svc_villages v
      join public.svc_areas a on a.id = v.area_id where v.is_active and a.is_open order by v.name_ar limit 1;
    res_user := u1;
    if prov1 is null or prov2 is null or u2 is null or svc is null or vil is null then raise exception 'فيكستشر ناقص'; end if;

    -- (أ) طلب جديد مطابق ⇒ صف لكل مزوّد مستهدف، للمستخدم الصح، ومعلّم تجريبي
    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, is_test)
    values ('V140' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, null, svc, cat, vil, ar,
            'تحقق 140', 'quotes', 'sent', true) returning id into o;
    insert into public.svc_order_targets(order_id, provider_id) values (o, prov1), (o, prov2);

    select count(*) into n from public.svc_push_outbox where data->>'order_id' = o::text;
    if n <> 2 then raise exception '(أ) المتوقع ٢ إشعار، طلع %', n; end if;
    select count(*) into n from public.svc_push_outbox where data->>'order_id' = o::text and user_id in (u1, u2);
    if n <> 2 then raise exception '(أ) الإشعار مش لمستخدمي المزوّدين الصح'; end if;
    select count(*) into n from public.svc_push_outbox where data->>'order_id' = o::text and is_test is not true;
    if n <> 0 then raise exception '(أ) إشعار على داتا تجريبية متعلّمش إنه تجريبي'; end if;

    -- (ب) قرار التوثيق ⇒ مزوّد حالته مش approved (زي 137d)
    select id, user_id, verification_status into v_pick from public.svc_providers
     where user_id is not null and verification_status <> 'approved'
     order by case verification_status when 'needs_docs' then 1 when 'pending' then 2 when 'rejected' then 3 else 4 end,
              created_at limit 1;
    if v_pick.id is null then
      insert into _r141 values (31, '(ب) قرار التوثيق', 'معلومة', 'مفيش مزوّد حالته مش approved — الفحص محتاج واحد');
    else
      v_old := v_pick.verification_status;
      update public.svc_providers set verification_status = 'approved', verification_note = 'فحص 140' where id = v_pick.id;
      select count(*) into n from public.svc_push_outbox
       where kind = 'provider_verification' and user_id = v_pick.user_id
         and dedupe_key = 'verify:' || v_pick.id::text || ':approved';
      if n <> 1 then raise exception '(ب) المتوقع إشعار واحد للتوثيق، طلع %', n; end if;
      insert into _r141 values (31, '(ب) قرار التوثيق', 'PASS', 'مزوّد كان «' || v_old || '» ⇒ إشعار واحد لمستخدمه');
    end if;

    -- (ج) بدء الشغل ⇒ إشعار للطرفين
    insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status, is_test)
    values ('V140J' || substr(replace(gen_random_uuid()::text,'-',''),1,8), o, res_user, prov1, svc, vil, 200, 'scheduled', true)
    returning id into j;
    update public.svc_jobs set status = 'in_progress' where id = j;
    select count(*) into n from public.svc_push_outbox where kind = 'job_started' and data->>'job_id' = j::text;
    if n <> 2 then raise exception '(ج) المتوقع إشعارين لبدء الشغل، طلع %', n; end if;

    -- (د) تسجيل الفشل: نفس الصف بالـid في الكتابة والقراءة
    select id into v_row from public.svc_push_outbox
     where data->>'order_id' = o::text order by created_at limit 1;
    if v_row is null then raise exception '(د) مفيش صف في الصندوق للطلب'; end if;
    perform public.svc_push_result(v_row, false, 'اختبار فشل 141');
    select attempts, last_error into n, v_last from public.svc_push_outbox where id = v_row;
    if n <> 1 then raise exception '(د) المحاولة مش متسجلة على نفس الصف: %', n; end if;
    if coalesce(v_last, '') <> 'اختبار فشل 141' then
      raise exception '(د) سبب الفشل مش متسجل: %', coalesce(v_last, '-');
    end if;

    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then v_err := sqlerrm; end if;
  end;

  if v_err is null then
    insert into _r141 values (40, 'الفحوص الوظيفية', 'PASS',
      'طلب لمزوّدين ⇒ ٢ إشعار صح وتجريبي · قرار توثيق ⇒ إشعار واحد · بدء شغل ⇒ إشعارين · فشل إرسال ⇒ محاولة وسبب مسجلين على نفس الصف');
  else
    insert into _r141 values (40, 'الفحوص الوظيفية', 'FAIL', v_err);
  end if;
end $$;

do $$
declare n_fail int;
begin
  select count(*) into n_fail from _r141 where result = 'FAIL';
  insert into _r141 values (90, 'النتيجة', case when n_fail = 0 then 'PASS' else 'FAIL' end,
    case when n_fail = 0 then 'الصلاحيات مضبوطة والترايجرز شغّالة — الـEdge Function تقدر تنفّذ من غير 403'
         else n_fail || ' فشل' end);
end $$;

commit;

select item as "البند", result as "النتيجة", detail as "التفصيل" from _r141 order by ord;
