-- =====================================================================
-- 206b_grant_svc_payments_select.sql
--
--   grant select on public.svc_payments to authenticated;
--
--   204 عملت RLS والسياسة svc_payments_select بس مفيش GRANT، فالجداول
--   اللي عليها RLS بترفض قبل ما RLS يفلتر أصلًا («مش مسموح لك بالإجراء ده»).
--   RLS بيفلتر بعد الـgrant — الـgrant مش بيكسر الفلترة.
--
--   بوابة أمان: لو RLS مقفول على الجدول، أو مفيش سياسة SELECT بتغطي
--   authenticated → الملف بيرفض وبيعمل raise قبل أي grant.
--
--   206b: تصحيح 42725 — pg_policy.polcmd نوعه "char" فلازم ::text قبل أي ||.
--   206 الأصلية فشلت قبل الـgrant فمافيش أي حاجة اتنفّذت.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (٠) الحالة قبل + بوابة الأمان
-- ---------------------------------------------------------------------
do $$
declare
  v_rls    boolean;
  v_force  boolean;
  v_pol    text;
  v_polcmd text;
  v_grant  text;
begin
  select c.relrowsecurity, c.relforcerowsecurity into v_rls, v_force
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'svc_payments';

  if v_rls is null then
    raise exception 'الجدول public.svc_payments مش موجود — وقفت';
  end if;

  select coalesce(string_agg(p.polname::text, ' · '), 'مفيش')
    into v_pol
    from pg_policy p join pg_class c on c.oid = p.polrelid
    join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'svc_payments';

  select string_agg(distinct p.polcmd::text, ',') into v_polcmd
    from pg_policy p join pg_class c on c.oid = p.polrelid
    join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'svc_payments';

  select coalesce(string_agg(g.privilege_type, ', ' order by g.privilege_type), 'مفيش')
    into v_grant
    from information_schema.role_table_grants g
   where g.table_schema = 'public' and g.table_name = 'svc_payments'
     and g.grantee = 'authenticated';

  insert into _r values (5,'(٠) قبل','RLS مفعّل؟',
    'rowsecurity=' || coalesce(v_rls::text,'—') || ' · force=' || coalesce(v_force::text,'—'));
  insert into _r values (6,'(٠) قبل','السياسات',
    coalesce(v_pol,'مفيش') || ' · الأوامر=' || coalesce(v_polcmd,'—'));
  insert into _r values (7,'(٠) قبل','صلاحيات authenticated على الجدول', v_grant);

  if v_rls is not true then
    raise exception 'RLS مش مفعّل على svc_payments — grant لـauthenticated هيكشف كل الصفوف. وقفت قبل أي تعديل.';
  end if;
  if v_pol = 'مفيش' then
    raise exception 'مفيش أي سياسة على svc_payments — grant من غير سياسة = مفيش فلترة. وقفت.';
  end if;
end $$;

-- ---------------------------------------------------------------------
-- (١) الـgrant
-- ---------------------------------------------------------------------
grant select on public.svc_payments to authenticated;

insert into _r values (10,'(١) تنفيذ','grant select on public.svc_payments to authenticated',
  'اتنفّذ — بدون grant option، SELECT بس');

-- ---------------------------------------------------------------------
-- (٢) بعد — من الكتالوج
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 20, '(٢) بعد', 'صلاحيات authenticated على الجدول',
       coalesce(string_agg(g.privilege_type, ', ' order by g.privilege_type), 'مفيش')
  from information_schema.role_table_grants g
 where g.table_schema = 'public' and g.table_name = 'svc_payments'
   and g.grantee = 'authenticated';

insert into _r (ord, sec, item, detail)
select 21, '(٢) بعد', 'الحكم',
       case when exists (select 1 from information_schema.role_table_grants g
                          where g.table_schema='public' and g.table_name='svc_payments'
                            and g.grantee='authenticated' and g.privilege_type='SELECT')
            then 'PASS — authenticated عنده SELECT'
            else 'FAIL — لسه مفيش SELECT' end;

insert into _r (ord, sec, item, detail)
select 22, '(٢) بعد', 'anon',
       case when exists (select 1 from information_schema.role_table_grants g
                          where g.table_schema='public' and g.table_name='svc_payments'
                            and g.grantee='anon' and g.privilege_type='SELECT')
            then 'anon عنده SELECT — راجعه، غالبًا مش المفروض'
            else 'PASS — anon مالوش SELECT' end;

insert into _r (ord, sec, item, detail)
select 23, '(٢) بعد', 'RLS لسه مفعّل',
       case when c.relrowsecurity then 'PASS — الفلترة شغالة' else 'FAIL — RLS اتقفل' end
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname='public' and c.relname='svc_payments';

insert into _r (ord, sec, item, detail)
select 24, '(٢) بعد', 'السياسات بعد التنفيذ',
       coalesce(string_agg(p.polname::text || ' [' || p.polcmd::text || ']', ' · '), 'مفيش')
  from pg_policy p join pg_class c on c.oid = p.polrelid
  join pg_namespace n on n.oid = c.relnamespace
 where n.nspname='public' and c.relname='svc_payments';

select sec, item, detail from _r order by ord, item;
