select coalesce(jsonb_agg(to_jsonb(x))::text,'[]') as order_row from (
  select o.code, o.status, o.mode, o.area_id, o.village_id, o.provider_id, o.is_test,
         o.description, o.address_text, o.created_at,
         (select coalesce(jsonb_agg(jsonb_build_object('name',p.display_name,'phone',p.phone))::text,'[]')
            from public.svc_order_targets t join public.svc_providers p on p.id=t.provider_id
           where t.order_id=o.id) as targets,
         (select a.name_ar from public.svc_areas a where a.id=o.area_id) as area_name,
         (select v.name_ar from public.svc_villages v where v.id=o.village_id) as village_name
    from public.svc_orders o where o.code='SHB-1DDDA') x;
