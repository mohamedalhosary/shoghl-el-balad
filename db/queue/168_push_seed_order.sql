-- 168 — seed order لإشعار طبيعي: طلب من العميل التجريبي موجّه للمزوّد التجريبي
-- كل حاجة على حسابات الاختبار. بيتنضف في 169.
do $$
declare
  v_client uuid;
  v_provider uuid;
  v_src public.svc_orders;
  v_new uuid;
  v_code text;
begin
  select user_id into v_client from public.svc_profiles where phone = '01100000106';
  select p.id into v_provider
    from public.svc_providers p
   where p.user_id = (select user_id from public.svc_profiles where phone = '01100000105');

  -- ناخد شكل آخر طلب للعميل عشان الحقول الإلزامية تبقى صح
  select * into v_src from public.svc_orders
   where resident_id = v_client order by created_at desc limit 1;

  v_code := 'TST-' || upper(substr(md5(random()::text), 1, 6));

  insert into public.svc_orders
    (code, resident_id, service_id, category_id, village_id, area_id,
     description, address_text, mode, status, estimate_max, answers, is_test,
     response_deadline, created_at, updated_at)
  values
    (v_code, v_client, v_src.service_id, v_src.category_id, v_src.village_id, v_src.area_id,
     'طلب اختبار إشعار — سباكة بسيطة', v_src.address_text, coalesce(v_src.mode,'fixed'), 'sent',
     coalesce(v_src.estimate_max, 300), coalesce(v_src.answers,'{}'::jsonb), true,
     now() + interval '2 days', now(), now())
  returning id into v_new;

  -- الترايجار svc_push_on_target بيحط صف في svc_push_outbox للمزوّد
  insert into public.svc_order_targets (order_id, provider_id, status, sent_at)
  values (v_new, v_provider, 'pending', now());

  raise notice 'seed order % → provider %', v_new, v_provider;
end $$;

select o.id::text as order_id, o.code, o.status, o.is_test,
       (select count(*)::text from public.svc_order_targets t where t.order_id = o.id) as targets,
       (select count(*)::text from public.svc_push_outbox b) as outbox_rows
  from public.svc_orders o
 where o.code like 'TST-%'
 order by o.created_at desc limit 3;
