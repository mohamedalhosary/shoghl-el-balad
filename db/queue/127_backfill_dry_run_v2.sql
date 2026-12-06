-- 127_backfill_dry_run_v2.sql — تقرير فقط (READ ONLY). مفيش أي كتابة في الملف ده.
--
-- الغرض: يورّي بالظبط إيه اللي هيحصل لكل صف لو عملنا الترحيل، قبل أي تنفيذ.
-- النتيجة: صف واحد JSON فيه كل التفاصيل. شغّله زي ما هو.
--
-- الخلفية: 3 طلبات مكتملة من غير عقد مالي (116) + استرداد واحد أكبر من المدفوع.
-- كلهم اتعملوا قبل تنفيذ 116، وupdated_at متطابق على التلاتة (عملية جماعية).

with ord as (
  select o.id, o.code, o.status, o.is_test, o.created_at, o.updated_at,
         coalesce(o.final_price, o.agreed_price) as price,
         m.money_state
    from public.svc_orders o
    left join public.svc_order_money m on m.order_id = o.id
   where o.status = 'completed'
     and coalesce(o.final_price, o.agreed_price) is not null
     and not exists (select 1 from public.svc_order_financials f where f.order_id = o.id)
), comm as (
  select distinct on (c.order_id) c.order_id, c.id as commission_id, c.base_amount, c.rate, c.amount, c.status
    from public.svc_commissions c
   where c.order_id in (select id from ord)
   order by c.order_id, c.created_at
), rule as (
  select id, version, rate from public.svc_commission_rules where is_active limit 1
), proposed as (
  select o.id, o.code, o.is_test, o.created_at, o.price, o.money_state,
         c.commission_id, c.base_amount as old_base, c.rate as old_rate, c.amount as old_amount, c.status as commission_status,
         (public.svc_commission_calc(o.price)->>'commission_amount')::numeric as calc_amount_now,
         (public.svc_commission_calc(o.price)->>'rate')::numeric as calc_rate_now,
         r.id as rule_id, r.version as rule_version,
         -- القيم المقترحة للترحيل: من صف العمولة الموجود (الحقيقة التاريخية) وإلا من الحساب الحالي
         coalesce(c.base_amount, o.price) as new_base,
         coalesce(c.rate, (public.svc_commission_calc(o.price)->>'rate')::numeric) as new_rate,
         coalesce(c.amount, (public.svc_commission_calc(o.price)->>'commission_amount')::numeric) as new_amount,
         coalesce(c.base_amount, o.price)
           - coalesce(c.amount, (public.svc_commission_calc(o.price)->>'commission_amount')::numeric) as new_net,
         case when c.commission_id is null then 'من الحساب الحالي' else 'من صف العمولة الموجود' end as source
    from ord o
    left join comm c on c.order_id = o.id
    left join rule r on true
), rf as (
  select r.id as refund_id, r.order_id, o.code, r.amount, r.status, r.created_at, r.requested_by, r.approved_by,
         r.reason, r.note, r.idempotency_key, o.is_test,
         (select count(*) from public.svc_payment_transactions p where p.order_id = r.order_id) as payment_rows,
         (select coalesce(sum(p.amount),0) from public.svc_payment_transactions p
           where p.order_id = r.order_id and p.purpose='service' and p.status='succeeded' and not p.is_simulated) as paid_real,
         (select count(*) from public.svc_refunds x where x.order_id = r.order_id) as refunds_on_order,
         (select count(*) from public.svc_commission_adjustments a
            join public.svc_commissions c2 on c2.id = a.commission_id where c2.order_id = r.order_id) as adj_on_order
    from public.svc_refunds r
    left join public.svc_orders o on o.id = r.order_id
   where r.amount > (select coalesce(sum(p.amount),0) from public.svc_payment_transactions p
                      where p.order_id = r.order_id and p.purpose='service' and p.status='succeeded' and not p.is_simulated)
)
select jsonb_pretty(jsonb_build_object(
  'note', 'READ ONLY — مفيش أي كتابة. القيم دي هي اللي هتتكتب لو التنفيذ اتم.',
  'orders_count', (select count(*) from proposed),
  'orders', coalesce((select jsonb_agg(jsonb_build_object(
      'order_id', p.id, 'code', p.code, 'is_test', p.is_test, 'created_at', p.created_at,
      'price', p.price, 'money_state', p.money_state,
      'existing_commission', case when p.commission_id is null then null else jsonb_build_object(
          'commission_id', p.commission_id, 'base', p.old_base, 'rate', p.old_rate,
          'amount', p.old_amount, 'status', p.commission_status) end,
      'calc_with_active_rule', jsonb_build_object('rate', p.calc_rate_now, 'amount', p.calc_amount_now),
      'differs_from_existing', case when p.commission_id is null then null
          else (p.old_amount is distinct from p.calc_amount_now) end,
      'proposed_financial_v1', jsonb_build_object(
          'version', 1, 'service_value', p.price, 'discount', 0, 'commission_base', p.new_base,
          'commission_rate', p.new_rate, 'commission_amount', p.new_amount, 'provider_net', p.new_net,
          'rule_id', p.rule_id, 'rule_version', p.rule_version, 'source_of_values', p.source,
          'reason', 'ترحيل تاريخي قبل 116')
    ) order by p.created_at) from proposed p), '[]'::jsonb),
  'refunds_count', (select count(*) from rf),
  'refunds', coalesce((select jsonb_agg(jsonb_build_object(
      'refund_id', x.refund_id, 'order_id', x.order_id, 'code', x.code, 'amount', x.amount,
      'status', x.status, 'created_at', x.created_at, 'is_test', x.is_test,
      'requested_by', x.requested_by, 'approved_by', x.approved_by, 'reason', x.reason, 'note', x.note,
      'idempotency_key', x.idempotency_key, 'payment_rows', x.payment_rows, 'paid_real', x.paid_real,
      'refunds_on_order', x.refunds_on_order, 'commission_adjustments_on_order', x.adj_on_order,
      'proposed_action', 'delete (بيانات تجريبية: is_test=true وصفر مدفوعات) — بعد موافقة')
    order by x.created_at) from rf x), '[]'::jsonb),
  'after_apply_expected', jsonb_build_object(
      'completed_without_financials', 0,
      'refund_exceeds_paid', 0,
      'note', 'المطابقة لازم ترجّع صفر بعد 128. لو رجّعت حاجة، يبقى فيه سبب تاني لازم يتشخص.')
));
