-- 097_084_syntax_fix.sql — 084 كامل بعد إصلاح خطأ الـCASE جوه IF
--
-- الخطأ اللي منع إنشاء الجدول:
--   ERROR 42601: syntax error at end of input
--   LINE 60: if v_recent >= case when uid is null then 60 else 20 end then
--
-- السبب: `case ... end` جوه `IF` بدون أقواس — محلّل plpgsql بيشوف `end` ويقفل البلوك
-- بدل ما يقفل الـCASE. الحل: أقواس حوالين التعبير كله.
--
-- الملف ده = 084 بالكامل بعد التصحيح + تحقق في الآخر إن الجدول والدوال التلاتة اتعملوا.
-- آمن يتنفّذ أكتر من مرة (create ... if not exists + create or replace).
--
-- الترتيب: 097 **قبل** 095 (لأن 095 بيعرّف svc_admin_errors_summary اللي بتقرا من svc_errors).

begin;

create table if not exists public.svc_errors (
  id bigserial primary key,
  user_id uuid,
  rpc text not null,
  code text,
  message text,
  payload jsonb not null default '{}'::jsonb,
  app_version text,
  platform text,
  is_test boolean not null default false,
  created_at timestamp with time zone not null default now()
);

create index if not exists svc_errors_created_idx on public.svc_errors(created_at desc);
create index if not exists svc_errors_rpc_idx on public.svc_errors(rpc, created_at desc);

alter table public.svc_errors enable row level security;
-- مفيش أي سياسة قراءة للمستخدم: القراءة من دالة الأدمن بس
revoke insert, update, delete, select on public.svc_errors from authenticated, anon;

-- ---------------------------------------------------------------------------
-- التسجيل (من التطبيق)
-- ---------------------------------------------------------------------------
create or replace function public.svc_log_error(
  p_rpc text,
  p_code text default null,
  p_message text default null,
  p_payload jsonb default null,
  p_app_version text default null,
  p_platform text default null
)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  v_payload jsonb := '{}'::jsonb;
  v_msg text;
  v_recent int;
  v_id bigint;
begin
  if btrim(coalesce(p_rpc, '')) = '' then
    return jsonb_build_object('ok', false, 'error', 'rpc_required');
  end if;

  -- حد أقصى 20 خطأ في الساعة للمستخدم (ومن غير مستخدم: 60) عشان ميتحوّلش لسلاح
  select count(*) into v_recent from public.svc_errors e
   where e.created_at > now() - interval '1 hour'
     and ((uid is not null and e.user_id = uid) or (uid is null and e.user_id is null));
  if v_recent >= (case when uid is null then 60 else 20 end) then
    return jsonb_build_object('ok', false, 'error', 'rate_limited');
  end if;

  -- تنقية الحمولة: مفاتيح بسيطة بس، ومفاتيح حساسة ممنوعة، وأقصى 10 مفاتيح
  select coalesce(jsonb_object_agg(k, left(coalesce(val, ''), 200)), '{}'::jsonb)
    into v_payload
    from (select key as k, value #>> '{}' as val
            from jsonb_each((case when jsonb_typeof(coalesce(p_payload, '{}'::jsonb)) = 'object'
                                  then p_payload else '{}'::jsonb end))
           where key ~* '^[a-z0-9_]{1,40}$'
             and key !~* '(token|pass|secret|otp|code_|card|cvv|pin|auth|phone|email|address|name|body|message_text)'
           limit 10) s;

  -- تنقية الرسالة: أي رقم طويل (تليفون/كارت/كود) بيتشال
  v_msg := left(regexp_replace(coalesce(p_message, ''), '[0-9]{6,}', '[num]', 'g'), 300);

  insert into public.svc_errors(user_id, rpc, code, message, payload, app_version, platform)
  values (uid, left(btrim(p_rpc), 80), left(coalesce(p_code, ''), 40), v_msg, v_payload,
          left(coalesce(p_app_version, ''), 30), left(coalesce(p_platform, ''), 20))
  returning id into v_id;

  return jsonb_build_object('ok', true, 'id', v_id);
end $function$;

-- ---------------------------------------------------------------------------
-- قراءة الأدمن: تجميع بنفس الخطأ
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_errors(p_since timestamp with time zone default null, p_limit integer default 100)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_since timestamp with time zone := coalesce(p_since, now() - interval '24 hours');
begin
  perform public.svc_require_permission('dashboard.read');
  return coalesce((select jsonb_agg(t order by t.hits desc, t.last_at desc) from (
    select e.rpc, e.code, e.message,
           count(*) as hits,
           count(distinct e.user_id) as users,
           max(e.created_at) as last_at,
           min(e.created_at) as first_at,
           (array_agg(e.payload order by e.created_at desc))[1] as sample_payload
      from public.svc_errors e
     where e.created_at >= v_since
     group by e.rpc, e.code, e.message
     order by count(*) desc, max(e.created_at) desc
     limit greatest(coalesce(p_limit, 100), 1)) t), '[]'::jsonb);
end $function$;

-- ---------------------------------------------------------------------------
-- ملخّص للوحة: أخطاء آخر ساعة / 24 ساعة + اللي اتكرر
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_errors_summary()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  perform public.svc_require_permission('dashboard.read');
  return jsonb_build_object(
    'last_hour', (select count(*) from public.svc_errors e where e.created_at > now() - interval '1 hour'),
    'last_24h', (select count(*) from public.svc_errors e where e.created_at > now() - interval '24 hours'),
    'top_rpc_24h', coalesce((select jsonb_agg(t order by t.hits desc) from (
        select e.rpc, count(*) as hits
          from public.svc_errors e
         where e.created_at > now() - interval '24 hours'
         group by e.rpc order by count(*) desc limit 5) t), '[]'::jsonb),
    'repeated', coalesce((select jsonb_agg(t order by t.hits desc) from (
        select e.rpc, e.code, count(*) as hits
          from public.svc_errors e
         where e.created_at > now() - interval '1 hour'
         group by e.rpc, e.code having count(*) >= 5
         order by count(*) desc limit 10) t), '[]'::jsonb)
  );
end $function$;

grant execute on function public.svc_log_error(text, text, text, jsonb, text, text) to anon, authenticated;
grant execute on function public.svc_admin_errors(timestamp with time zone, integer) to authenticated;
grant execute on function public.svc_admin_errors_summary() to authenticated;

-- ---------------------------------------------------------------------------
-- تحقق: الجدول والدوال التلاتة موجودين، وعدد الصفوف بيتقرأ
-- ---------------------------------------------------------------------------
do $verify$
declare
  n bigint;
  missing text;
begin
  if to_regclass('public.svc_errors') is null then
    raise exception 'svc_errors لسه مش موجود — الملف فشل قبل ما يخلص';
  end if;

  execute 'select count(*) from public.svc_errors' into n;

  select string_agg(f, '، ') into missing
    from unnest(array['svc_log_error', 'svc_admin_errors', 'svc_admin_errors_summary']) f
   where to_regprocedure('public.' || f || (case when f = 'svc_log_error' then '(text,text,text,jsonb,text,text)'
                                                 when f = 'svc_admin_errors' then '(timestamptz,integer)'
                                                 else '()' end)) is null;
  if missing is not null then
    raise exception 'دوال ناقصة: %', missing;
  end if;

  raise notice 'OK: svc_errors موجود وفيه % صف، والدوال التلاتة اتعملوا', n;
end $verify$;

commit;

-- تقرير سريع للعين (بعد الـcommit)
select 'svc_errors rows' as what, count(*)::text as value from public.svc_errors
union all
select 'functions', count(*)::text from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
 where ns.nspname = 'public'
   and p.proname in ('svc_log_error', 'svc_admin_errors', 'svc_admin_errors_summary');
