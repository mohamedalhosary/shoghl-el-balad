-- =====================================================================
-- 150_error_monitoring_and_alerts.sql
-- مراقبة الأخطاء والتنبيهات — فوق اللي موجود خلاص.
--
-- الموجود قبل الملف ده (084_error_log.sql) وبنيت عليه من غير ما ألمسه:
--   • جدول `svc_errors` (rpc · code · message · payload منقّى · app_version · platform · is_test · created_at)
--   • `svc_log_error(...)` — التسجيل + حد 20/ساعة للمستخدم و60 للزائر + تنقية الـpayload
--   • `svc_admin_errors(since, limit)` و`svc_admin_errors_summary()` — عدّادت بس
-- الناقص: **مفيش تجميع، ومفيش تصنيف، ومفيش تنبيه**. وده اللي الملف ده بيعمله.
--
-- مفيش دالة موجودة اتغير توقيعها. آمن للتشغيل أكثر من مرة.
-- =====================================================================

begin;

-- ---------------------------------------------------------------- ١) تجميع الأخطاء
create table if not exists public.svc_error_groups (
  fingerprint   text primary key,
  rpc           text not null,
  code          text,
  message_sample text,
  severity      text not null default 'normal' check (severity in ('low','normal','high','critical')),
  occurrences   bigint not null default 0,
  first_seen    timestamptz not null default now(),
  last_seen     timestamptz not null default now(),
  status        text not null default 'new' check (status in ('new','ack','ignored','resolved')),
  alert_count   integer not null default 0,
  last_alert_at timestamptz,
  last_version  text,
  last_platform text,
  note          text
);

create index if not exists svc_error_groups_seen_idx on public.svc_error_groups (last_seen desc);
create index if not exists svc_error_groups_status_idx on public.svc_error_groups (status, severity);

-- عدد المستخدمين المتأثرين بدقة (مش تقدير)
create table if not exists public.svc_error_group_users (
  fingerprint text not null,
  user_id     uuid not null,
  first_seen  timestamptz not null default now(),
  primary key (fingerprint, user_id)
);

-- ---------------------------------------------------------------- ٢) التنبيهات
create table if not exists public.svc_admin_alerts (
  id            uuid primary key default gen_random_uuid(),
  kind          text not null default 'error' check (kind in ('error','infra','security')),
  severity      text not null check (severity in ('high','critical')),
  fingerprint   text,
  title         text not null,
  body          text,
  occurrences   integer,
  users_affected integer,
  status        text not null default 'open' check (status in ('open','ack','closed')),
  created_at    timestamptz not null default now(),
  acked_at      timestamptz,
  acked_by      uuid,
  note          text
);

create index if not exists svc_admin_alerts_open_idx
  on public.svc_admin_alerts (status, created_at desc);

alter table public.svc_error_groups     enable row level security;
alter table public.svc_error_group_users enable row level security;
alter table public.svc_admin_alerts     enable row level security;
revoke all on public.svc_error_groups      from anon, authenticated;
revoke all on public.svc_error_group_users from anon, authenticated;
revoke all on public.svc_admin_alerts      from anon, authenticated;

-- ---------------------------------------------------------------- ٣) تنقية النص من البيانات الشخصية
create or replace function public.svc_error_scrub(p_text text)
returns text
language sql
immutable
as $$
  select left(
    regexp_replace(
      regexp_replace(
        regexp_replace(
          regexp_replace(coalesce(p_text,''),
            '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}', '<uuid>', 'g'),
          '\+?[0-9][0-9 \-]{7,}[0-9]', '<رقم>', 'g'),
        '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}', '<إيميل>', 'g'),
      '''[^'']{3,80}''', '''…''', 'g'),
    300);
$$;

-- بصمة التجميع: نفس الخطأ برسائل مختلفة الأرقام يقع في مجموعة واحدة
create or replace function public.svc_error_fingerprint(p_rpc text, p_code text, p_message text)
returns text
language sql
immutable
as $$
  select md5(
    coalesce(p_rpc,'') || '|' ||
    coalesce(p_code,'') || '|' ||
    regexp_replace(coalesce(public.svc_error_scrub(p_message),''), '[0-9]+', '#', 'g')
  );
$$;

-- ---------------------------------------------------------------- ٤) التصنيف
-- متوقع = قواعد عمل مرفوضة عن قصد، مش عطل.
create or replace function public.svc_error_severity(p_code text)
returns text
language sql
immutable
as $$
  select case
    when p_code = 'P0001' then 'low'                    -- raise_exception: قاعدة عمل
    when p_code in ('42P01','42703','42883','3F000') then 'critical'  -- schema منحرف / نشر ناقص
    when p_code in ('57014','53300','08000','08003','08006') then 'critical'  -- بنية تحتية
    when p_code = 'XX000' then 'critical'
    when p_code in ('42501','23505','23503','23514','22P02','40001','40P01') then 'high'
    when p_code is null then 'normal'
    else 'normal'
  end;
$$;

-- ---------------------------------------------------------------- ٥) التجميع والتنبيه عند كل خطأ
create or replace function public.svc_errors_ingest()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_fp       text;
  v_sev      text;
  v_group    public.svc_error_groups;
  v_recent   int;
  v_users    int;
  v_should   boolean := false;
  v_cooldown interval;
  v_title    text;
begin
  -- بيانات الاختبار مش بتولّد تنبيهات
  if coalesce(new.is_test, false) then
    return new;
  end if;

  v_fp  := public.svc_error_fingerprint(new.rpc, new.code, new.message);
  v_sev := public.svc_error_severity(new.code);

  insert into public.svc_error_groups as g
    (fingerprint, rpc, code, message_sample, severity, occurrences, first_seen, last_seen, last_version, last_platform)
  values
    (v_fp, coalesce(new.rpc,'?'), new.code, public.svc_error_scrub(new.message), v_sev, 1, new.created_at, new.created_at,
     new.app_version, new.platform)
  on conflict (fingerprint) do update
    set occurrences   = g.occurrences + 1,
        last_seen     = greatest(g.last_seen, new.created_at),
        last_version  = coalesce(new.app_version, g.last_version),
        last_platform = coalesce(new.platform, g.last_platform),
        -- خطورة أعلى بتغلب
        severity = case when public.svc_error_severity(new.code) = 'critical' then 'critical'
                        when public.svc_error_severity(new.code) = 'high' and g.severity in ('low','normal') then 'high'
                        else g.severity end,
        -- خطأ قديم اتأكّد ورجع تاني يفتح من جديد
        status = case when g.status = 'resolved' then 'new' else g.status end
  returning * into v_group;

  if new.user_id is not null then
    insert into public.svc_error_group_users (fingerprint, user_id)
    values (v_fp, new.user_id)
    on conflict do nothing;
  end if;

  select count(*) into v_users from public.svc_error_group_users u where u.fingerprint = v_fp;

  select count(*) into v_recent
    from public.svc_errors e
   where e.created_at > now() - interval '15 minutes'
     and public.svc_error_fingerprint(e.rpc, e.code, e.message) = v_fp;

  -- قواعد التنبيه
  if v_group.status in ('ack','ignored') then
    v_should := false;                       -- متجاهَل بقرار بشري
  elsif v_group.severity = 'critical' then
    v_cooldown := interval '10 minutes';
    v_should := v_group.last_alert_at is null or v_group.last_alert_at < now() - v_cooldown;
  elsif v_group.severity = 'high' then
    v_cooldown := interval '30 minutes';
    v_should := v_group.last_alert_at is null
                or (v_group.last_alert_at < now() - v_cooldown and v_recent >= 5);
  elsif v_group.severity = 'normal' then
    v_cooldown := interval '60 minutes';
    v_should := v_group.last_alert_at is null
                or (v_group.last_alert_at < now() - v_cooldown and v_recent >= 20);
  else
    v_should := false;                       -- low: تسجيل بس
  end if;

  if v_should then
    v_title := case v_group.severity
                 when 'critical' then 'عطل حرج: '
                 when 'high' then 'خطأ متكرر: '
                 else 'أخطاء متكررة: ' end
               || v_group.rpc || coalesce(' [' || v_group.code || ']', '');

    insert into public.svc_admin_alerts
      (kind, severity, fingerprint, title, body, occurrences, users_affected)
    values
      (case when v_group.severity = 'critical' and v_group.code in
                 ('57014','53300','08000','08003','08006') then 'infra' else 'error' end,
       case when v_group.severity = 'critical' then 'critical' else 'high' end,
       v_fp, left(v_title, 200),
       jsonb_build_object(
         'message',    v_group.message_sample,
         'code',       v_group.code,
         'rpc',        v_group.rpc,
         'آخر 15 دقيقة', v_recent,
         'إجمالي',     v_group.occurrences,
         'مستخدمين',   v_users,
         'أول ظهور',   v_group.first_seen,
         'آخر ظهور',   v_group.last_seen,
         'إصدار',      v_group.last_version,
         'منصة',       v_group.last_platform
       )::text,
       v_recent, v_users);

    update public.svc_error_groups
       set alert_count = alert_count + 1, last_alert_at = now()
     where fingerprint = v_fp;
  end if;

  return new;
exception when others then
  -- تسجيل الأخطاء نفسه مايتعطّلش أبدًا
  return new;
end $$;

drop trigger if exists svc_errors_ingest_trg on public.svc_errors;
create trigger svc_errors_ingest_trg
  after insert on public.svc_errors
  for each row execute function public.svc_errors_ingest();

-- ---------------------------------------------------------------- ٦) قراءة اللوحة
create or replace function public.svc_admin_alerts_list(
  p_status text default 'open',
  p_limit  integer default 100
) returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_rows jsonb;
begin
  perform public.svc_require_permission('dashboard.read');

  select coalesce(jsonb_agg(t order by t.created_at desc), '[]'::jsonb) into v_rows
    from (
      select a.id, a.kind, a.severity, a.title, a.body, a.occurrences,
             a.users_affected, a.status, a.created_at, a.acked_at, a.fingerprint
        from public.svc_admin_alerts a
       where (p_status is null or a.status = p_status)
       order by a.created_at desc
       limit greatest(least(coalesce(p_limit,100),500),1)
    ) t;

  return jsonb_build_object('ok', true, 'count', jsonb_array_length(v_rows), 'alerts', v_rows);
end $$;

create or replace function public.svc_admin_alert_ack(
  p_id   uuid,
  p_note text default null
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.svc_require_permission('settings.write');

  update public.svc_admin_alerts
     set status = 'ack', acked_at = now(), acked_by = auth.uid(), note = p_note
   where id = p_id and status = 'open';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_open');
  end if;

  return jsonb_build_object('ok', true, 'id', p_id);
end $$;

create or replace function public.svc_admin_error_groups(
  p_status text default null,
  p_limit  integer default 100
) returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_rows jsonb;
begin
  perform public.svc_require_permission('dashboard.read');

  select coalesce(jsonb_agg(t order by t.last_seen desc), '[]'::jsonb) into v_rows
    from (
      select g.fingerprint, g.rpc, g.code, g.severity, g.occurrences, g.status,
             g.first_seen, g.last_seen, g.alert_count, g.last_alert_at,
             g.message_sample, g.last_version, g.last_platform,
             (select count(*) from public.svc_error_group_users u where u.fingerprint = g.fingerprint) as users_affected
        from public.svc_error_groups g
       where (p_status is null or g.status = p_status)
       order by g.last_seen desc
       limit greatest(least(coalesce(p_limit,100),500),1)
    ) t;

  return jsonb_build_object('ok', true, 'count', jsonb_array_length(v_rows), 'groups', v_rows);
end $$;

create or replace function public.svc_admin_error_group_set(
  p_fingerprint text,
  p_status      text,
  p_note        text default null
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.svc_require_permission('settings.write');

  if p_status is null or p_status not in ('new','ack','ignored','resolved') then
    return jsonb_build_object('ok', false, 'error', 'bad_status');
  end if;

  update public.svc_error_groups
     set status = p_status, note = coalesce(p_note, note)
   where fingerprint = p_fingerprint;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;

  -- إغلاق التنبيهات المفتوحة المرتبطة
  if p_status in ('ack','ignored','resolved') then
    update public.svc_admin_alerts
       set status = 'closed', acked_at = coalesce(acked_at, now()), acked_by = coalesce(acked_by, auth.uid())
     where fingerprint = p_fingerprint and status = 'open';
  end if;

  return jsonb_build_object('ok', true, 'fingerprint', p_fingerprint, 'status', p_status);
end $$;

revoke all on function public.svc_admin_alerts_list(text, integer)      from public;
revoke all on function public.svc_admin_alert_ack(uuid, text)           from public;
revoke all on function public.svc_admin_error_groups(text, integer)     from public;
revoke all on function public.svc_admin_error_group_set(text, text, text) from public;

grant execute on function public.svc_admin_alerts_list(text, integer)  to authenticated;
grant execute on function public.svc_admin_alert_ack(uuid, text)       to authenticated;
grant execute on function public.svc_admin_error_groups(text, integer) to authenticated;
grant execute on function public.svc_admin_error_group_set(text, text, text) to authenticated;

-- ---------------------------------------------------------------- ٧) مدد الاحتفاظ (مسجّلة، والتنفيذ لسه مش مغطى)
insert into public.svc_retention_policy (code, data_class, target, action, months, enabled, notes)
values
 ('error_log','سجلات أخطاء','svc_errors','delete_rows',3,false,
  '90 يوم — القاعدة موجودة في 050 وشغالة.'),
 ('error_groups','تجميع الأخطاء','svc_error_groups','delete_rows',12,false,
  'سنة بعد آخر ظهور. محتاج توسيع whitelist التنفيذ في 050.'),
 ('admin_alerts','تنبيهات الإدارة','svc_admin_alerts','delete_rows',6,false,
  '6 شهور. محتاج توسيع whitelist التنفيذ في 050.')
on conflict (code) do nothing;

commit;

-- =====================================================================
-- تقرير — آخر جملة في الملف
-- =====================================================================
select 'item' as item, k, v from (
  select 'table' as k, 'svc_error_groups' as kk,
         case when to_regclass('public.svc_error_groups') is null then 'مفقود' else 'موجود' end as v
  union all select 'table', 'svc_admin_alerts',
         case when to_regclass('public.svc_admin_alerts') is null then 'مفقود' else 'موجود' end
  union all select 'table', 'svc_error_group_users',
         case when to_regclass('public.svc_error_group_users') is null then 'مفقود' else 'موجود' end
  union all select 'trigger', 'svc_errors_ingest_trg',
         case when exists (select 1 from pg_trigger t join pg_class c on c.oid=t.tgrelid
                            where c.relname='svc_errors' and t.tgname='svc_errors_ingest_trg')
              then 'موجود' else 'مفقود' end
  union all select 'function', 'svc_admin_alerts_list',
         case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                            where n.nspname='public' and p.proname='svc_admin_alerts_list')
              then 'موجودة' else 'مفقودة' end
  union all select 'function', 'svc_admin_error_groups',
         case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                            where n.nspname='public' and p.proname='svc_admin_error_groups')
              then 'موجودة' else 'مفقودة' end
  union all select 'severity', 'P0001 (قاعدة عمل)', public.svc_error_severity('P0001')
  union all select 'severity', '42703 (عمود مش موجود)', public.svc_error_severity('42703')
  union all select 'severity', '57014 (timeout)', public.svc_error_severity('57014')
  union all select 'severity', '42501 (صلاحية)', public.svc_error_severity('42501')
  union all select 'scrub', 'نموذج تنقية',
         public.svc_error_scrub('فشل الطلب 8c973160 لـ 01066655544 على user 615f2b7e-1111-2222-3333-444455556666')
  union all select 'fingerprint', 'نفس الخطأ برقمين مختلفين',
         case when public.svc_error_fingerprint('svc_x','P0001','الطلب 123 مقفول')
                 = public.svc_error_fingerprint('svc_x','P0001','الطلب 987654 مقفول')
              then 'نفس البصمة' else 'بصمتين — التجميع محتاج مراجعة' end
) x
order by 1, 2;
