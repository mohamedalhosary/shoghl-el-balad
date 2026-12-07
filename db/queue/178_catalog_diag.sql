-- 178 — ليه الكتالوج فاضي: ربط الخدمات بالتصنيفات + ملخص الكتالوج
select * from (
  select 'summary' as item, left(to_jsonb(public.svc_catalog_summary(null))::text, 500) as v
  union all
  select 'services_total', (select count(*)::text from public.svc_services)
  union all
  select 'services_with_category', (select count(*)::text from public.svc_services where category_id is not null)
  union all
  select 'services_active', (select count(*)::text from public.svc_services where is_active)
  union all
  select 'svc_cols',
         coalesce((select string_agg(column_name, ',' order by ordinal_position)
                     from information_schema.columns where table_schema='public' and table_name='svc_services'), '-')
  union all
  select 'cats_total', (select count(*)::text from public.svc_categories)
  union all
  select 'cat_active', (select count(*)::text from public.svc_categories where is_active)
) t;
