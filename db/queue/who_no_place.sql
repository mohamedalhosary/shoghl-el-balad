select coalesce(jsonb_agg(jsonb_build_object('code',o.code,'status',o.status,'created',o.created_at,
        'order_is_test',o.is_test,'phone',pr.phone,'name',pr.full_name,'profile_is_test',pr.is_test,
        'village',pr.village_id,'area',pr.area_id) order by o.created_at)::text,'[]') as rows
  from public.svc_orders o
  left join public.svc_profiles pr on pr.user_id = o.resident_id
 where o.area_id is null and o.status in ('sent','quoted','completed','cancelled','draft');
