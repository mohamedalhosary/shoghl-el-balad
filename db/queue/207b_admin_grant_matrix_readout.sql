-- =====================================================================
-- 207b_admin_grant_matrix_readout.sql   (قراءة فقط)
--
--   تكميل 207. اللي ناقص عشان 208 يبقى صح:
--   (أ) أسماء وتعريفات دوال svc_admin_* اللي بلا حارس (التقرير قال 3).
--   (ب) تعريف svc_require_admin و svc_has_permission (svc_require_admin
--       موجودة فعلًا — 207 ماطلبهاش).
--   (ج) مصفوفة صلاحية EXECUTE: أنهي دوال بيتنادى عليها authenticated
--       فعلًا — ده اللي بيفرّق بين «دالة داخلية» و«باب مفتوح».
--   (د) البحث عن auto_approve_signups في كل مكان (العمود مش موجود في
--       svc_settings حسب 207).
--   (هـ) تعريف svc_ensure_profile (مكان إنشاء الملف) و svc_account_*.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (أ) دوال svc_admin_* اللي بلا أي حارس
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 100, '(أ) admin بلا حارس', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       'authenticated=' || has_function_privilege('authenticated', p.oid, 'EXECUTE')::text ||
       ' · anon=' || has_function_privilege('anon', p.oid, 'EXECUTE')::text ||
       ' · acl=' || coalesce(p.proacl::text,'(default: PUBLIC)')
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname like 'svc_admin_%'
   and p.prosrc !~* '(svc_require_admin|svc_require_permission|svc_is_admin)'
 order by p.proname;

insert into _r (ord, sec, item, detail)
select 101, '(أ) admin بلا حارس', 'التعريف الكامل · ' || p.proname,
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname like 'svc_admin_%'
   and p.prosrc !~* '(svc_require_admin|svc_require_permission|svc_is_admin)'
 order by p.proname;

-- ---------------------------------------------------------------------
-- (ب) تعريفات الحراس
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 110, '(ب) تعريفات', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname in ('svc_require_admin','svc_has_permission')
 order by p.proname;

insert into _r (ord, sec, item, detail)
select 111, '(ب) تعريفات', 'قيم level الموجودة فعليًا',
       coalesce((select string_agg(distinct level, ', ') from public.svc_admins), 'مفيش');

-- ---------------------------------------------------------------------
-- (ج) مصفوفة EXECUTE
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 200, '(ج) مكشوف لـauthenticated', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       'anon=' || has_function_privilege('anon', p.oid, 'EXECUTE')::text ||
       ' · acl=' || coalesce(p.proacl::text,'(default: PUBLIC)') ||
       ' · definer=' || p.prosecdef::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prokind='f' and p.prorettype <> 'trigger'::regtype
   and p.prosrc ~* '(insert\s+into|update\s+public\.|update\s+svc_|delete\s+from)'
   and p.prosrc !~* '(svc_require_admin|svc_require_permission|svc_is_admin)'
   and has_function_privilege('authenticated', p.oid, 'EXECUTE')
 order by p.proname;

insert into _r (ord, sec, item, detail)
select 201, '(ج) ملخص', 'بلا حارس ومكشوف لـauthenticated', count(*)::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prokind='f' and p.prorettype <> 'trigger'::regtype
   and p.prosrc ~* '(insert\s+into|update\s+public\.|update\s+svc_|delete\s+from)'
   and p.prosrc !~* '(svc_require_admin|svc_require_permission|svc_is_admin)'
   and has_function_privilege('authenticated', p.oid, 'EXECUTE');

insert into _r (ord, sec, item, detail)
select 202, '(ج) ملخص', 'بلا حارس ومش مكشوف لـauthenticated', count(*)::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prokind='f' and p.prorettype <> 'trigger'::regtype
   and p.prosrc ~* '(insert\s+into|update\s+public\.|update\s+svc_|delete\s+from)'
   and p.prosrc !~* '(svc_require_admin|svc_require_permission|svc_is_admin)'
   and not has_function_privilege('authenticated', p.oid, 'EXECUTE');

insert into _r (ord, sec, item, detail)
select 203, '(ج) ملخص', 'دوال عليها acl مخصّص (مش default)', count(*)::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proacl is not null;

insert into _r (ord, sec, item, detail)
select 204, '(ج) ملخص', 'إجمالي دوال public', count(*)::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prokind='f';

insert into _r (ord, sec, item, detail)
select 205, '(ج) ملخص', 'دوال مكشوفة لـanon', count(*)::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prokind='f' and p.prorettype <> 'trigger'::regtype
   and has_function_privilege('anon', p.oid, 'EXECUTE');

-- ---------------------------------------------------------------------
-- (د) auto_approve_signups
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 300, '(د) الإعداد', 'أعمدة اسمها فيه approve/signup/verif/status',
       coalesce((select string_agg(table_name || '.' || column_name, ' · ' order by table_name, column_name)
                   from information_schema.columns
                  where table_schema='public'
                    and ( column_name ilike '%approve%'
                       or column_name ilike '%signup%'
                       or column_name ilike '%verif%'
                       or (table_name = 'svc_profiles' and column_name ilike '%status%') )), 'مفيش');

insert into _r (ord, sec, item, detail)
select 301, '(د) الإعداد', 'دوال بتذكر auto_approve',
       coalesce((select string_agg(p.proname, ' · ' order by p.proname)
                   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                  where n.nspname='public' and p.prosrc ilike '%auto_approve%'), 'مفيش');

-- ---------------------------------------------------------------------
-- (هـ) إنشاء الملف والحساب
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 400, '(هـ) دوال', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname = 'svc_ensure_profile';

insert into _r (ord, sec, item, detail)
select 401, '(هـ) دوال', 'كل دوال svc_account*',
       coalesce((select string_agg(p.proname, ' · ' order by p.proname)
                   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                  where n.nspname='public' and p.proname like 'svc_account%'), 'مفيش');

insert into _r (ord, sec, item, detail)
select 402, '(هـ) دوال', 'فهارس svc_profiles',
       coalesce((select string_agg(indexdef, ' · ') from pg_indexes
                  where schemaname='public' and tablename='svc_profiles'), 'مفيش');

insert into _r (ord, sec, item, detail)
select 403, '(هـ) دوال', 'svc_order_visible',
       coalesce((select pg_get_functiondef(p.oid) from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                  where n.nspname='public' and p.proname='svc_order_visible'), 'مفيش');

select sec, item, detail from _r order by ord, item;
