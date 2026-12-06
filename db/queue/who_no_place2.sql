begin;
select set_config('request.jwt.claims',
  (select json_build_object('sub',a.user_id::text,'role','authenticated')::text
     from public.svc_admins a where a.level='super' limit 1), true);
with no_place as (
  select o.code, o.status, o.created_at, o.is_test as order_is_test,
         pr.phone, pr.full_name, pr.is_test as profile_is_test,
         pr.village_id, pr.area_id
    from public.svc_orders o left join public.svc_profiles pr on pr.user_id = o.resident_id
   where o.area_id is null
)
select 'reconcile' as k, public.svc_admin_reconcile()::text as v
union all
select 'no_place', coalesce(jsonb_agg(to_jsonb(no_place))::text,'[]') from no_place
union all
select 'profiles_without_village', (select coalesce(jsonb_agg(jsonb_build_object('phone',pr.phone,'name',pr.full_name,'is_test',pr.is_test,'created',pr.created_at))::text,'[]')
   from public.svc_profiles pr where pr.village_id is null);
commit;
