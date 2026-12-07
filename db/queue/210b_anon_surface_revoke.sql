-- 210b_anon_surface_revoke.sql
-- تعديل واحد فقط: سحب EXECUTE من public و anon عن كل دالة اسمها svc_admin_% أو svc_require_admin%.
-- مفيش لمس لأي جسم دالة، ولا لأي جدول، ولا لأي سياسة. authenticated زي ما هو.
-- معاملة واحدة: لو أي فحص فشل، كل حاجة بترجع زي ما كانت.

begin;

-- 1) صورة الحالة قبل السحب (السطر اللي تحت عشان إعادة التنفيذ في نفس الجلسة ماتفشلش)
drop table if exists _acl_before;
create temp table _acl_before as
select p.oid                                              as fn_oid,
       p.proname                                          as fn_name,
       p.oid::regprocedure::text                          as signature,
       coalesce(array_to_string(p.proacl, ' | '), '(default: PUBLIC)')  as acl_before,
       has_function_privilege('anon',          p.oid, 'EXECUTE')        as anon_before,
       has_function_privilege('authenticated', p.oid, 'EXECUTE')        as auth_before
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and (p.proname like 'svc_admin_%' or p.proname like 'svc_require_admin%');

-- 2) السحب
do $$
declare r record;
        n_done int := 0;
begin
  for r in select p.oid::regprocedure as sig
             from pg_proc p
             join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public'
              and (p.proname like 'svc_admin_%' or p.proname like 'svc_require_admin%')
  loop
    execute format('revoke execute on function %s from public, anon', r.sig);
    n_done := n_done + 1;
  end loop;
  raise notice 'revoked from public+anon on % function(s)', n_done;
end $$;

-- 3) الفحص: anon ممنوع تمامًا، وauthenticated مالوش أقل من الأول
do $$
declare v_bad_anon  int;
        v_bad_auth  int;
        v_total     int;
begin
  select count(*) into v_total from _acl_before;

  select count(*) into v_bad_anon
    from _acl_before b
    join pg_proc p on p.oid = b.fn_oid
   where has_function_privilege('anon', p.oid, 'EXECUTE');

  select count(*) into v_bad_auth
    from _acl_before b
    join pg_proc p on p.oid = b.fn_oid
   where b.auth_before
     and not has_function_privilege('authenticated', p.oid, 'EXECUTE');

  if v_bad_anon > 0 then
    raise exception 'ASSERT FAIL: % من % دالة لسه anon بيقدر ينفّذها', v_bad_anon, v_total;
  end if;
  if v_bad_auth > 0 then
    raise exception 'ASSERT FAIL: % دالة كانت متاحة لـauthenticated وبقت مقفولة — تراجع', v_bad_auth;
  end if;

  raise notice 'ASSERT PASS: % دالة · anon = 0 · authenticated لم ينقص', v_total;
end $$;

commit;

-- 4) التقرير النهائي (آخر استعلام = اللي بيتعرض)
select b.fn_name                                              as function_name,
       b.signature                                            as signature,
       b.acl_before                                           as acl_before,
       coalesce(array_to_string(p.proacl, ' | '), '(default: PUBLIC)') as acl_after,
       b.anon_before                                          as anon_before,
       has_function_privilege('anon', p.oid, 'EXECUTE')        as anon_after,
       b.auth_before                                          as auth_before,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as auth_after
from _acl_before b
join pg_proc p on p.oid = b.fn_oid
order by b.fn_name, b.signature;

-- 5) الإجمالي في صف واحد
select count(*)                                                                   as functions_in_scope,
       count(*) filter (where has_function_privilege('anon', p.oid, 'EXECUTE'))    as still_anon_executable,
       count(*) filter (where has_function_privilege('authenticated', p.oid, 'EXECUTE')) as authenticated_executable
from _acl_before b
join pg_proc p on p.oid = b.fn_oid;
