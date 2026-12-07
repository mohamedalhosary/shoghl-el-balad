-- 137c_push_notifications_fix.sql
--
-- إشعارات Push حقيقية بالنمط الصحيح: الترايجر بيسجّل الحدث في صندوق صادر (outbox)،
-- والإرسال الفعلي لـ FCM بيحصل في Edge Function اسمها push-send.
-- السبب: لو الإرسال فشل أو الشبكة وقعت، العملية الأصلية (نشر طلب / قبول عرض) ماتتضربش،
-- والحدث يفضل في الصف ويتعاد إرساله.
--
-- الأحداث المضافة هنا (الناقصة في Part 17):
--   ١) طلب جديد مطابق ⇒ لكل مزوّد مستهدف
--   ٢) عرضك ماتاخدش ⇒ للمزوّد اللي عرضه اتقفل
--   ٣) قرار التوثيق (اعتماد / رفض / محتاج مستندات)
--   ٤) موعد الشغل اتحدد · الشغل بدأ
-- الأحداث الموجودة أصلًا في الدوال (عرض جديد، قبول، إتمام، تحصيل، بلاغات) مالمسناهاش.
--
-- مفيش مفتاح FCM هنا ولا في أي رسالة. المفاتيح في secrets الـEdge Function بس.
--
-- 137c (بعد فشل 137 و137b): المشروع كان فيه svc_push_outbox قديم بـ11 عمود، و«create table if not exists»
-- عدّى من غير ما يضيف الأعمدة الجديدة فالفهرس وقع. هنا: تنظيف الكائنات القديمة، مسح الجدول
-- (بعد التأكد إنه فاضي)، إنشاء الجدول الجديد من الأول، وإعادة بناء اللي كان بيعتمد عليه.

begin;

create temp table if not exists _r137c (ord integer, item text, result text, detail text);
truncate _r137c;
create temp table if not exists _old_admin_push (args text, idargs text, ret text, had_ref boolean);
delete from _old_admin_push;

-- ═══ ٠) حرس + حالة pg_net ═══
do $$
declare v_installed boolean; v_available boolean;
begin
  if not exists (select 1 from information_schema.tables
                  where table_schema='public' and table_name='svc_order_targets') then
    raise exception '137: svc_order_targets مش موجود';
  end if;
  if not exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_device_tokens' and column_name='token') then
    raise exception '137: svc_device_tokens.token مش موجود';
  end if;

  select exists (select 1 from pg_extension where extname = 'pg_net') into v_installed;
  select exists (select 1 from pg_available_extensions where name = 'pg_net') into v_available;
  insert into _r137c values (5, '٠) pg_net', 'معلومة',
    case when v_installed then 'مثبّت على المشروع'
         when v_available then 'متاح للتثبيت بس مش مثبّت'
         else 'مش متاح' end
    || ' · التصميم مش محتاجه: Database Webhook بيقرا الصف ويبعت');
end $$;

-- ═══ ٠ب) تنظيف التصميم القديم ═══
-- كل خطوة مسجّلة في التقرير عشان تعرف بالظبط إيه اللي اتشال.
do $$
declare
  r record; v_n int; v_args text; v_idargs text; v_ret text; v_ref boolean;
begin
  -- (أ) ترايجر قديم على svc_notifications كان بيحاول يبعت بنفسه
  for r in select tgname, c.relname from pg_trigger tg
             join pg_class c on c.oid = tg.tgrelid
            where not tg.tgisinternal and tg.tgname = 'svc_notifications_push' loop
    execute format('drop trigger %I on public.%I', r.tgname, r.relname);
    insert into _r137c values (2, '١أ) ترايجر قديم', 'اتشال',
      'svc_notifications_push من ' || r.relname || ' — كان بيبعت بنفسه، بقى التسجيل من الترايجرز الجديدة');
  end loop;
  if not found then
    insert into _r137c values (2, '١أ) ترايجر قديم', 'مفيش', 'svc_notifications_push مش موجود');
  end if;

  -- (ب) svc_admin_push_outbox: نحفظ توقيعه، ونشيله، ونرجّعه على الجدول الجديد
  select pg_get_function_arguments(p.oid), pg_get_function_identity_arguments(p.oid),
         format_type(p.prorettype, null)
    into v_args, v_idargs, v_ret
    from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_admin_push_outbox'
   limit 1;
  if v_args is not null then
    select position('svc_push_outbox' in p.prosrc) > 0 into v_ref
      from pg_proc p
     where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_admin_push_outbox' limit 1;
    execute 'drop function public.svc_admin_push_outbox(' || v_idargs || ')';
    insert into _r137c values (3, '١ب) svc_admin_push_outbox', 'اتشالت مؤقتًا',
      'التوقيع: (' || v_args || ') · بيرجع ' || v_ret || case when v_ref then ' · كانت بتقرا من الجدول القديم' else '' end);
    insert into _old_admin_push(args, idargs, ret, had_ref)
    values (v_args, v_idargs, v_ret, coalesce(v_ref, false));
    insert into _r137c values (4, '١ج) إعادة بناء svc_admin_push_outbox', 'مؤجلة',
      'اتشالت بعد ما حفظت توقيعها، وهتتعاد بعد ما الجدول الجديد يتعمل (ده الترتيب الصح)');
  else
    insert into _r137c values (3, '١ب) svc_admin_push_outbox', 'مفيش', 'مش موجودة أصلًا');
  end if;

  -- (ج) دالة التسجيل القديمة بكل نسخها (الاسم واحد، التوقيعات ممكن تكون مختلفة)
  v_n := 0;
  for r in select p.oid::regprocedure as sig from pg_proc p
            where p.pronamespace = 'public'::regnamespace and p.proname = 'svc_push_enqueue' loop
    execute 'drop function ' || r.sig;
    v_n := v_n + 1;
  end loop;
  insert into _r137c values (5, '١د) svc_push_enqueue القديمة', 'اتشالت',
    v_n || ' نسخة قديمة · النسخة الجديدة بنفس الاسم بتاخد ٧ معاملات ومابتتناداش من المستخدمين');

  -- (د) الجدول القديم: بنتأكد إنه فاضي قبل المسح
  select count(*) into v_n from public.svc_push_outbox;
  if v_n > 0 then
    raise exception '137c: svc_push_outbox فيه % صف — مش هيمسح من غير قرار', v_n;
  end if;
  drop table public.svc_push_outbox;
  insert into _r137c values (6, '١هـ) الجدول القديم', 'اتشال', 'كان فاضي (٠ صف) — اتمسح واتعمل من الأول');
end $$;

-- ═══ ١) صندوق الصادر ═══
create table public.svc_push_outbox (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null,
  kind            text not null,
  title           text not null,
  body            text,
  data            jsonb not null default '{}'::jsonb,
  dedupe_key      text,
  is_test         boolean not null default false,
  status          text not null default 'pending',
  attempts        integer not null default 0,
  last_error      text,
  next_attempt_at timestamptz not null default now(),
  sent_at         timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  constraint svc_push_outbox_status_chk check (status in ('pending','sending','sent','failed','skipped')),
  constraint svc_push_outbox_kind_chk check (kind in ('order_target','quote_lost','provider_verification','job_scheduled','job_started','other')),
  constraint svc_push_outbox_dedupe_uq unique (dedupe_key)
);
create index if not exists svc_push_outbox_due_idx on public.svc_push_outbox(next_attempt_at)
  where status = 'pending';

alter table public.svc_push_outbox enable row level security;
revoke all on public.svc_push_outbox from public, anon, authenticated;

-- ═══ ٢) التسجيل (داخلية — بتتنادى من الترايجرز بس) ═══
create or replace function public.svc_push_enqueue(
  p_user uuid, p_kind text, p_title text, p_body text,
  p_data jsonb default '{}'::jsonb, p_dedupe text default null, p_is_test boolean default false)
returns uuid language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_id uuid;
begin
  if p_user is null or coalesce(btrim(p_title), '') = '' then return null; end if;
  insert into public.svc_push_outbox(user_id, kind, title, body, data, dedupe_key, is_test)
  values (p_user, p_kind, p_title, p_body, coalesce(p_data, '{}'::jsonb), p_dedupe, coalesce(p_is_test, false))
  on conflict (dedupe_key) do nothing
  returning id into v_id;
  return v_id;
end $f$;
revoke all on function public.svc_push_enqueue(uuid, text, text, text, jsonb, text, boolean) from public, anon, authenticated;

-- ═══ ٣) طلب جديد مطابق ═══
create or replace function public.svc_push_on_target()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; v_user uuid; v_svc text; v_place text;
begin
  select * into o from public.svc_orders where id = new.order_id;
  if o.id is null then return new; end if;
  select p.user_id into v_user from public.svc_providers p where p.id = new.provider_id;
  if v_user is null then return new; end if;
  select coalesce(s.name_ar, 'خدمة') into v_svc from public.svc_services s where s.id = o.service_id;
  select coalesce(v.name_ar, a.name_ar, 'منطقتك') into v_place
    from public.svc_villages v full join public.svc_areas a on a.id = v.area_id
   where coalesce(v.id, a.id) = coalesce(o.village_id, o.area_id)
   limit 1;

  perform public.svc_push_enqueue(
    v_user, 'order_target', 'طلب جديد مطابق',
    coalesce(v_svc, 'خدمة') || ' · ' || coalesce(v_place, 'منطقتك') || ' — ابعت عرضك قبل ما الطلب يتقفل',
    jsonb_build_object('order_id', o.id, 'order_code', o.code, 'link', '/order/' || o.id::text),
    'target:' || new.id::text, coalesce(o.is_test, false));
  return new;
exception when others then
  raise warning 'svc_push_on_target فشل للهدف %: %', new.id, sqlerrm;
  return new;
end $f$;
drop trigger if exists svc_push_on_target on public.svc_order_targets;
create trigger svc_push_on_target after insert on public.svc_order_targets
  for each row execute function public.svc_push_on_target();

-- ═══ ٤) عرضك ماتاخدش ═══
create or replace function public.svc_push_on_quote_lost()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare o public.svc_orders; v_user uuid;
begin
  if old.status is not distinct from new.status then return new; end if;
  if new.status not in ('rejected','lost','closed','declined','not_selected','expired') then return new; end if;

  select * into o from public.svc_orders where id = new.order_id;
  if o.id is null then return new; end if;
  -- لو العرض هو المقبول مفيش داعي لإشعار
  if o.provider_id = new.provider_id and o.agreed_price is not null then return new; end if;
  select p.user_id into v_user from public.svc_providers p where p.id = new.provider_id;
  if v_user is null then return new; end if;

  perform public.svc_push_enqueue(
    v_user, 'quote_lost', 'العرض ماتاخدش',
    'العميل اختار عرض تاني على الطلب ' || coalesce(o.code, ''),
    jsonb_build_object('order_id', o.id, 'order_code', o.code, 'quote_id', new.id, 'link', '/order/' || o.id::text),
    'quote_lost:' || new.id::text || ':' || new.status, coalesce(o.is_test, false));
  return new;
exception when others then
  raise warning 'svc_push_on_quote_lost فشل للعرض %: %', new.id, sqlerrm;
  return new;
end $f$;
drop trigger if exists svc_push_on_quote_lost on public.svc_quotes;
create trigger svc_push_on_quote_lost after update of status on public.svc_quotes
  for each row execute function public.svc_push_on_quote_lost();

-- ═══ ٥) قرار التوثيق ═══
create or replace function public.svc_push_on_provider_review()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_title text; v_body text;
begin
  if old.verification_status is not distinct from new.verification_status then return new; end if;
  if new.user_id is null then return new; end if;

  v_title := case new.verification_status
               when 'approved' then 'تم اعتماد توثيقك'
               when 'rejected' then 'توثيقك اترفض'
               when 'needs_docs' then 'محتاجين مستندات إضافية'
               when 'suspended' then 'حسابك موقوف'
               else null end;
  if v_title is null then return new; end if;
  v_body := coalesce(nullif(btrim(new.verification_note), ''), 'من حسابك تقدر تشوف التفاصيل والخطوة الجاية');

  perform public.svc_push_enqueue(
    new.user_id, 'provider_verification', v_title, v_body,
    jsonb_build_object('provider_id', new.id, 'status', new.verification_status, 'link', '/provider'),
    'verify:' || new.id::text || ':' || new.verification_status, coalesce(new.is_test, false));
  return new;
exception when others then
  raise warning 'svc_push_on_provider_review فشل للمزوّد %: %', new.id, sqlerrm;
  return new;
end $f$;
drop trigger if exists svc_push_on_provider_review on public.svc_providers;
create trigger svc_push_on_provider_review after update of verification_status on public.svc_providers
  for each row execute function public.svc_push_on_provider_review();

-- ═══ ٦) الموعد وبدء الشغل ═══
create or replace function public.svc_push_on_job()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_prov_user uuid; v_title text; v_kind text; v_key text;
begin
  select p.user_id into v_prov_user from public.svc_providers p where p.id = new.provider_id;

  if tg_op = 'INSERT' and new.scheduled_at is not null then
    v_title := 'موعد الشغل اتحدد'; v_kind := 'job_scheduled'; v_key := 'job_sched:' || new.id::text;
  elsif tg_op = 'UPDATE' and new.status = 'in_progress'
        and old.status is distinct from new.status then
    v_title := 'الشغل بدأ'; v_kind := 'job_started'; v_key := 'job_start:' || new.id::text;
  else
    return new;
  end if;

  if new.resident_id is not null then
    perform public.svc_push_enqueue(new.resident_id, v_kind, v_title,
      'الشغلانة ' || coalesce(new.code, ''),
      jsonb_build_object('job_id', new.id, 'order_id', new.order_id, 'link', '/order/' || new.order_id::text),
      v_key || ':resident', coalesce(new.is_test, false));
  end if;
  if v_prov_user is not null then
    perform public.svc_push_enqueue(v_prov_user, v_kind, v_title,
      'الشغلانة ' || coalesce(new.code, ''),
      jsonb_build_object('job_id', new.id, 'order_id', new.order_id, 'link', '/job/' || new.id::text),
      v_key || ':provider', coalesce(new.is_test, false));
  end if;
  return new;
exception when others then
  raise warning 'svc_push_on_job فشل للشغلانة %: %', new.id, sqlerrm;
  return new;
end $f$;
drop trigger if exists svc_push_on_job on public.svc_jobs;
create trigger svc_push_on_job after insert or update of status on public.svc_jobs
  for each row execute function public.svc_push_on_job();

-- ═══ ٧) الدوال اللي الـEdge Function بتناديها (service_role بس) ═══
create or replace function public.svc_push_due(p_limit integer default 50)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v jsonb;
begin
  select coalesce(jsonb_agg(x), '[]'::jsonb) into v from (
    select b.id, b.user_id, b.title, b.body, b.data, b.kind, b.is_test, b.attempts,
           coalesce((select jsonb_agg(t.token) from public.svc_device_tokens t where t.user_id = b.user_id), '[]'::jsonb) as tokens
      from public.svc_push_outbox b
     where b.status = 'pending' and b.next_attempt_at <= now()
     order by b.next_attempt_at
     limit greatest(1, least(coalesce(p_limit, 50), 200))
  ) x;
  return jsonb_build_object('ok', true, 'count', jsonb_array_length(v), 'items', v);
end $f$;
revoke all on function public.svc_push_due(integer) from public, anon, authenticated;

create or replace function public.svc_push_result(p_id uuid, p_ok boolean, p_error text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare b public.svc_push_outbox;
begin
  select * into b from public.svc_push_outbox where id = p_id for update;
  if b.id is null then return jsonb_build_object('ok', false, 'error', 'مش موجود'); end if;
  if p_ok then
    update public.svc_push_outbox set status = 'sent', sent_at = now(), attempts = attempts + 1,
           last_error = null, updated_at = now() where id = b.id;
  else
    update public.svc_push_outbox
       set attempts = attempts + 1, last_error = left(coalesce(p_error, 'خطأ'), 500), updated_at = now(),
           status = case when attempts + 1 >= 5 then 'failed' else 'pending' end,
           next_attempt_at = now() + (least(60, power(2, attempts + 1)::int) || ' minutes')::interval
     where id = b.id;
  end if;
  return jsonb_build_object('ok', true, 'attempts', b.attempts + 1);
end $f$;
revoke all on function public.svc_push_result(uuid, boolean, text) from public, anon, authenticated;

create or replace function public.svc_push_skip(p_id uuid)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  update public.svc_push_outbox
     set status = 'skipped', last_error = 'داتا تجريبية — مابتبعتش لموبايل حقيقي', updated_at = now()
   where id = p_id and status <> 'sent';
  return jsonb_build_object('ok', true);
end $f$;
revoke all on function public.svc_push_skip(uuid) from public, anon, authenticated;

insert into _r137c values (20, '١) صندوق الصادر', 'PASS',
  'svc_push_outbox + svc_push_enqueue + ٤ ترايجرز (طلب جديد · عرض ماتاخدش · قرار توثيق · موعد/بدء)');

-- ═══ ٦ب) إعادة بناء svc_admin_push_outbox — بعد الجدول، مش قبله ═══
do $$
declare v_args text; v_idargs text; v_ret text; v_ref boolean;
begin
  select args, idargs, ret, had_ref into v_args, v_idargs, v_ret, v_ref from _old_admin_push limit 1;
  if v_args is null then
    insert into _r137c values (70, '٦ب) svc_admin_push_outbox', 'مفيش', 'مفيش نسخة قديمة تتعاد');
    return;
  end if;
  if v_ret <> 'jsonb' then
    insert into _r137c values (70, '٦ب) svc_admin_push_outbox', 'معلومة',
      'اتشالت وماترجعتش: نوع الإرجاع ' || v_ret || ' مش jsonb — اللوحة تحتاج تعديل لو بتناديها');
    return;
  end if;
  execute 'create or replace function public.svc_admin_push_outbox(' || v_args || ')'
    || ' returns jsonb language sql stable security definer set search_path to public, pg_temp as $x$'
    || ' select coalesce(jsonb_agg(t order by t.created_at desc), ''[]''::jsonb) from ('
    || '   select b.id, b.user_id, b.kind, b.title, b.body, b.status, b.attempts, b.last_error,'
    || '          b.is_test, b.sent_at, b.created_at'
    || '     from public.svc_push_outbox b order by b.created_at desc limit 200) t; $x$';
  execute 'revoke all on function public.svc_admin_push_outbox(' || v_idargs || ') from public, anon';
  execute 'grant execute on function public.svc_admin_push_outbox(' || v_idargs || ') to authenticated';
  insert into _r137c values (70, '٦ب) svc_admin_push_outbox', 'PASS',
    'اتعادت بنفس الاسم ونفس التوقيع (' || v_args || ') وهي بتقرا من الجدول الجديد');
end $$;

-- ═══ ٧ب) pg_net: بس لو مثبّت فعلًا ═══
do $$
declare v_installed boolean;
begin
  select exists (select 1 from pg_extension where extname = 'pg_net') into v_installed;
  if v_installed then
    execute $x$
      create or replace function public.svc_push_kick_http(p_url text, p_secret text)
      returns bigint language sql security definer set search_path to public, pg_temp as $y$
        select net.http_post(
          url := p_url,
          headers := jsonb_build_object('content-type','application/json','x-push-secret', p_secret),
          body := '{"mode":"drain"}'::jsonb,
          timeout_milliseconds := 5000);
      $y$;
    $x$;
    execute 'revoke all on function public.svc_push_kick_http(text, text) from public, anon, authenticated';
    insert into _r137c values (60, '٧ب) pg_net', 'مثبّت', 'الطريقة الأساسية: اتكلي svc_push_kick_http(p_url, p_secret) من ترايجر svc_push_on_target (أو أي حدث) ⇒ net.http_post بينادي push-send فورًا');
  else
    insert into _r137c values (60, '٧ب) pg_net', 'مش مثبّت',
      'مش موجود على المشروع — الإرسال بيبدأ من Database Webhook أو cron خارجي بينادي push-send');
  end if;
end $$;

-- ═══ ٧ج) قراءة للوحة ═══
create or replace function public.svc_admin_push_list(p_limit integer default 100)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $f$
declare v jsonb;
begin
  perform public.svc_require_permission('orders.read');
  select coalesce(jsonb_agg(t order by t.created_at desc), '[]'::jsonb) into v from (
    select b.id, b.user_id, b.kind, b.title, b.status, b.attempts, b.last_error, b.is_test,
           b.sent_at, b.created_at,
           coalesce((select count(*) from public.svc_device_tokens d where d.user_id = b.user_id), 0) as devices
      from public.svc_push_outbox b
     order by b.created_at desc
     limit greatest(1, least(coalesce(p_limit, 100), 500))) t;
  return jsonb_build_object('ok', true, 'items', v);
end $f$;
revoke all on function public.svc_admin_push_list(integer) from public, anon;
grant execute on function public.svc_admin_push_list(integer) to authenticated;

-- ═══ ٨) تحقق حي ═══
do $$
declare
  prov1 uuid; prov2 uuid; u1 uuid; u2 uuid; res_user uuid; svc uuid; cat uuid; vil uuid; ar uuid;
  o uuid; j uuid; n int; n2 int; v_err text;
begin
  begin
    select p.id, p.user_id into prov1, u1 from public.svc_providers p where p.user_id is not null order by p.is_test, p.created_at limit 1;
    select p.id, p.user_id into prov2, u2 from public.svc_providers p where p.user_id is not null and p.id <> prov1 order by p.is_test, p.created_at limit 1;
    select s.id, s.category_id into svc, cat from public.svc_services s join public.svc_categories c on c.id = s.category_id
     where s.is_active and c.status = 'active' order by s.name_ar limit 1;
    select v.id, v.area_id into vil, ar from public.svc_villages v join public.svc_areas a on a.id = v.area_id
     where v.is_active and a.is_open order by v.name_ar limit 1;
    res_user := u1;
    if prov1 is null or prov2 is null or u2 is null or svc is null or vil is null then raise exception 'فيكستشر ناقص'; end if;

    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('V137' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, null, svc, cat, vil, ar,
            'تحقق 137', 'quotes', 'sent', null, true) returning id into o;

    -- (أ) طلب جديد مطابق لمزوّدين ⇒ صفّين في الصندوق، لكل واحد للمستخدم الصح
    insert into public.svc_order_targets(order_id, provider_id) values (o, prov1), (o, prov2);
    select count(*) into n from public.svc_push_outbox where data->>'order_id' = o::text;
    if n <> 2 then raise exception '(أ) المتوقع ٢ صف إشعار، طلع %', n; end if;
    select count(*) into n from public.svc_push_outbox where data->>'order_id' = o::text and user_id in (u1, u2);
    if n <> 2 then raise exception '(أ) الإشعار مش رايح لمستخدمي المزوّدين الصح'; end if;
    select count(*) into n from public.svc_push_outbox where data->>'order_id' = o::text and is_test is not true;
    if n <> 0 then raise exception '(أ) إشعار على داتا تجريبية معلّم عليها إنها مش تجريبية'; end if;

    -- (ب) قرار توثيق ⇒ إشعار واحد
    update public.svc_providers set verification_status = 'approved', verification_note = 'اختبار 137' where id = prov1;
    select count(*) into n from public.svc_push_outbox where kind = 'provider_verification' and user_id = u1;
    if n < 1 then raise exception '(ب) مفيش إشعار توثيق'; end if;

    -- (ج) بدء الشغل ⇒ إشعار للطرفين
    insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status, is_test)
    values ('V137J' || substr(replace(gen_random_uuid()::text,'-',''),1,8), o, res_user, prov1, svc, vil, 200, 'scheduled', true)
    returning id into j;
    update public.svc_jobs set status = 'in_progress' where id = j;
    select count(*) into n from public.svc_push_outbox where kind = 'job_started' and data->>'job_id' = j::text;
    if n <> 2 then raise exception '(ج) المتوقع إشعارين لبدء الشغل، طلع %', n; end if;

    -- (د) الإرسال الفاشل بيتسجل ويتعاد من غير ما يضرب العملية
    perform public.svc_push_result(b.id, false, 'اختبار فشل')
      from (select id from public.svc_push_outbox where data->>'order_id' = o::text limit 1) b;
    select attempts into n2 from public.svc_push_outbox where data->>'order_id' = o::text order by created_at limit 1;
    if n2 <> 1 then raise exception '(د) المحاولة مش متسجلة: %', n2; end if;

    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then v_err := sqlerrm; end if;
  end;

  if v_err is null then
    insert into _r137c values (40, '٢) تحقق حي', 'PASS',
      'طلب لمزوّدين ⇒ ٢ إشعار للمستخدمين الصح ومعلّم تجريبي · قرار توثيق ⇒ إشعار · بدء شغل ⇒ إشعارين · فشل إرسال ⇒ محاولة مسجلة');
  else
    insert into _r137c values (40, '٢) تحقق حي', 'FAIL', v_err);
  end if;
end $$;

do $$
declare n_pass int; n_fail int; n_other int;
begin
  select count(*) filter (where result = 'PASS'),
         count(*) filter (where result = 'FAIL'),
         count(*) filter (where result <> 'PASS' and result <> 'FAIL')
    into n_pass, n_fail, n_other from _r137c;
  insert into _r137c values (90, 'النتيجة', case when n_fail = 0 then 'PASS' else 'FAIL' end,
    'نجح ' || n_pass || ' · فشل ' || n_fail || ' · معلومة ' || n_other);
end $$;

commit;

select item as "البند", result as "النتيجة", detail as "التفصيل" from _r137c order by ord;
