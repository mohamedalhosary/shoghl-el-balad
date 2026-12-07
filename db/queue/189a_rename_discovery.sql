select 'prov_names' as k, string_agg(display_name, ' · ') as v from (select display_name from public.svc_providers where is_test order by display_name limit 25) x
union all
select 'prov_names_rest', (select count(*)::text from public.svc_providers where is_test) || ' test providers · distinct names=' || (select count(distinct display_name)::text from public.svc_providers where is_test)
union all
select 'posts', coalesce((select string_agg(title, ' · ') from public.svc_local_posts where is_test),'(none)')
union all
select 'jobs', coalesce((select string_agg(title, ' · ') from public.svc_job_listings where is_test),'(none)')
union all
select 'test_services', (select count(*)::text from public.svc_services where is_test) || ' · ' || coalesce((select string_agg(name_ar, ' · ') from (select name_ar from public.svc_services where is_test limit 5) y),'(none)')
union all
select 'bios', coalesce((select string_agg(distinct bio, ' · ') from (select bio from public.svc_providers where is_test limit 6) z),'(none)');
