-- 156 — تشخيص I6: آخر عمولات على الحي (قراءة فقط)
select 'commission' as item,
       left(c.id::text, 8) as id,
       c.status,
       c.base_amount,
       c.amount,
       (select string_agg(k || '=' || (to_jsonb(c) ->> k), ' · ')
          from unnest(array['rate','rate_pct','percent','is_test','created_at','free_until','waived']) k
         where to_jsonb(c) ? k) as extra
  from public.svc_commissions c
 order by c.created_at desc
 limit 8;

select 'rules' as item, r.*
  from public.svc_commission_rules r
 limit 5;
