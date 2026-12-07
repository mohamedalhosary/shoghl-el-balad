-- =====================================================================
-- 193_catalog_answers.sql   —  قراءة فقط. صفر كتابة. صفر DDL.
--
-- بيجاوب التلات أسئلة من الكتالوج:
--   (١) مسار حذف الحساب: الدوال الموجودة · توقيعها · صلاحياتها · نصها
--   (٢) svc_register_provider: هل بتحط svc_profiles.role = 'provider'؟
--   (٣) العمولة على الشغلانات الملغية: مين بيحسب العمولة وإزاي cancelled
--       بتتعامل معاه + داتا فعلية للشغلانات الملغية وعمولاتها
--
-- التقرير آخر جملة.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- =====================================================================
-- (١) حذف الحساب
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 10, '(١) حذف الحساب', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       format('→ %s · security definer=%s · execute لـ: %s',
              pg_get_function_result(p.oid),
              p.prosecdef,
              coalesce((select string_agg(coalesce(r.rolname,'PUBLIC'), ',' order by coalesce(r.rolname,'PUBLIC'))
                          from aclexplode(p.proacl) a left join pg_roles r on r.oid = a.grantee
                         where a.privilege_type = 'EXECUTE'), 'default'))
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public'
   and (p.proname ilike '%delete%' or p.proname ilike '%deletion%' or p.proname ilike '%account%')
 order by p.proname;

insert into _r (ord, sec, item, detail)
select 11, '(١) حذف الحساب', 'عمود ' || column_name,
       format('%s · %s%s', data_type,
              case when is_nullable='NO' then 'NOT NULL' else 'nullable' end,
              coalesce(' · default ' || left(column_default,30), ''))
  from information_schema.columns
 where table_schema='public' and table_name='svc_account_deletions'
 order by ordinal_position;

insert into _r (ord, sec, item, detail)
select 12, '(١) حذف الحساب', 'صفوف svc_account_deletions',
       format('عدد=%s', count(*)) from public.svc_account_deletions;

-- نص الدوال اللي اسمها بيوحي إنها طلب/تنفيذ الحذف
insert into _r (ord, sec, item, detail)
select 13, '(١) حذف الحساب', 'نص ' || p.proname,
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public'
   and (p.proname ilike '%request%' or p.proname ilike '%delete%' or p.proname ilike '%deletion%')
   and p.proname ilike '%account%'
 order by p.proname;

-- =====================================================================
-- (٢) svc_register_provider
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 20, '(٢) تسجيل المزوّد', 'role',
       format('%s · %s · default=%s', data_type, is_nullable,
              coalesce(column_default,'—'))
  from information_schema.columns
 where table_schema='public' and table_name='svc_profiles' and column_name='role';

insert into _r (ord, sec, item, detail)
select 21, '(٢) تسجيل المزوّد', 'قيم role المستخدمة',
       coalesce((select string_agg(coalesce(role::text,'(null)') || '=' || cnt, ' · ' order by cnt desc)
                   from (select role, count(*) cnt from public.svc_profiles group by role) x), '—');

insert into _r (ord, sec, item, detail)
select 22, '(٢) تسجيل المزوّد', 'هل بتحط provider؟',
       case when p.prosrc ~* 'svc_profiles' and p.prosrc ~* '''provider'''
            then 'PASS — الجسم فيه svc_profiles و ''provider'''
            else 'FAIL — مش بيحط role = provider' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_register_provider';

insert into _r (ord, sec, item, detail)
select 23, '(٢) تسجيل المزوّد', 'نص svc_register_provider',
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_register_provider';

-- =====================================================================
-- (٣) العمولة على الشغلانات الملغية
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 30, '(٣) العمولة', 'دوال بتكتب في svc_commissions',
       p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ') · ' ||
       case when p.prosrc ~* 'cancel' then 'بتذكر cancel' else 'مش بتذكر cancel' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public'
   and p.prosrc ~* 'svc_commissions'
   and p.prosrc ~* '(insert\s+into|update)\s+(public\.)?svc_commissions'
 order by p.proname;

insert into _r (ord, sec, item, detail)
select 31, '(٣) العمولة', 'الشغلانات الملغية وعمولاتها',
       format('شغلانة %s · حالة=%s · عمولة=%s · حالة العمولة=%s · مبلغ=%s · مسوّى=%s',
              j.id, j.status, coalesce(c.id::text,'(مفيش)'), coalesce(c.status,'—'),
              coalesce(c.amount::text,'—'), coalesce(c.settled_amount::text,'—'))
  from public.svc_jobs j
  left join public.svc_commissions c on c.job_id = j.id
 where j.status ilike '%cancel%'
 order by j.id;

insert into _r (ord, sec, item, detail)
select 32, '(٣) العمولة', 'توزيع حالات الشغلانات',
       coalesce((select string_agg(status || '=' || cnt, ' · ' order by cnt desc)
                   from (select status, count(*) cnt from public.svc_jobs group by status) x), '—');

-- نص الدالة اللي بتعمل العمولة (أول واحدة بتكتب في svc_commissions)
insert into _r (ord, sec, item, detail)
select 33, '(٣) العمولة', 'نص ' || p.proname,
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public'
   and p.prosrc ~* '(insert\s+into|update)\s+(public\.)?svc_commissions'
 order by p.proname
 limit 2;

-- أي trigger على svc_jobs بيلمس العمولة
insert into _r (ord, sec, item, detail)
select 34, '(٣) العمولة', 'triggers على svc_jobs',
       t.tgname || ' · ' || pg_get_triggerdef(t.oid)
  from pg_trigger t
 where not t.tgisinternal and t.tgrelid = 'public.svc_jobs'::regclass;

select sec, item, detail from _r order by ord, item;
