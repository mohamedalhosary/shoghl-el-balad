-- 130_repair_dead_orders.sql
--   أ) إصلاح كل طلب area_id بتاعه NULL: المكان من بروفايل العميل (ولوج لو البروفايل بلا مكان).
--   ب) إعادة توزيع الطلبات المفتوحة اللي مالهاش أي مزوّد مستهدف (غير is_test) بالقاعدة الجديدة.
--   ج) بلوك تحقق مستقل: طلب بقرية فيها مزوّد مطابق + طلب بقرية بلا مزوّد (لازم يترفض قبل الإنشاء).
--
-- مفيش أي create or replace لدوال v2 — هي شغالة على الحي. الملف بيستخدم
-- svc_profile_place و svc_candidate_providers اللي اتعملوا في 129 v2.
-- سبب إن v2 ماصلّحش الطلبات: شرطه كان «مفيش صفوف targets»، والثمانية عندهم صف target قديم.
-- الشرط هنا بقى: area_id is null (للمكان) + مفيش targets (للتوزيع).

begin;

-- ═══ ٠) فحص سريع ═══
do $$
begin
  if to_regprocedure('public.svc_profile_place(uuid)') is null then
    raise exception '130: svc_profile_place مش موجودة — 129 v2 مش منفّذ';
  end if;
  if to_regprocedure('public.svc_candidate_providers(uuid,uuid,uuid,integer)') is null then
    raise exception '130: svc_candidate_providers مش موجودة — 129 v2 مش منفّذ';
  end if;
  if not exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_orders' and column_name='area_id') then
    raise exception '130: svc_orders.area_id مش موجود';
  end if;
end $$;

-- ═══ أ) المكان لكل طلب area_id = NULL ═══
do $$
declare r record; n_fix int := 0; n_left int := 0;
begin
  for r in
    select o.id, o.code, o.status, o.is_test,
           (public.svc_profile_place(o.resident_id)->>'village_id')::uuid as p_village,
           (public.svc_profile_place(o.resident_id)->>'area_id')::uuid as p_area
      from public.svc_orders o
     where o.area_id is null
     order by o.created_at
  loop
    if r.p_area is null then
      n_left := n_left + 1;
      raise notice '130: الطلب % (%) — بروفايل العميل مافيهوش مكان، سايبه', r.code, r.id;
      perform public.svc_audit_write('order_place_missing','order', r.id::text, null, null,
        'بروفايل العميل مافيهوش مكان — محتاج تدخّل');
      continue;
    end if;
    update public.svc_orders
       set area_id = r.p_area, village_id = coalesce(village_id, r.p_village), updated_at = now()
     where id = r.id;
    perform public.svc_audit_write('order_place_backfill','order', r.id::text,
      jsonb_build_object('area_id', null),
      jsonb_build_object('area_id', r.p_area, 'village_id', r.p_village),
      'إصلاح مكان ناقص بعد 129');
    n_fix := n_fix + 1;
    raise notice '130: مكان للطلب % (%) — مركز %', r.code, r.id, r.p_area;
  end loop;
  raise notice '130: اتعمّل مكان لـ% طلب · % بلا مكان في البروفايل', n_fix, n_left;
end $$;

-- ═══ ب) توزيع الطلبات المفتوحة بلا أي مزوّد (غير is_test) ═══
do $$
declare r record; cand uuid[]; t uuid; n_dist int := 0; n_none int := 0; n_test int := 0;
begin
  for r in
    select o.id, o.code, o.service_id, o.is_test, o.area_id, o.village_id
      from public.svc_orders o
     where o.status in ('sent','quoted')
       and o.provider_id is null
       and not exists (select 1 from public.svc_order_targets t2 where t2.order_id = o.id)
     order by o.created_at
  loop
    if r.is_test then
      n_test := n_test + 1;
      raise notice '130: الطلب % (%) تجريبي — مفيش توزيع', r.code, r.id;
      continue;
    end if;
    if r.area_id is null then
      n_none := n_none + 1;
      raise notice '130: الطلب % (%) لسه بلا مكان — مفيش توزيع', r.code, r.id;
      continue;
    end if;
    cand := public.svc_candidate_providers(r.service_id, r.village_id, r.area_id,
              coalesce((select max_quote_targets from public.svc_settings where id = 1), 3));
    if coalesce(array_length(cand,1),0) = 0 then
      n_none := n_none + 1;
      perform public.svc_audit_write('order_no_candidates','order', r.id::text, null, null,
        'مفيش مزوّد مطابق للخدمة والمكان');
      raise notice '130: الطلب % (%) — مفيش مزوّد مطابق، سايبه بلا توزيع', r.code, r.id;
    else
      foreach t in array cand loop
        insert into public.svc_order_targets(order_id, provider_id) values (r.id, t) on conflict do nothing;
      end loop;
      n_dist := n_dist + 1;
      raise notice '130: الطلب % (%) اتوزّع على % مزوّد', r.code, r.id, array_length(cand,1);
    end if;
  end loop;
  raise notice '130: توزيع لـ% · بلا مرشّح % · تجريبي %', n_dist, n_none, n_test;
end $$;

-- ═══ ج) بلوك تحقق (كله بيتراجع) ═══
do $$
declare
  v_res uuid; v_svc uuid; v_vil uuid; v_aid uuid; v_empty_vil uuid;
  adm uuid; r jsonb; err text; oid uuid; got_area uuid; n int; n_before int; n_after int;
begin
  begin
    select a.user_id into adm from public.svc_admins a where a.level='super' limit 1;

    -- الخدمة
    select s.id into v_svc from public.svc_services s join public.svc_categories c on c.id=s.category_id
     where s.is_active and c.status='active' order by s.name_ar limit 1;

    -- العميل المطلوب (01100000106) وإلا أي عميل عنده قرية
    select p.user_id into v_res from public.svc_profiles p where p.phone = '01100000106' limit 1;
    if v_res is null then
      select p.user_id into v_res from public.svc_profiles p
       where p.village_id is not null and (adm is null or p.user_id <> adm)
       order by p.is_test, p.created_at limit 1;
      raise notice '130: العميل 01100000106 مش موجود — استخدمت عميل تاني للتحقق';
    end if;

    -- قرية «عرب درويش» وإلا أول قرية فيها مزوّد مطابق
    select v.id, v.area_id into v_vil, v_aid from public.svc_villages v
     where v.name_ar like '%عرب درويش%' limit 1;
    if v_vil is null or coalesce(array_length(public.svc_candidate_providers(v_svc, v_vil, v_aid, 3),1),0) = 0 then
      select v.id, v.area_id into v_vil, v_aid from public.svc_villages v
        join public.svc_areas a on a.id = v.area_id
       where v.is_active and a.is_open
         and coalesce(array_length(public.svc_candidate_providers(v_svc, v.id, v.area_id, 3),1),0) > 0
       order by v.name_ar limit 1;
      raise notice '130: عرب درويش مش فيها مرشّح للخدمة دي — استخدمت قرية تانية للتحقق';
    end if;

    if v_svc is null or v_vil is null or v_res is null then
      raise exception 'التحقق متعذّر: خدمة=% قرية=% عميل=%', v_svc, v_vil, v_res;
    end if;

    perform set_config('request.jwt.claims', json_build_object('sub', v_res::text,'role','authenticated')::text, true);
    r := public.svc_create_order(v_svc, 'تحقق ١٣٠ أ', v_vil, null, null, null, null, '{}'::uuid[], null, 'quotes');
    oid := (r->>'id')::uuid;
    if oid is null then raise exception 'الطلب ماتعملش'; end if;
    select area_id into got_area from public.svc_orders where id = oid;
    if got_area is distinct from v_aid then raise exception 'المركز % بدل %', got_area, v_aid; end if;
    select count(*) into n from public.svc_order_targets where order_id = oid;
    if n = 0 then raise exception 'مفيش أي مزوّد مستهدف'; end if;
    if n > (select max_quote_targets from public.svc_settings where id = 1) then
      raise exception 'عدد المستهدفين % أكبر من الحد', n; end if;
    raise notice '130: طلب على قرية % → مركز صح و% مزوّد مستهدف', v_vil, n;

    -- قرية بلا أي مزوّد مطابق: لازم يترفض **قبل** الإنشاء
    select v.id into v_empty_vil from public.svc_villages v join public.svc_areas a on a.id=v.area_id
     where v.is_active and a.is_open
       and coalesce(array_length(public.svc_candidate_providers(v_svc, v.id, v.area_id, 3),1),0) = 0
     limit 1;
    if v_empty_vil is null then
      raise notice '130: مفيش قرية بلا مرشّح — فحص الرفض متخطّى';
    else
      select count(*) into n_before from public.svc_orders where description = 'تحقق ١٣٠ رفض';
      begin
        r := public.svc_create_order(v_svc, 'تحقق ١٣٠ رفض', v_empty_vil, null, null, null, null, '{}'::uuid[], null, 'quotes');
        err := 'NO_ERROR';
      exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'طلب من غير مزوّدين اتعمل!'; end if;
      if err not like '%مفيش مزوّدين%' then raise exception 'الرفض مش متوقع: %', err; end if;
      select count(*) into n_after from public.svc_orders where description = 'تحقق ١٣٠ رفض';
      if n_after <> n_before then raise exception 'الطلب اتعمل رغم الرفض (% صف)', n_after - n_before; end if;
      raise notice '130: الرفض حصل قبل الإنشاء — مفيش صف اتكتب';
    end if;

    -- كل الطلبات المفتوحة بقى عندها مكان؟
    select count(*) into n from public.svc_orders where area_id is null;
    raise notice '130: طلبات لسه بلا مكان بعد الإصلاح: %', n;

    raise notice '130: التحقق نجح.';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '130: خلص التحقق ورجّع كل بياناته.';
    else raise exception '130: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;
