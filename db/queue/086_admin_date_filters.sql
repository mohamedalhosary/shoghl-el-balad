-- 086_admin_date_filters.sql — فلتر تاريخ حقيقي على دوال اللوحة
-- المشكلة: فلتر التاريخ في اللوحة كان بيشتغل على آخر 500 صف بس، والأرقام الكبيرة مكنتش بتتأثر.
--
-- اللي اتعمل:
--  • `svc_admin_dashboard(p_from, p_to)` — نفس المفاتيح بالحرف + فلتر على created_at.
--    العدّادات اللي معناها «دلوقتي» (معلق/مفتوح/نزاعات/بلاغات) بتفضل لحظية ومش بتتفلتر،
--    واللي معناها «حصل في الفترة» (مستخدمين/مزوّدين/طلبات/شغلانات/GMV/عمولات/top_areas) بتتفلتر.
--    الرد بيزوّد مفتاحين جداد: `range` و`filtered_keys` — إضافة بس.
--  • `svc_admin_jobs(p_status, p_limit, p_offset, p_from, p_to)` — نفس الأعمدة + فلتر.
--  • `svc_admin_audit(p_entity, p_limit, p_from, p_to)` — نفس الأعمدة + فلتر على a.created_at.
--  • `svc_admin_orders_range(p_status, p_limit, p_offset, p_from, p_to)` — **دالة جديدة**.
--    `svc_admin_orders` مش موجودة في الـbaseline عندي (جاية من 043–058 على الحي) فمش هعيد كتابتها؛
--    سايبها زي ما هي واللوحة تحوّل على `_range`.
--
-- ⚠ تغيير توقيع: التلاتة الأولى بقوا بتوقيع جديد، وبنحذف التوقيع القديم في نفس الترانزاكشن
--   عشان ميبقاش فيه overload ملخبط. أي نداء قديم بيشتغل زي ما هو (المعاملات الجديدة في الآخر وبـdefault).

begin;

-- ---------------------------------------------------------------------------
-- 1) لوحة المعلومات
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_dashboard(p_from timestamp with time zone default null, p_to timestamp with time zone default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  out jsonb;
  v_to timestamp with time zone := coalesce(p_to, now() + interval '1 day');
begin
  perform svc_require_permission('dashboard.read');
  select jsonb_build_object(
    'users', (select count(*) from svc_profiles where not is_test and created_at >= coalesce(p_from, '-infinity') and created_at < v_to),
    'residents', (select count(*) from svc_profiles where role = 'resident' and not is_test and created_at >= coalesce(p_from, '-infinity') and created_at < v_to),
    'providers', (select count(*) from svc_providers where not is_test and created_at >= coalesce(p_from, '-infinity') and created_at < v_to),
    'providers_pending', (select count(*) from svc_providers where verification_status = 'pending' and not is_test),
    'orders', (select count(*) from svc_orders where not is_test and created_at >= coalesce(p_from, '-infinity') and created_at < v_to),
    'orders_open', (select count(*) from svc_orders where status in ('sent','quoted','agreed','on_way','arrived','started','provider_done') and not is_test),
    'jobs', (select count(*) from svc_jobs where not is_test and created_at >= coalesce(p_from, '-infinity') and created_at < v_to),
    'jobs_completed', (select count(*) from svc_jobs where status = 'completed' and not is_test and created_at >= coalesce(p_from, '-infinity') and created_at < v_to),
    'completion_rate', coalesce((select round(100.0 * count(*) filter (where status = 'completed') / greatest(count(*),1), 1)
                                   from svc_jobs where not is_test and created_at >= coalesce(p_from, '-infinity') and created_at < v_to), 0),
    'gmv', (select coalesce(sum(amount),0) from svc_transactions
             where kind = 'job_value' and status = 'posted' and created_at >= coalesce(p_from, '-infinity') and created_at < v_to),
    'commission_accrued', (select coalesce(sum(amount),0) from svc_commissions
             where status <> 'waived' and created_at >= coalesce(p_from, '-infinity') and created_at < v_to),
    'commission_collected', (select coalesce(sum(amount),0) from svc_commissions
             where status = 'collected' and created_at >= coalesce(p_from, '-infinity') and created_at < v_to),
    'commission_pending', (select coalesce(sum(amount),0) from svc_commissions where status in ('pending','invoiced')),
    'collections_pending', (select count(*) from svc_collections where status = 'pending'),
    'refunds_pending', (select count(*) from svc_refunds where status = 'pending'),
    'disputes_open', (select count(*) from svc_disputes where status = 'open'),
    'reports_open', (select count(*) from svc_reports where status in ('open','in_review')),
    'posts_pending', (select count(*) from svc_local_posts where status = 'pending_review'),
    'listings_pending', (select count(*) from svc_job_listings where status = 'pending_review'),
    'commission_rate', svc_commission_rate(),
    'hide_test_data', (select hide_test_data from svc_settings where id = 1),
    'range', jsonb_build_object('from', p_from, 'to', p_to),
    'filtered_keys', to_jsonb(array['users','residents','providers','orders','jobs','jobs_completed','completion_rate','gmv','commission_accrued','commission_collected','top_areas']),
    'top_areas', (select coalesce(jsonb_agg(t),'[]'::jsonb) from (
        select coalesce(v.name_ar, a.name_ar, 'غير محدد') as name, count(o.id) as orders
          from svc_orders o left join svc_villages v on v.id = o.village_id left join svc_areas a on a.id = v.area_id
         where o.created_at >= coalesce(p_from, '-infinity') and o.created_at < v_to
         group by 1 order by 2 desc limit 5) t)
  ) into out;
  return out;
end $function$;

drop function if exists public.svc_admin_dashboard();
grant execute on function public.svc_admin_dashboard(timestamp with time zone, timestamp with time zone) to authenticated;

-- ---------------------------------------------------------------------------
-- 2) الشغلانات
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_jobs(
  p_status text default 'all',
  p_limit integer default 100,
  p_offset integer default 0,
  p_from timestamp with time zone default null,
  p_to timestamp with time zone default null
)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  hide_test boolean := coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false);
  v_to timestamp with time zone := coalesce(p_to, now() + interval '1 day');
begin
  perform svc_require_permission('jobs.read');
  return coalesce((select jsonb_agg(t) from (
    select j.id, j.code, j.status, j.agreed_price, j.final_price, j.created_at, j.completed_at, j.is_test,
           o.code as order_code, o.description, o.address_text,
           pr.display_name as provider_name, pf.full_name as resident_name, pf.phone as resident_phone,
           (select c.amount from svc_commissions c where c.job_id = j.id) as commission,
           (select c.status from svc_commissions c where c.job_id = j.id) as commission_status
      from svc_jobs j
      join svc_orders o on o.id = j.order_id
      left join svc_providers pr on pr.id = j.provider_id
      left join svc_profiles pf on pf.user_id = j.resident_id
     where (p_status = 'all' or j.status = p_status)
       and (not hide_test or not j.is_test)
       and j.created_at >= coalesce(p_from, '-infinity')
       and j.created_at < v_to
     order by j.created_at desc limit p_limit offset p_offset) t), '[]'::jsonb);
end $function$;

drop function if exists public.svc_admin_jobs(text, integer, integer);
grant execute on function public.svc_admin_jobs(text, integer, integer, timestamp with time zone, timestamp with time zone) to authenticated;

-- ---------------------------------------------------------------------------
-- 3) التدقيق
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_audit(
  p_entity text default null,
  p_limit integer default 100,
  p_from timestamp with time zone default null,
  p_to timestamp with time zone default null
)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_to timestamp with time zone := coalesce(p_to, now() + interval '1 day');
begin
  perform svc_require_permission('audit.read');
  return coalesce((select jsonb_agg(t) from (
    select a.id, a.actor, a.action, a.entity, a.entity_id, a.meta, a.created_at, pf.full_name as actor_name
      from svc_audit a left join svc_profiles pf on pf.user_id = a.actor
     where (p_entity is null or a.entity = p_entity)
       and a.created_at >= coalesce(p_from, '-infinity')
       and a.created_at < v_to
     order by a.created_at desc limit p_limit) t), '[]'::jsonb);
end $function$;

drop function if exists public.svc_admin_audit(text, integer);
grant execute on function public.svc_admin_audit(text, integer, timestamp with time zone, timestamp with time zone) to authenticated;

-- ---------------------------------------------------------------------------
-- 4) الطلبات — دالة جديدة (القديمة مش موجودة عندي فمش هعيد كتابتها)
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_orders_range(
  p_status text default 'all',
  p_limit integer default 100,
  p_offset integer default 0,
  p_from timestamp with time zone default null,
  p_to timestamp with time zone default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_to timestamp with time zone := coalesce(p_to, now() + interval '1 day');
begin
  perform svc_require_permission('orders.read');
  return coalesce((select jsonb_agg(t) from (
    select o.id, o.code, o.status, o.mode, o.created_at, o.updated_at,
           o.estimate_max, o.agreed_price, o.final_price, o.is_test,
           o.description, o.address_text,
           s.name_ar as service_name, c.name_ar as category_name,
           coalesce(v.name_ar, a.name_ar) as place_name,
           pf.full_name as resident_name, pf.phone as resident_phone,
           pr.display_name as provider_name,
           (select count(*) from svc_quotes q where q.order_id = o.id) as quotes_count
      from svc_orders o
      left join svc_services s on s.id = o.service_id
      left join svc_categories c on c.id = o.category_id
      left join svc_villages v on v.id = o.village_id
      left join svc_areas a on a.id = o.area_id
      left join svc_profiles pf on pf.user_id = o.resident_id
      left join svc_providers pr on pr.id = o.provider_id
     where (p_status = 'all' or o.status = p_status)
       and o.created_at >= coalesce(p_from, '-infinity')
       and o.created_at < v_to
     order by o.created_at desc limit p_limit offset p_offset) t), '[]'::jsonb);
end $function$;

grant execute on function public.svc_admin_orders_range(text, integer, integer, timestamp with time zone, timestamp with time zone) to authenticated;

commit;
