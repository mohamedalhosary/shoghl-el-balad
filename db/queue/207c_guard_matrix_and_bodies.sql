-- =====================================================================
-- 207c_guard_matrix_and_bodies.sql   (قراءة فقط)
--
--   (أ) تصحيح: svc_wallet_apply موجودة — هي واحدة من 17 دالة مش مكشوفة.
--   (ب) مصفوفة حكم لكل الـ81: حارس أدمن؟ فحص ملكية؟ شرط تسجيل دخول؟
--       مكشوفة لمين؟
--   (ج) الجسم الكامل للدوال اللي مفيش فيها لا حارس ولا فحص ملكية.
--   (د) تعريفات الدوال اللي هعدّلها أو أستخدمها.
--   (هـ) الدوال المستخدمة جوه سياسات RLS (ممنوع يتعملها revoke).
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

create or replace temp view _f as
select p.oid, p.proname,
       pg_get_function_identity_arguments(p.oid) as args,
       p.prosrc, p.prosecdef,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as ex_auth,
       has_function_privilege('anon', p.oid, 'EXECUTE') as ex_anon,
       coalesce(p.proacl::text, '(default: PUBLIC)') as acl,
       (p.prosrc ~* '(svc_require_admin|svc_require_permission|svc_is_admin)') as has_admin,
       (p.prosrc ~* '(resident_id|user_id|provider_id|p_user)\s*=\s*(uid|v_uid|auth\.uid\(\))') as has_owner,
       (p.prosrc ~* 'auth\.uid\(\)') as uses_uid,
       (p.prosrc ~* 'uid\s+is\s+null') as needs_login,
       length(p.prosrc) as blen
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prokind='f' and p.prorettype <> 'trigger'::regtype
   and p.prosrc ~* '(insert\s+into|update\s+public\.|update\s+svc_|delete\s+from)';

-- ---------------------------------------------------------------------
-- (أ) الـ17 المش مكشوفة
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 100, '(أ) غير مكشوفة', proname || '(' || args || ')',
       'auth=' || ex_auth::text || ' · anon=' || ex_anon::text || ' · acl=' || acl
  from _f where not ex_auth order by proname;

insert into _r (ord, sec, item, detail)
select 101, '(أ) غير مكشوفة', 'svc_wallet_apply موجودة؟',
       case when exists (select 1 from _f where proname='svc_wallet_apply')
            then 'PASS — موجودة · ' || (select 'auth=' || ex_auth::text || ' anon=' || ex_anon::text || ' acl=' || acl
                                          from _f where proname='svc_wallet_apply')
            else 'FAIL — مش موجودة' end;

-- ---------------------------------------------------------------------
-- (ب) مصفوفة الحكم
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 200, '(ب) مصفوفة', proname || '(' || args || ')',
       'admin=' || has_admin::text ||
       ' · ملكية=' || has_owner::text ||
       ' · uid=' || uses_uid::text ||
       ' · شرط دخول=' || needs_login::text ||
       ' · auth=' || ex_auth::text ||
       ' · anon=' || ex_anon::text ||
       ' · ' || acl ||
       ' · الحكم=' ||
       case when has_admin then 'فيه حارس'
            when has_owner and needs_login then 'ملكية + دخول (سليم ظاهريًا)'
            when needs_login then 'دخول بس — محتاج مراجعة'
            when not uses_uid then 'مفيش أي هوية — مرشّح قوي'
            else 'محتاج مراجعة' end
  from _f order by proname;

insert into _r (ord, sec, item, detail)
select 201, '(ب) ملخص', 'الأرقام',
       format('الكل=%s · مكشوفة=%s · anon=%s · بلا حارس=%s · بلا ملكية=%s · بلا أي هوية=%s',
              count(*), count(*) filter (where ex_auth), count(*) filter (where ex_anon),
              count(*) filter (where not has_admin),
              count(*) filter (where not has_admin and not has_owner),
              count(*) filter (where not uses_uid))
  from _f;

-- ---------------------------------------------------------------------
-- (ج) الجسم الكامل للمرشّحين
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 300, '(ج) جسم كامل', proname || '(' || args || ')', pg_get_functiondef(oid)
  from _f where not has_admin and not has_owner order by proname;

-- ---------------------------------------------------------------------
-- (د) تعريفات
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 400, '(د) تعريف', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public'
   and p.proname in ('svc_require_admin','svc_has_permission','svc_is_admin','svc_admin_level',
                     'svc_admin_category_stats','svc_admin_push_outbox','svc_ensure_profile',
                     'svc_setting','svc_order_visible','svc_scope_area','svc_provider_in_area',
                     'svc_profile_place','svc_my_provider_id')
 order by p.proname;

-- ---------------------------------------------------------------------
-- (هـ) دوال مستخدمة في سياسات RLS
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 500, '(هـ) RLS', 'دوال مذكورة في سياسة',
       coalesce((select string_agg(distinct f.proname, ' · ' order by f.proname)
                   from pg_policy p
                   join pg_proc f on (coalesce(pg_get_expr(p.polqual, p.polrelid),'') || ' ' ||
                                      coalesce(pg_get_expr(p.polwithcheck, p.polrelid),'')) ~* ('\m' || f.proname || '\M')
                   join pg_namespace n on n.oid = f.pronamespace
                  where n.nspname = 'public'), 'مفيش');

select sec, item, detail from _r order by ord, item;
