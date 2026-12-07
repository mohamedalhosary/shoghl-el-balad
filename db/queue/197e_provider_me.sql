create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;
insert into _r values (1,'providers','كل حساب role=provider وحالته',
  (select coalesce(string_agg(coalesce(p.phone,'-') || ' · ' || coalesce(p.full_name,'-') || ' · صف مزود=' || case when pr.id is null then 'مفيش' else coalesce(pr.verification_status::text,'?') end, ' || ' order by p.phone),'مفيش')
     from svc_profiles p left join svc_providers pr on pr.user_id=p.user_id where p.role='provider'));
insert into _r values (2,'svc_me','بيرجّع مفتاح provider؟',
  (select case when p.prosrc ~* '''provider''' then 'أيوه' else 'لأ' end from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='svc_me' limit 1));
insert into _r values (3,'svc_me','طول التعريف', (select length(p.prosrc)::text from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='svc_me' limit 1));
insert into _r values (4,'svc_me','مقتطف', (select substring(p.prosrc from greatest(1, position('provider' in p.prosrc)-200) for 400) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='svc_me' limit 1));
select sec, item, detail from _r order by ord;
