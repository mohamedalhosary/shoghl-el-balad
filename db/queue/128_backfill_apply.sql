-- 128_backfill_apply.sql — تنفيذ ترحيل الشذوذ (الموافَق عليه بعد 127 v2)
--
--   أ) 3 طلبات مكتملة من غير عقد مالي → يتكتب لها إصدار مالي ١ بقيم صف العمولة الموجود (الحقيقة التاريخية).
--   ب) حالة الفلوس للتلاتة: 'cash_due' — القاعدة تحت.
--   ج) استرداد واحد تجريبي أكبر من المدفوع → حذف بـapp.fin_test_cleanup.
--   د) إعادة مطابقة، ولازم ترجّع صفر وإلا الترانزاكشن كله بيتراجع.
--
-- ═══ القاعدة اللي استخدمتها لحالة الفلوس ═══
-- حالة الفلوس بتعكس **اللي مسجّل**، مش اللي مفترض. مفيش صف دفع حقيقي للطلبات دي،
-- فمفيش تحصيل مسجّل ⇒ 'cash_due' (كاش مستحق/متوقع، لسه ماتسجّلش).
-- عمولة SHB-18875 حالتها collected وده **حقيقة في الدفتر** ومنفصلة عن حالة دفع الطلب:
-- النظام القديم حصّل عمولته من غير ما يسجّل صف دفع. مش هنخترع صف دفع (ده ادّعاء إن العميل دفع).
-- لو محمد أكد إن العميل دفع كاش فعلًا، نجمع 129: صف دفع كاش + الحالة cash_recorded.
-- أثر جانبي مقصود: التلاتة هيظهروا في «مكتمل غير مدفوع» في اللوحة، وده أصدق من ادّعاء دفع.
--
-- ⚠️ الملف ده بيكتب. أي فشل في أي خطوة = تراجع كامل.

begin;

-- ═══ ٠) فحص الأعمدة (من السكيما الحقيقية) ═══
do $$
declare need text[][] := array[
  ['svc_order_financials','order_id'],['svc_order_financials','version'],['svc_order_financials','service_value'],
  ['svc_order_financials','discount'],['svc_order_financials','travel_fee'],['svc_order_financials','materials'],
  ['svc_order_financials','taxes'],['svc_order_financials','payment_fee'],['svc_order_financials','other_fees'],
  ['svc_order_financials','commission_base'],['svc_order_financials','commission_rate'],['svc_order_financials','commission_amount'],
  ['svc_order_financials','provider_net'],['svc_order_financials','rule_id'],['svc_order_financials','rules_snapshot'],
  ['svc_order_financials','reason'],['svc_order_financials','created_by'],
  ['svc_commissions','base_amount'],['svc_commissions','rate'],['svc_commissions','amount'],['svc_commissions','status'],
  ['svc_order_money','order_id'],['svc_order_money','money_state'],['svc_order_money','method'],
  ['svc_refunds','amount'],['svc_refunds','status'],['svc_orders','area_id'],['svc_orders','is_test']
];
i int; t text; c text;
begin
  for i in 1 .. array_length(need,1) loop
    t := need[i][1]; c := need[i][2];
    if not exists (select 1 from information_schema.columns
                    where table_schema='public' and table_name=t and column_name=c) then
      raise exception '128: عمود ناقص %.% — التنفيذ متوقف، مفيش أي كتابة', t, c;
    end if;
  end loop;
  raise notice '128: فحص الأعمدة تمام.';
end $$;

-- ═══ أ) العقد المالي للطلبات القديمة ═══
do $$
declare r record; v_rule uuid; n int := 0; fid uuid;
begin
  select id into v_rule from public.svc_commission_rules where is_active limit 1;
  if v_rule is null then raise exception '128: مفيش قاعدة عمولة فعّالة — التنفيذ متوقف'; end if;
  for r in
    select o.id, o.code, coalesce(o.final_price, o.agreed_price) as price,
           c.id as commission_id, c.base_amount, c.rate, c.amount
      from public.svc_orders o
      left join lateral (select x.* from public.svc_commissions x where x.order_id = o.id order by x.created_at limit 1) c on true
     where o.status = 'completed'
       and coalesce(o.final_price, o.agreed_price) is not null
       and not exists (select 1 from public.svc_order_financials f where f.order_id = o.id)
     order by o.created_at
  loop
    insert into public.svc_order_financials(
      order_id, version, service_value, discount, travel_fee, materials, taxes, payment_fee, other_fees,
      commission_base, commission_rate, commission_amount, provider_net, rule_id, rules_snapshot, reason, created_by)
    values (
      r.id, 1, r.price, 0, 0, 0, 0, 0, 0,
      coalesce(r.base_amount, r.price),
      coalesce(r.rate, (public.svc_commission_calc(r.price)->>'rate')::numeric),
      coalesce(r.amount, (public.svc_commission_calc(r.price)->>'commission_amount')::numeric),
      coalesce(r.base_amount, r.price) - coalesce(r.amount, (public.svc_commission_calc(r.price)->>'commission_amount')::numeric),
      v_rule,
      jsonb_build_object('backfill', true, 'before_116', true,
                         'source', case when r.commission_id is null then 'active_rule_calc' else 'svc_commissions' end,
                         'historical_rate', r.rate, 'active_rule_id', v_rule,
                         'note', 'ترحيل تاريخي: الطلب اتعمل قبل 116'),
      'ترحيل تاريخي قبل 116', null)
    returning id into fid;
    perform public.svc_audit_write('financial_backfill','order', r.id::text, null,
      (select to_jsonb(x) from public.svc_order_financials x where x.id = fid), 'ترحيل تاريخي قبل 116');
    n := n + 1;
    raise notice '128: عقد مالي للطلب % (%) — قيمة %, عمولة %, صافي %',
      r.code, r.id, r.price,
      coalesce(r.amount, (public.svc_commission_calc(r.price)->>'commission_amount')::numeric),
      coalesce(r.base_amount, r.price) - coalesce(r.amount, (public.svc_commission_calc(r.price)->>'commission_amount')::numeric);
  end loop;
  raise notice '128: اتعمل % عقد مالي.', n;
end $$;

-- ═══ ب) حالة الفلوس = cash_due (مفيش دفع مسجّل) ═══
do $$
declare r record; n int := 0;
begin
  for r in
    select o.id, o.code from public.svc_orders o
     where o.status = 'completed'
       and coalesce(o.final_price, o.agreed_price) is not null
       and not exists (select 1 from public.svc_order_money m where m.order_id = o.id)
       and not exists (select 1 from public.svc_payment_transactions p
                        where p.order_id = o.id and p.status = 'succeeded' and not p.is_simulated)
  loop
    insert into public.svc_order_money(order_id, money_state, method, updated_by, updated_at)
    values (r.id, 'cash_due', 'cash', null, now());
    perform public.svc_audit_write('money_state_backfill','order', r.id::text, null,
      jsonb_build_object('money_state','cash_due','basis','مفيش صف دفع مسجّل'), 'ترحيل تاريخي قبل 116');
    n := n + 1;
    raise notice '128: حالة فلوس cash_due للطلب %', r.code;
  end loop;
  raise notice '128: اتعملت حالة فلوس لـ% طلب.', n;
end $$;

-- ═══ ج) حذف الاسترداد التجريبي الأكبر من المدفوع ═══
do $$
declare r record; n int := 0;
begin
  set local app.fin_test_cleanup = 'on';
  for r in
    select x.id, x.order_id, x.amount, o.is_test, o.code,
           (select coalesce(sum(p.amount),0) from public.svc_payment_transactions p
             where p.order_id = x.order_id and p.purpose='service' and p.status='succeeded' and not p.is_simulated) as paid_real
      from public.svc_refunds x join public.svc_orders o on o.id = x.order_id
     where x.amount > (select coalesce(sum(p.amount),0) from public.svc_payment_transactions p
                        where p.order_id = x.order_id and p.purpose='service' and p.status='succeeded' and not p.is_simulated)
  loop
    if not r.is_test then
      raise exception '128: الاسترداد % على طلب حقيقي (%) — مش هيتحذف، محتاج قرار محمد', r.id, r.code;
    end if;
    if r.paid_real <> 0 then
      raise exception '128: الاسترداد % عنده مدفوع % — مش هيتحذف', r.id, r.paid_real;
    end if;
    delete from public.svc_refunds where id = r.id;
    perform public.svc_audit_write('refund_test_cleanup','refund', r.id::text,
      jsonb_build_object('amount', r.amount, 'status','approved', 'order', r.code), null,
      'حذف بيانات تجريبية: استرداد معتمد بلا أي دفعة');
    n := n + 1;
    raise notice '128: اتحذف الاسترداد % (%) على الطلب %', r.id, r.amount, r.code;
  end loop;
  set local app.fin_test_cleanup = 'off';
  raise notice '128: اتحذف % استرداد تجريبي.', n;
end $$;

-- ═══ د) إعادة المطابقة: لازم صفر ═══
do $$
declare adm uuid; res jsonb; cnt int;
begin
  select a.user_id into adm from public.svc_admins a where a.level='super' limit 1;
  if adm is null then raise exception '128: مفيش أدمن عام — مش قادر أتحقق من المطابقة'; end if;
  perform set_config('request.jwt.claims', json_build_object('sub', adm::text,'role','authenticated')::text, true);
  res := public.svc_admin_reconcile();
  cnt := (res->>'count')::int;
  if cnt <> 0 then
    raise exception '128: المطابقة لسه فيها % شذوذ — الترانزاكشن بيتراجع. التفاصيل: %', cnt, (res->'issues')::text;
  end if;
  raise notice '128: المطابقة رجّعت صفر شذوذ.';
end $$;

-- ═══ التحقق النهائي (رسالة واحدة) ═══
do $$
begin
  raise notice '128: خلص — العقود المالية اتعملت، حالة الفلوس cash_due، الاسترداد التجريبي اتحذف، والمطابقة صفر.';
end $$;

commit;
