-- 126_fix_refund_request_overload.sql — النسخة القديمة من svc_refund_request بقت تمرّ على الجديدة
--
-- المشكلة: على الحي فيه نسختين:
--   svc_refund_request(uuid, numeric, text)        ← القديمة، من غير مفتاح idempotency
--   svc_refund_request(uuid, numeric, text, text)  ← نسخة 118 (بمفتاح idempotency)
-- القديمة خطرها إنها بتعدّي مسار التحقق ومفيش عندها مفتاح، فممكن تعمل استرداد مكرر.
--
-- الحل: **مش حذف** (لأن ممكن كود بينادي ب٣ وسائط)، القديمة بقت غلاف رفيع:
--   بتمرّر الطلب والمبلغ والسبب للنسخة الرباعية بمفتاح تلقائي 'auto:<uuid>'.
-- يعني كل النداءات بقت على نفس المسار: تحقق المتاح + تحديث حالة الفلوس + صف بمفتاح.
-- المفتاح التلقائي **مش بيمنع تكرار مقصود** (استردادين شرعيين بنفس المبلغ مسموحين)؛
-- اللي عايز منع التكرار الحقيقي يبعت مفتاحه هو (النسخة الرباعية).
--
-- مش بيتمسح أي شيء. مفيش أي تغيير في توقيع ولا في رد النسخة الرباعية.

begin;

create or replace function public.svc_refund_request(p_order uuid, p_amount numeric, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $f$
begin
  -- غلاف توافق: كل المسار في النسخة الرباعية
  return public.svc_refund_request(p_order, p_amount, p_reason, 'auto:' || gen_random_uuid()::text);
end $f$;

revoke all on function public.svc_refund_request(uuid, numeric, text) from public, anon;
grant execute on function public.svc_refund_request(uuid, numeric, text) to authenticated;
revoke all on function public.svc_refund_request(uuid, numeric, text, text) from public, anon;
grant execute on function public.svc_refund_request(uuid, numeric, text, text) to authenticated;

-- ═══ مين بينادي svc_refund_request؟ (للمراجعة في اللوج) ═══
do $$
declare r record; n int := 0;
begin
  for r in
    select p.oid::regprocedure::text as sig
      from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
     where ns.nspname = 'public'
       and p.proname <> 'svc_refund_request'
       and p.prosrc ilike '%svc_refund_request%'
  loop
    n := n + 1;
    raise notice '126: بينادي svc_refund_request: %', r.sig;
  end loop;
  raise notice '126: عدد الدوال اللي بتناديها: % (كلها بقت على المسار الرباعي)', n;
end $$;

-- ═══ بلوك تحقق (بيبني فيكستشره بنفسه، وكله بيتراجع) ═══
do $$
declare
  admin uuid; prov uuid; prov_user uuid; res_user uuid; svc uuid; cat uuid; vil uuid; ar uuid;
  o uuid; r jsonb; r2 jsonb; k text; cnt int; ms text;
begin
  begin
    if to_regprocedure('public.svc_refund_request(uuid,numeric,text)') is null
       or to_regprocedure('public.svc_refund_request(uuid,numeric,text,text)') is null then
      raise exception 'التحقق فشل: واحدة من النسختين مش موجودة';
    end if;
    if (select prosrc from pg_proc where oid = 'public.svc_refund_request(uuid,numeric,text)'::regprocedure)
       not ilike '%svc_refund_request(p_order, p_amount, p_reason%' then
      raise exception 'التحقق فشل: النسخة التلاتية مش بتمرّر للرباعية';
    end if;

    select a.user_id into admin from public.svc_admins a where a.level='super' limit 1;
    select p.id, p.user_id into prov, prov_user from public.svc_providers p
     where p.verification_status='approved' and p.user_id is not null order by p.is_test desc, p.created_at limit 1;
    select pr.user_id into res_user from public.svc_profiles pr
     where pr.user_id <> coalesce(prov_user,'00000000-0000-0000-0000-000000000000'::uuid)
       and (admin is null or pr.user_id <> admin) order by pr.is_test, pr.created_at limit 1;
    select s.id, s.category_id into svc, cat from public.svc_services s
      join public.svc_categories c on c.id=s.category_id where s.is_active and c.status='active' order by s.name_ar limit 1;
    select v.id, v.area_id into vil, ar from public.svc_villages v
      join public.svc_areas a on a.id=v.area_id where v.is_active and a.is_open order by v.name_ar limit 1;
    if admin is null or prov is null or prov_user is null or res_user is null or svc is null or vil is null then
      raise exception 'BLOCKED — فيكستشر ناقص: admin=% provider=% provider_user=% resident=% service=% village=%',
        admin, prov, prov_user, res_user, svc, vil;
    end if;

    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('RF6'||substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'تحقق ١٢٦', 'direct', 'provider_done', 500, true) returning id into o;

    -- دفعة كاش حقيقية ٥٠٠ (المتاح للاسترداد)
    perform set_config('request.jwt.claims', json_build_object('sub', prov_user::text,'role','authenticated')::text, true);
    r := public.svc_payments_record_cash(o, 500, 'fix126:cash');
    if (r->>'payment_id') is null then raise exception 'الدفعة ماتسجلتش'; end if;

    -- ١) النسخة التلاتية: بتشتغل، وبتسجّل مفتاح تلقائي
    perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
    r := public.svc_refund_request(o, 200, 'استرداد ب٣ وسائط');
    if (r->>'refund_id') is null then raise exception 'النسخة التلاتية ماشتغلتش'; end if;
    select idempotency_key into k from public.svc_refunds where id = (r->>'refund_id')::uuid;
    if k is null or k not like 'auto:%' then raise exception 'مفيش مفتاح تلقائي (%)', k; end if;
    select money_state into ms from public.svc_order_money where order_id = o;
    if ms <> 'refund_pending' then raise exception 'حالة الفلوس % مش refund_pending', ms; end if;

    -- ٢) نداء تاني بنفس المبلغ: مسموح (مفتاح مختلف) — مفيش منع تكرار وهمي
    r2 := public.svc_refund_request(o, 200, 'استرداد تاني ب٣ وسائط');
    if (r2->>'duplicate')::boolean is true then raise exception 'الغلاف بيمنع تكرار شرعي'; end if;
    select count(*) into cnt from public.svc_refunds where order_id = o;
    if cnt <> 2 then raise exception 'عدد الاستردادات % مش ٢', cnt; end if;

    -- ٣) فوق المتاح مرفوض (نفس تحقق الرباعية): المتاح ١٠٠
    begin r := public.svc_refund_request(o, 150, 'زيادة'); raise exception 'التحقق فشل: قبل الزيادة';
    exception when others then
      if sqlerrm = 'التحقق فشل: قبل الزيادة' then raise; end if;
      if sqlerrm not like '%أكبر من المتاح%' then raise exception 'الرفض مش متوقع: %', sqlerrm; end if;
    end;

    -- ٤) الرباعية بمفتاح: المرة التانية duplicate ومفيش صف زيادة
    r := public.svc_refund_request(o, 100, 'بمفتاح', 'fix126:key');
    r2 := public.svc_refund_request(o, 100, 'بمفتاح', 'fix126:key');
    if (r2->>'duplicate')::boolean is not true then raise exception 'المفتاح مامنعش التكرار'; end if;
    select count(*) into cnt from public.svc_refunds where order_id = o;
    if cnt <> 3 then raise exception 'عدد الاستردادات % مش ٣', cnt; end if;

    raise notice '126: التحقق نجح — التلاتية بقت على المسار الرباعي بمفتاح تلقائي، والرباعية بتمنع التكرار.';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '126: خلص التحقق ورجّع كل بياناته.';
    else raise exception '126: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;
