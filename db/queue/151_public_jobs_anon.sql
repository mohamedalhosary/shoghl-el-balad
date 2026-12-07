-- 151 — أعمدة svc_public_jobs + نداء anon حي (قراءة فقط)
select 'column' as item, column_name as k, data_type as v
  from information_schema.columns where table_schema='public' and table_name='svc_public_jobs' order by ordinal_position;

do $$
declare n int; v_err text;
begin
  begin
    set local role anon;
    execute 'select count(*) from public.svc_public_jobs' into n;
    reset role;
    raise notice 'anon_public_jobs=%', n;
  exception when others then
    reset role; raise notice 'anon_public_jobs=ERR %', sqlerrm;
  end;
end $$;

select 'anon_read' as item, 'svc_public_jobs' as k,
       coalesce((select count(*)::text from (select 1) x where false), '0') as v;
