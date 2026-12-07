-- 180 — هل المشكلة في نطاق المنطقة؟ اختبار على منطقة فاقوس نفسها
select * from (
  select 'scope_area_null' as item, coalesce(public.svc_scope_area(null)::text, 'NULL') as v
  union all
  select 'faqous_area',
         coalesce((select a.id::text || ' / ' || a.name_ar from public.svc_areas a where a.name_ar like '%فاقوس%' limit 1), 'مفيش')
  union all
  select 'summary_by_area',
         left(to_jsonb(public.svc_catalog_summary((select a.id from public.svc_areas a where a.name_ar like '%فاقوس%' limit 1)))::text, 300)
  union all
  select 'summary_by_village',
         left(to_jsonb(public.svc_catalog_summary((select v.id from public.svc_villages v where v.name_ar like '%فاقوس%' limit 1)))::text, 300)
) t;
