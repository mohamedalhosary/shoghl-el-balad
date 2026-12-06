-- 130v2_repair_dead_orders.sql
--   أ) إصلاح كل طلب area_id بتاعه NULL: المكان من بروفايل العميل (ولوج لو البروفايل بلا مكان).
--   ب) إعادة توزيع الطلبات المفتوحة اللي مالهاش أي مزوّد مستهدف (غير is_test) بالقاعدة الجديدة.
--   ج) بلوك تحقق **بيختار الخدمة من عند مزوّد معتمد** مش أول خدمة في الكتالوج،
--      ولو مفيش ولا قرية فيها مرشّح بيسجّل SKIP بدل ما يوقف الملف كله.
--   د) تنظيف خدمة «--» (ac965dff): تمسح لو مالهاش طلبات ولا مزوّدين، وإلا تتعطّل واسمها يتصلّح.
--   هـ) تقرير الكتالوج: كل خدمة اسمها فاضي/رمز/مكرّر (قراءة بس، مفيش حذف).
--
-- مفيش أي create or replace لدوال 129 v2 — هي شغالة على الحي.
-- النتيجة بتطلع **جدول** في آخر الملف (الأمر الأخير)، لأن محرر SQL بيعرض نتيجته بس.
-- التعطيل بيحصل دايمًا، والحذف بس هو اللي بيتوقف لو فيه FAIL قبل بلوك التنظيف.

begin;

create temp table if not exists _r130 (ord int, step text, result text, detail text);
delete from _r130;

-- ═══ ٠) فحص وجود الدوال ═══
do $$
begin
  if to_regprocedure('public.svc_profile_place(uuid)') is null then
    insert into _r130 values (10,'٠) فحص','FAIL','svc_profile_place مش موجودة — 129 v2 مش منفّذ');
  elsif to_regprocedure('public.svc_candidate_providers(uuid,uuid,uuid,integer)') is null then
    insert into _r130 values (10,'٠) فحص','FAIL','svc_candidate_providers مش موجودة — 129 v2 مش منفّذ');
  else
    insert into _r130 values (10,'٠) فحص','PASS','الدوال المطلوبة موجودة');
  end if;
end $$;

-- ═══ أ) المكان لكل طلب area_id = NULL ═══
do $$
declare r record; n_fix int := 0; n_left int := 0; n_all int := 0; v_msg text;
begin
  select count(*) into n_all from public.svc_orders where area_id is null;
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
      begin
        perform public.svc_audit_write('order_place_missing','order', r.id::text, null::jsonb, null::jsonb,
          'بروفايل العميل مافيهوش مكان — محتاج تدخّل');
      exception when others then v_msg := sqlerrm; end;
      continue;
    end if;
    update public.svc_orders
       set area_id = r.p_area, village_id = coalesce(village_id, r.p_village), updated_at = now()
     where id = r.id;
    begin
      perform public.svc_audit_write('order_place_backfill','order', r.id::text,
        jsonb_build_object('area_id', null),
        jsonb_build_object('area_id', r.p_area, 'village_id', r.p_village),
        'إصلاح مكان ناقص بعد 129');
    exception when others then v_msg := sqlerrm; end;
    n_fix := n_fix + 1;
  end loop;
  insert into _r130 values (20,'أ) المكان','PASS',
    'كان فيه ' || n_all || ' طلب بلا مركز · اتصلّح ' || n_fix || ' · بروفايله بلا مكان ' || n_left
    || case when v_msg is not null then ' · تنبيه اللوج: ' || v_msg else '' end);
exception when others then
  insert into _r130 values (20,'أ) المكان','FAIL', sqlerrm);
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
      continue;
    end if;
    if r.area_id is null then
      n_none := n_none + 1;
      continue;
    end if;
    cand := public.svc_candidate_providers(r.service_id, r.village_id, r.area_id,
              coalesce((select max_quote_targets from public.svc_settings where id = 1), 3));
    if coalesce(array_length(cand,1),0) = 0 then
      n_none := n_none + 1;
      begin
        perform public.svc_audit_write('order_no_candidates','order', r.id::text, null::jsonb, null::jsonb,
          'مفيش مزوّد مطابق للخدمة والمكان');
      exception when others then null; end;
    else
      foreach t in array cand loop
        insert into public.svc_order_targets(order_id, provider_id) values (r.id, t) on conflict do nothing;
      end loop;
      n_dist := n_dist + 1;
    end if;
  end loop;
  insert into _r130 values (30,'ب) التوزيع','PASS',
    'اتوزّع ' || n_dist || ' طلب · بلا مرشّح ' || n_none || ' · تجريبي (مش بيتوزّع) ' || n_test);
exception when others then
  insert into _r130 values (30,'ب) التوزيع','FAIL', sqlerrm);
end $$;

-- ═══ ج) تحقق: المكان والتوزيع والرفض — كله بيتراجع في الآخر ═══
do $$
declare
  v_svc uuid; v_vil uuid; v_aid uuid; v_res uuid; v_empty uuid;
  adm uuid; r jsonb; err text; oid uuid; got_area uuid; n int; n_before int; n_after int;
  v_why text := '';
  v_cands int := 0; v_vname text; v_try record;
  v_stage int := 40;
  v_ok40 boolean := false; v_d40 text;
  v_ok50 boolean := false; v_r50 text := 'PASS'; v_d50 text;
begin
  begin
    select a.user_id into adm from public.svc_admins a where a.level = 'super' limit 1;

    -- الخدمة: من عند مزوّد معتمد فعلًا (مش أول خدمة في الكتالوج).
    -- الكهرباء المنزلية 37bda686 (خدمة المزوّد 01100000105) بتيجي الأول، وبعدها أي خدمة
    -- لمزوّد معتمد، وبنجرّب كل واحدة لحد ما نلاقي قرية فيها مرشّح.
    for v_try in
      select ps.service_id as sid
        from public.svc_provider_services ps
        join public.svc_providers p on p.id = ps.provider_id
       where p.verification_status = 'approved' and ps.is_active
       order by (ps.service_id::text like '37bda686%') desc, ps.service_id::text
       limit 3
    loop
      v_svc := v_try.sid;
      v_vil := null;

      -- عرب درويش الأول
      select v.id, v.area_id into v_vil, v_aid
        from public.svc_villages v where v.name_ar like '%عرب درويش%' limit 1;
      if v_vil is not null then
        v_cands := coalesce(array_length(public.svc_candidate_providers(v_svc, v_vil, v_aid, 3),1),0);
        if v_cands = 0 then v_vil := null; end if;
      end if;

      -- وإلا أول قرية فيها مرشّح للخدمة دي
      if v_vil is null then
        select v.id, v.area_id into v_vil, v_aid
          from public.svc_villages v join public.svc_areas a on a.id = v.area_id
         where v.is_active and a.is_open
           and coalesce(array_length(public.svc_candidate_providers(v_svc, v.id, v.area_id, 3),1),0) > 0
         order by v.name_ar limit 1;
      end if;

      exit when v_vil is not null;
    end loop;

    if v_vil is null then
      raise exception 'مفيش أي خدمة عند مزوّد معتمد ليها قرية فيها مرشّح — التوزيع مش شغال خالص';
    end if;
    select v.name_ar into v_vname from public.svc_villages v where v.id = v_vil;

    -- العميل: 01100000106، وإلا أي عميل عنده مكان
    select p.user_id into v_res from public.svc_profiles p where p.phone = '01100000106' limit 1;
    if v_res is null then
      select p.user_id into v_res from public.svc_profiles p
       where p.village_id is not null and (adm is null or p.user_id <> adm)
       order by p.is_test, p.created_at limit 1;
    end if;
    if v_res is null then raise exception 'مفيش عميل صالح للتحقق'; end if;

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

    v_ok40 := true;
    v_d40 := 'خدمة ' || v_svc || ' · قرية «' || coalesce(v_vname, v_vil::text) || '» → المركز صح و' || n || ' مزوّد مستهدف';
    v_stage := 50;

    -- قرية بلا أي مزوّد مطابق: لازم يترفض **قبل** الإنشاء
    select v.id into v_empty
      from public.svc_villages v join public.svc_areas a on a.id = v.area_id
     where v.is_active and a.is_open
       and coalesce(array_length(public.svc_candidate_providers(v_svc, v.id, v.area_id, 3),1),0) = 0
     limit 1;
    if v_empty is null then
      v_r50 := 'SKIP';
      v_d50 := 'مفيش قرية بلا مرشّح للخدمة دي';
    else
      select count(*) into n_before from public.svc_orders where description = 'تحقق ١٣٠ رفض';
      begin
        r := public.svc_create_order(v_svc, 'تحقق ١٣٠ رفض', v_empty, null, null, null, null, '{}'::uuid[], null, 'quotes');
        err := 'NO_ERROR';
      exception when others then err := sqlerrm; end;
      if err = 'NO_ERROR' then raise exception 'طلب من غير مزوّدين اتعمل!'; end if;
      if err not like '%مفيش مزوّدين%' then raise exception 'الرفض مش متوقع: %', err; end if;
      select count(*) into n_after from public.svc_orders where description = 'تحقق ١٣٠ رفض';
      if n_after <> n_before then raise exception 'الطلب اتعمل رغم الرفض (% صف)', n_after - n_before; end if;
      v_ok50 := true;
      v_d50 := 'الرفض حصل قبل الإنشاء — مفيش صف اتكتب';
    end if;

    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then
      insert into _r130 values (v_stage,
        case when v_stage = 40 then 'ج) تحقق: مكان + توزيع' else 'ج) تحقق: الرفض' end,
        'FAIL', sqlerrm);
      v_ok50 := false;
    end if;
  end;

  -- التسجيل بره الترانزاكشن الفرعي (اللي بيتراجع مع __OK__)
  if v_ok40 then
    insert into _r130 values (40,'ج) تحقق: مكان + توزيع','PASS', v_d40);
  end if;
  if v_ok50 or v_r50 = 'SKIP' then
    insert into _r130 values (50,'ج) تحقق: الرفض', v_r50, v_d50);
  end if;
end $$;

-- ═══ د) تنظيف خدمة «--» (ac965dff) ═══
-- لو فيه FAIL قبل البلوك ده: بنعطّلها بس ومش بنمسح (الحذف هو الخطوة اللي مش راجعة).
do $$
declare
  v_junk uuid := 'ac965dff-727f-44ca-8c68-ad3ec6b51416';
  v_name text; n_ord int := 0; n_ps int := 0; v_deleted boolean := false; v_fk text;
  v_no_delete boolean;
  v_new text := 'خدمة غير معروفة — تحتاج تسمية';
begin
  v_no_delete := exists (select 1 from _r130 where result = 'FAIL');
  select name_ar into v_name from public.svc_services where id = v_junk;
  if not found then
    insert into _r130 values (60,'د) تنظيف الخدمة «--»','SKIP','الخدمة ac965dff مش موجودة');
  else
    select count(*) into n_ord from public.svc_orders where service_id = v_junk;
    begin
      select count(*) into n_ps from public.svc_provider_services where service_id = v_junk;
    exception when others then n_ps := -1; end;

    if n_ord = 0 and n_ps = 0 and not v_no_delete then
      begin
        delete from public.svc_services where id = v_junk;
        v_deleted := true;
      exception when others then v_fk := sqlerrm; end;
    end if;

    if v_deleted then
      insert into _r130 values (60,'د) تنظيف الخدمة «--»','PASS',
        'اتمسحت «' || v_name || '» — مكنش ليها طلبات ولا مزوّدين');
    else
      update public.svc_services set is_active = false, name_ar = v_new where id = v_junk;
      insert into _r130 values (60,'د) تنظيف الخدمة «--»','PASS',
        'اتعطّلت واسمها بقى «' || v_new || '» · طلبات: ' || n_ord || ' · ربط مزوّدين: ' || n_ps
        || case when v_no_delete then ' · الحذف متوقف لأن فيه FAIL قبله' else '' end
        || case when v_fk is not null then ' · الحذف اتمنع: ' || v_fk else '' end);
    end if;
  end if;
exception when others then
  insert into _r130 values (60,'د) تنظيف الخدمة «--»','FAIL', sqlerrm);
end $$;

-- ═══ هـ) تقرير الكتالوج (قراءة بس) ═══
do $$
declare n_sym int := 0; n_dup int := 0; v_sym text; v_dup text; n_all int := 0;
begin
  select count(*) into n_all from public.svc_services;

  select count(*) into n_sym from public.svc_services s
   where s.name_ar is null
      or btrim(s.name_ar) = ''
      or btrim(s.name_ar) ~ '^[-–—_*.+=/\\|:;,()\[\]{}''"؟!، ]+$';
  select string_agg('«' || coalesce(nullif(btrim(s.name_ar),''),'(فاضي)') || '» ' || s.id, ' · ') into v_sym
    from (select s2.id, s2.name_ar from public.svc_services s2
           where s2.name_ar is null or btrim(s2.name_ar) = ''
              or btrim(s2.name_ar) ~ '^[-–—_*.+=/\\|:;,()\[\]{}''"؟!، ]+$'
           order by s2.name_ar nulls first limit 15) s;

  select count(*) into n_dup from (select btrim(name_ar) n from public.svc_services
                                    where name_ar is not null and btrim(name_ar) <> ''
                                    group by 1 having count(*) > 1) d;
  select string_agg('«' || n || '» ×' || c, ' · ') into v_dup
    from (select btrim(name_ar) n, count(*) c from public.svc_services
           where name_ar is not null and btrim(name_ar) <> ''
           group by 1 having count(*) > 1 order by count(*) desc, 1 limit 10) d;

  if n_sym = 0 and n_dup = 0 then
    insert into _r130 values (70,'هـ) الكتالوج','PASS','من ' || n_all || ' خدمة: مفيش اسم رمز ومفيش تكرار');
  else
    insert into _r130 values (70,'هـ) الكتالوج','FAIL',
      'اسم رمز/فاضي: ' || n_sym || coalesce(' → ' || v_sym, '')
      || ' · أسماء مكرّرة: ' || n_dup || coalesce(' → ' || v_dup, ''));
  end if;
exception when others then
  insert into _r130 values (70,'هـ) الكتالوج','FAIL', sqlerrm);
end $$;

-- ═══ و) الحكم ═══
do $$
declare n_pass int; n_fail int; n_other int;
begin
  select count(*) filter (where result='PASS'),
         count(*) filter (where result='FAIL'),
         count(*) filter (where result not in ('PASS','FAIL'))
    into n_pass, n_fail, n_other
    from _r130;
  insert into _r130 values (80,'النتيجة', case when n_fail = 0 then 'PASS' else 'FAIL' end,
    'نجح ' || n_pass || ' · فشل ' || n_fail || ' · متخطّى/متروك ' || n_other);
end $$;

commit;

select step as "البند", result as "النتيجة", detail as "التفصيل"
  from _r130 order by ord;
