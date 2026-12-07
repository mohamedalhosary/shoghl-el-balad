-- 212a_admins_created_by_readout.sql
-- قراءة فقط. مفيش أي تعديل على أي جدول أو دالة.
-- الغرض: الحصول على كل الحقائق اللازمة قبل set not null على svc_admins.created_by،
-- وتحديد هل svc_account_deletions_sync_ban بتخالف قاعدة «طلب الحذف العام ما ينتجش تنفيذ».
-- ملاحظة: كل قراءة الأعمدة هنا بـ to_jsonb عشان الملف مايفشلش لو عمود مش موجود (مفيش تخمين أسماء).

-- 1) شكل جدول svc_admins
select ordinal_position, column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema = 'public' and table_name = 'svc_admins'
order by ordinal_position;

-- 2) صفوف svc_admins: العدد، وحالة created_by، وهل created_by = user_id
select count(*)                                                          as rows_total,
       count(*) filter (where to_jsonb(a) ->> 'created_by' is null)      as created_by_null,
       count(*) filter (where to_jsonb(a) ->> 'created_by'
                              = to_jsonb(a) ->> 'user_id')               as created_by_eq_user_id,
       count(*) filter (where to_jsonb(a) ->> 'created_by' is not null
                              and to_jsonb(a) ->> 'created_by'
                                  <> to_jsonb(a) ->> 'user_id')          as created_by_other,
       string_agg(distinct (to_jsonb(a) ->> 'level'), ', ')              as levels_present
from public.svc_admins a;

-- 2b) الصف نفسه (بدون أي بيانات حساسة: معرّفات وأدوار فقط)
select to_jsonb(a) ->> 'user_id'    as user_id,
       to_jsonb(a) ->> 'level'      as level,
       to_jsonb(a) ->> 'created_by' as created_by,
       to_jsonb(a) ->> 'created_at' as created_at
from public.svc_admins a
order by to_jsonb(a) ->> 'created_at';

-- 3) كل دالة بتلمس svc_admins: هل بتحط created_by ولا لأ
select p.proname                                          as function_name,
       pg_get_function_identity_arguments(p.oid)          as args,
       p.prosecdef                                        as security_definer,
       (p.prosrc ilike '%created_by%')                     as mentions_created_by,
       pg_get_functiondef(p.oid)                          as full_definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.prosrc ilike '%svc_admins%'
order by p.proname;

-- 4) سياسات RLS على svc_admins
select polname,
       polcmd::text                                        as cmd,
       pg_get_expr(polqual, polrelid)                      as using_expr,
       pg_get_expr(polwithcheck, polrelid)                 as with_check_expr
from pg_policy
where polrelid = 'public.svc_admins'::regclass
order by polname;

-- 5) svc_account_deletions: الشكل + كل دالة بتلمسها (منها sync_ban)
select ordinal_position, column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema = 'public' and table_name = 'svc_account_deletions'
order by ordinal_position;

select p.proname                                          as function_name,
       pg_get_function_identity_arguments(p.oid)          as args,
       p.prosecdef                                        as security_definer,
       pg_get_functiondef(p.oid)                          as full_definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.prosrc ilike '%svc_account_deletions%'
order by p.proname;

-- 6) triggers على svc_account_deletions (أي مسار آلي بيحول الصف لحظر/حذف)
select t.tgname,
       pg_get_triggerdef(t.oid)                           as trigger_def
from pg_trigger t
where t.tgrelid = 'public.svc_account_deletions'::regclass
  and not t.tgisinternal
order by t.tgname;

-- 7) مهام pg_cron (لو الإضافة مش موجودة بيرجع نص بدل ما يرمي خطأ)
select case
         when to_regclass('cron.job') is null then 'pg_cron not installed'
         else coalesce((select string_agg(jobid::text || ' | ' || schedule || ' | ' || command,
                                          E'\n' order by jobid)
                        from cron.job), '(no pg_cron jobs)')
       end                                               as cron_jobs;

-- 8) هل فيه trigger أو دالة بتحوّل طلب حذف لحظر في أي جدول حظر
select p.proname                                          as function_name,
       pg_get_function_identity_arguments(p.oid)          as args,
       pg_get_functiondef(p.oid)                          as full_definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and (p.prosrc ilike '%banned%' or p.prosrc ilike '%is_banned%'
       or p.prosrc ilike '%blocked%' or p.prosrc ilike '%blacklist%')
order by p.proname;
