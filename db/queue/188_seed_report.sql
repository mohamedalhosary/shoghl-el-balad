select 'empty_main_cats' as k, coalesce((select string_agg(c.name_ar || ' (خدمات=' || (select count(*) from public.svc_services s where s.category_id = c.id and s.is_active)::text || ')', ' · ')
  from public.svc_categories c where c.is_active and c.parent_id is null
   and coalesce((select sum((x->>'available_count')::int) from jsonb_array_elements(public.svc_catalog_summary('a37280ec-4f92-48e5-a828-8de3f69822d7')) x where x->>'id' = c.id::text),0) = 0),'(none)') as v
union all
select 'counts', 'مزوّدين تجريبيين=' || (select count(*)::text from public.svc_providers where bio = 'صف تجريبي للعرض — مش مزوّد حقيقي')
  || ' · روابط خدمة=' || (select count(*)::text from public.svc_provider_services ps join public.svc_providers p on p.id=ps.provider_id where p.bio = 'صف تجريبي للعرض — مش مزوّد حقيقي')
  || ' · بوستات=' || (select count(*)::text from public.svc_local_posts where is_test and title like 'تجريبي — %')
  || ' · إعلانات=' || (select count(*)::text from public.svc_job_listings where is_test and title like 'تجريبي — %')
union all
select 'money', 'عمولات آخر 30 دقيقة=' || (select count(*)::text from public.svc_commissions where created_at > now() - interval '30 minutes')
  || ' · تسويات=' || (select count(*)::text from public.svc_commission_settlements where created_at > now() - interval '30 minutes')
  || ' · طلبات جديدة=' || (select count(*)::text from public.svc_orders where created_at > now() - interval '30 minutes')
  || ' · إجمالي الطلبات=' || (select count(*)::text from public.svc_orders);
