-- 151 — أعمدة svc_public_jobs + قراءة anon حية على الـview وعلى الجدول (قراءة فقط)
create temp table if not exists _j (item text, k text, v text) on commit drop;
truncate _j;
insert into _j select 'column', column_name, data_type
  from information_schema.columns where table_schema='public' and table_name='svc_public_jobs' order by ordinal_position;
do $$
declare n int;
begin
  begin
    set local role anon;
    execute 'select count(*) from public.svc_public_jobs' into n;
    reset role;
    insert into _j values ('anon_read','svc_public_jobs',n::text);
  exception when others then
    reset role; insert into _j values ('anon_read','svc_public_jobs','ممنوع: '||sqlerrm);
  end;
  begin
    set local role anon;
    execute 'select count(*) from public.svc_job_listings' into n;
    reset role;
    insert into _j values ('anon_read','svc_job_listings',n::text);
  exception when others then
    reset role; insert into _j values ('anon_read','svc_job_listings','ممنوع: '||sqlerrm);
  end;
end $$;
select item, k, v from _j order by 1, 2;
