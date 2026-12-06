-- diag_reconcile_4.sql — تشخيص الأربع شذوذ اللي رجّعتهم المطابقة (قراءة فقط، مفيش أي كتابة)
-- شغّله كله مرة واحدة: كل استعلام لوحده في SQL Editor عشان تشوف نتيجته، أو شغّله سطر سطر.

-- ٠) تاريخ تنفيذ 116 (أقدم قاعدة عمولة) — كل حاجة قبل التاريخ ده تاريخية
select min(created_at) as commission_rules_created_at,
       (select count(*) from public.svc_commission_rules) as rules_count
  from public.svc_commission_rules;

-- ١) الطلبات المكتملة اللي مالهاش عقد مالي (المتوقع ٣)
select o.id, o.code, o.status, o.is_test, o.created_at, o.updated_at,
       coalesce(o.final_price, o.agreed_price) as price,
       (select count(*) from public.svc_order_financials f where f.order_id = o.id) as fin_versions,
       (select count(*) from public.svc_payment_transactions p where p.order_id = o.id) as payment_rows,
       (select count(*) from public.svc_commissions c where c.order_id = o.id) as commission_rows
  from public.svc_orders o
 where o.status = 'completed' and coalesce(o.final_price, o.agreed_price) is not null
   and not exists (select 1 from public.svc_order_financials f where f.order_id = o.id)
 order by o.created_at;

-- ٢) الاستردادات الأكبر من المدفوع (المتوقع ١)
select r.id as refund_id, r.order_id, o.code, r.amount, r.status, r.created_at,
       r.requested_by, r.approved_by, r.reason, r.note, r.idempotency_key, r.kind, o.is_test,
       (select coalesce(sum(p.amount),0) from public.svc_payment_transactions p
         where p.order_id = r.order_id and p.purpose = 'service' and p.status = 'succeeded' and not p.is_simulated) as paid_real,
       (select count(*) from public.svc_payment_transactions p where p.order_id = r.order_id) as payment_rows,
       (select count(*) from public.svc_payment_transactions p where p.order_id = r.order_id and p.is_simulated) as simulated_rows,
       (select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'method',p.method,'status',p.status,'amount',p.amount,
                 'simulated',p.is_simulated,'purpose',p.purpose,'created_at',p.created_at)), '[]'::jsonb)
          from public.svc_payment_transactions p where p.order_id = r.order_id) as payment_rows_detail
  from public.svc_refunds r
  left join public.svc_orders o on o.id = r.order_id
 where r.amount > (select coalesce(sum(p.amount),0) from public.svc_payment_transactions p
                    where p.order_id = r.order_id and p.purpose = 'service' and p.status = 'succeeded' and not p.is_simulated)
 order by r.created_at;

-- ٣) كل الشذوذ بالتفصيل (نفس اللي المطابقة بترجّعه، مفيش صلاحيات مطلوبة هنا)
begin;
select set_config('request.jwt.claims',
  json_build_object('sub',(select user_id::text from public.svc_admins where level='super' limit 1),'role','authenticated')::text, true);
select jsonb_pretty(x) from jsonb_array_elements(public.svc_admin_reconcile()->'issues') x;
rollback;
