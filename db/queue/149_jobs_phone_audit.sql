-- 149 — تدقيق قراءة فقط: كام رقم موبايل كان مكشوف في svc_job_listings، ومن إمتى
create temp table if not exists _a (ord int, item text, k text, v text) on commit drop;
truncate _a;

insert into _a
select 10, 'jobs', 'إجمالي الصفوف', count(*)::text from public.svc_job_listings
union all
select 11, 'jobs', 'فيها phone مش فاضي', count(*)::text from public.svc_job_listings where coalesce(btrim(phone),'') <> ''
union all
select 12, 'jobs', 'منهم is_test = true', count(*)::text from public.svc_job_listings where coalesce(btrim(phone),'') <> '' and is_test
union all
select 13, 'jobs', 'منهم حقيقي (is_test = false)', count(*)::text from public.svc_job_listings where coalesce(btrim(phone),'') <> '' and not is_test
union all
select 14, 'jobs', 'أقدم created_at برقم', coalesce(min(created_at)::text,'—') from public.svc_job_listings where coalesce(btrim(phone),'') <> ''
union all
select 15, 'jobs', 'أحدث created_at برقم', coalesce(max(created_at)::text,'—') from public.svc_job_listings where coalesce(btrim(phone),'') <> '';

insert into _a
select 20, 'pg_stat', 'seq_scan', coalesce(seq_scan::text,'—') from pg_stat_user_tables where schemaname='public' and relname='svc_job_listings'
union all
select 21, 'pg_stat', 'idx_scan', coalesce(idx_scan::text,'—') from pg_stat_user_tables where schemaname='public' and relname='svc_job_listings'
union all
select 22, 'pg_stat', 'seq_tup_read', coalesce(seq_tup_read::text,'—') from pg_stat_user_tables where schemaname='public' and relname='svc_job_listings'
union all
select 23, 'pg_stat', 'idx_tup_fetch', coalesce(idx_tup_fetch::text,'—') from pg_stat_user_tables where schemaname='public' and relname='svc_job_listings';

do $$
declare n int; v_err text;
begin
  begin
    set local role anon;
    execute 'select count(*) from public.svc_job_listings' into n;
    reset role;
    insert into _a values (30,'anon_read','svc_job_listings',n::text);
  exception when others then
    reset role; v_err := sqlerrm;
    insert into _a values (30,'anon_read','svc_job_listings','ممنوع: '||v_err);
  end;
  begin
    set local role anon;
    execute 'select count(*) from public.svc_job_listings where coalesce(btrim(phone),'''') <> '''' ' into n;
    reset role;
    insert into _a values (31,'anon_read','صفوف فيها phone (anon)',n::text);
  exception when others then
    reset role; v_err := sqlerrm;
    insert into _a values (31,'anon_read','صفوف فيها phone (anon)','ممنوع: '||v_err);
  end;
end $$;

insert into _a
select 40, 'grants', 'svc_job_listings', a.grantee::regrole::text || ':' || a.privilege_type
  from pg_class c join pg_namespace n on n.oid=c.relnamespace, aclexplode(c.relacl) a
 where n.nspname='public' and c.relname='svc_job_listings'
   and a.privilege_type in ('SELECT','INSERT','UPDATE','DELETE')
 order by 1, 4;

select item, k, v from _a order by ord, k;
