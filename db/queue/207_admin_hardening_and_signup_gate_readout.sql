-- =====================================================================
-- 207_admin_hardening_and_signup_gate_readout.sql   (قراءة فقط)
--
--   الخطوة الأولى من الاتنين اللي طلبتهم. الملف ده مش بيعمل أي تعديل،
--   بيطلّع بالظبط الحاجات اللي محتاجها عشان أكتب التعديل صح:
--
--   (أ) نموذج صلاحيات الأدمن الحقيقي: svc_admins · svc_role_permissions ·
--       تعريف svc_is_admin و svc_require_permission.
--   (ب) قايمة الدوال اللي بتعدّل بيانات ومش بتنادي أي حارس صلاحية.
--   (ج) أعمدة svc_profiles و svc_settings (عشان account_status
--       و auto_approve_signups) — من غير تخمين.
--   (د) سياسات RLS على الجداول اللي البوابة هتحتاجها.
--
--   سبب إن الملف قراءة بس: آخر مرة كتبت DDL على أعمدة مفترضة طلع
--   42725 واترجعت الملفات كلها. مش هكررها.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (أ) نموذج الأدمن
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 100, '(أ) svc_admins', column_name || ' · ' || data_type ||
       case when is_nullable='NO' then ' · NOT NULL' else '' end ||
       coalesce(' · default ' || column_default, ''),
       ''
  from information_schema.columns
 where table_schema='public' and table_name='svc_admins'
 order by ordinal_position;

insert into _r (ord, sec, item, detail)
select 101, '(أ) svc_admins', 'عدد الصفوف', count(*)::text from public.svc_admins;

insert into _r (ord, sec, item, detail)
select 110, '(أ) svc_role_permissions', column_name || ' · ' || data_type,
       coalesce('default ' || column_default,'')
  from information_schema.columns
 where table_schema='public' and table_name='svc_role_permissions'
 order by ordinal_position;

insert into _r (ord, sec, item, detail)
select 111, '(أ) svc_role_permissions', 'صفوف', count(*)::text from public.svc_role_permissions;

insert into _r (ord, sec, item, detail)
select 112, '(أ) svc_role_permissions', 'عيّنة', left(to_jsonb(t)::text, 400)
  from (select * from public.svc_role_permissions limit 15) t;

insert into _r (ord, sec, item, detail)
select 120, '(أ) تعريفات', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname in ('svc_is_admin','svc_require_permission')
 order by p.proname;

insert into _r (ord, sec, item, detail)
select 121, '(أ) تعريفات', 'كل دوال svc_require_*', coalesce(string_agg(p.proname, ' · ' order by p.proname), 'مفيش')
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname like 'svc_require%';

-- ---------------------------------------------------------------------
-- (ب) الدوال اللي بتعدّل بيانات ومفيش فيها أي حارس صلاحية
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 200, '(ب) قايمة', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       case when p.prosecdef then 'SECURITY DEFINER' else 'invoker' end ||
       ' · returns ' || pg_get_function_result(p.oid) ||
       ' · نوع الحارس: ' ||
       case when p.prosrc ~* 'svc_require_admin' then 'require_admin'
            when p.prosrc ~* 'svc_require_permission' then 'require_permission'
            when p.prosrc ~* 'svc_is_admin' then 'is_admin'
            else 'مفيش' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public'
   and p.prorettype <> 'trigger'::regtype
   and p.prokind = 'f'
   and p.prosrc ~* '(insert\s+into|update\s+public\.|update\s+svc_|delete\s+from)'
   and p.prosrc !~* '(svc_require_admin|svc_require_permission|svc_is_admin)'
 order by p.proname;

insert into _r (ord, sec, item, detail)
select 201, '(ب) ملخص', 'عدد الدوال اللي بتكتب ومفيش فيها حارس',
       count(*)::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prorettype <> 'trigger'::regtype and p.prokind='f'
   and p.prosrc ~* '(insert\s+into|update\s+public\.|update\s+svc_|delete\s+from)'
   and p.prosrc !~* '(svc_require_admin|svc_require_permission|svc_is_admin)';

insert into _r (ord, sec, item, detail)
select 202, '(ب) ملخص', 'منها svc_admin_*',
       count(*)::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname like 'svc_admin_%'
   and p.prosrc !~* '(svc_require_admin|svc_require_permission|svc_is_admin)';

insert into _r (ord, sec, item, detail)
select 203, '(ب) ملخص', 'إجمالي دوال svc_admin_*',
       count(*)::text
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname like 'svc_admin_%';

-- ---------------------------------------------------------------------
-- (ج) أعمدة الملفات والإعدادات
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 300, '(ج) svc_profiles', column_name || ' · ' || data_type || ' · ' || is_nullable,
       coalesce('default ' || column_default,'')
  from information_schema.columns
 where table_schema='public' and table_name='svc_profiles'
 order by ordinal_position;

insert into _r (ord, sec, item, detail)
select 310, '(ج) svc_settings', column_name || ' · ' || data_type,
       coalesce('default ' || column_default,'')
  from information_schema.columns
 where table_schema='public' and table_name='svc_settings'
 order by ordinal_position;

insert into _r (ord, sec, item, detail)
select 311, '(ج) svc_settings', 'الصف الحالي', left(to_jsonb(s)::text, 3000)
  from public.svc_settings s limit 1;

insert into _r (ord, sec, item, detail)
select 320, '(ج) المشغّلات', 'مشغّلات على svc_profiles',
       coalesce(string_agg(tgname || ' → ' || pg_get_triggerdef(t.oid), ' · '), 'مفيش')
  from pg_trigger t where t.tgrelid = 'public.svc_profiles'::regclass and not t.tgisinternal;

insert into _r (ord, sec, item, detail)
select 321, '(ج) المشغّلات', 'دوال إنشاء الملف',
       coalesce(string_agg(p.proname, ' · ' order by p.proname), 'مفيش')
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prorettype = 'trigger'::regtype
   and (p.proname ilike '%profile%' or p.proname ilike '%signup%' or p.proname ilike '%new_user%');

-- ---------------------------------------------------------------------
-- (د) RLS على الجداول اللي البوابة هتحتاجها
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 400, '(د) RLS', c.relname || ' · rls=' || c.relrowsecurity::text,
       coalesce((select string_agg(p.polname || ' [' || p.polcmd::text || '] roles=' ||
                    coalesce((select string_agg(r.rolname, ',' order by r.rolname)
                                from pg_roles r where r.oid = any(p.polroles)), 'public') ||
                    ' using=' || coalesce(pg_get_expr(p.polqual, p.polrelid),'—') ||
                    ' check=' || coalesce(pg_get_expr(p.polwithcheck, p.polrelid),'—'), ' · ')
                 from pg_policy p where p.polrelid = c.oid), 'مفيش سياسات')
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname='public'
   and c.relname in ('svc_profiles','svc_providers','svc_orders','svc_order_targets',
                     'svc_quotes','svc_offers','svc_messages','svc_services','svc_payments')
 order by c.relname;

insert into _r (ord, sec, item, detail)
select 410, '(د) الجداول', c.relname || ' · rls=' || c.relrowsecurity::text,
       'authenticated: ' || coalesce((select string_agg(g.privilege_type, ',' order by g.privilege_type)
             from information_schema.role_table_grants g
            where g.table_schema='public' and g.table_name=c.relname and g.grantee='authenticated'), 'مفيش')
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname='public' and c.relkind='r' and c.relname like 'svc_%'
 order by c.relname;

select sec, item, detail from _r order by ord, item;
