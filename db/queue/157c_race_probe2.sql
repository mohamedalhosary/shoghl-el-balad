-- 157c — فحص قبل السباق: أعمدة حقيقية من 155، ومعرفة ليه 157 مدرجش صف
select * from (
  select 'a' as item,
         (select count(*)::text from public.svc_commissions where base_amount = 200.00 and rate = 0.10) as v1,
         (select string_agg(id::text || ' status=' || status, ',') from public.svc_jobs where is_test) as v2
  union all
  select 'b',
         (select string_agg(p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')', ' | ')
            from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname ilike '%commission_settle%'),
         (select string_agg(user_id::text, ',') from public.svc_profiles where role = 'admin')
  union all
  select 'c',
         (select count(*)::text from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id where j.is_test),
         (select string_agg(left(id::text,8) || '/' || left(coalesce(order_id::text,'-'),8), ',') from public.svc_commissions where created_at > now() - interval '3 hours')
  union all
  select 'd',
         (select count(*)::text from public.svc_jobs j where j.is_test and not exists (select 1 from public.svc_commissions c where c.job_id = j.id)),
         (select string_agg(relname || ':' || relrowsecurity::text, ',') from pg_class where relname in ('svc_commissions','svc_commission_settlements','svc_commission_settlement_items'))
) t;
