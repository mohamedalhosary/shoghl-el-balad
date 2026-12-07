-- =====================================================================
-- 187_rollback_home_seed.sql
-- ترجيع داتا 186 بالكامل. كل صف بعلامة ثابتة، فالمسح مضمون ومحدود.
-- مفيش أي طلبات ولا عمولات اتلمست — الداتا دي كلها مزوّدين/خدمات/بوستات/إعلانات.
-- =====================================================================

create temp table if not exists _r (ord int, item text, detail text) on commit drop;

insert into _r values (1,'قبل',
  'مزوّدين=' || (select count(*)::text from public.svc_providers where bio = 'صف تجريبي للعرض — مش مزوّد حقيقي')
  || ' · بوستات=' || (select count(*)::text from public.svc_local_posts where is_test and title like 'تجريبي — %')
  || ' · إعلانات=' || (select count(*)::text from public.svc_job_listings where is_test and title like 'تجريبي — %'));

delete from public.svc_provider_services
 where provider_id in (select id from public.svc_providers where bio = 'صف تجريبي للعرض — مش مزوّد حقيقي');

delete from public.svc_providers
 where bio = 'صف تجريبي للعرض — مش مزوّد حقيقي';

delete from public.svc_local_posts
 where is_test and title like 'تجريبي — %';

delete from public.svc_job_listings
 where is_test and title like 'تجريبي — %';

insert into _r values (2,'بعد',
  'مزوّدين=' || (select count(*)::text from public.svc_providers where bio = 'صف تجريبي للعرض — مش مزوّد حقيقي')
  || ' · بوستات=' || (select count(*)::text from public.svc_local_posts where is_test and title like 'تجريبي — %')
  || ' · إعلانات=' || (select count(*)::text from public.svc_job_listings where is_test and title like 'تجريبي — %')
  || ' · إجمالي المزوّدين=' || (select count(*)::text from public.svc_providers)
  || ' · إجمالي البوستات=' || (select count(*)::text from public.svc_local_posts));

select item, detail from _r order by ord;
