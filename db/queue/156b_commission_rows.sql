-- 156b — آخر 8 عمولات: الأساس والعمولة والحالة والتاريخ (قراءة فقط)
select left(id::text, 8) as id,
       status,
       base_amount,
       amount,
       created_at,
       (to_jsonb(c) ? 'is_test') as has_is_test,
       (to_jsonb(c) ->> 'is_test') as is_test
  from public.svc_commissions c
 order by created_at desc
 limit 8;
