-- 135_backfill_historical_collections.sql
--   المشكلة: الطلبات القديمة مسجّل عليها التحصيل على مستوى الطلب نفسه
--   (svc_orders.collected_amount / collection_method / collected_at / collected_by)
--   ومفيش لها صف في svc_collections — فمزامنة 133 (اللي بتشتغل من صفوف التحصيل) ماتلاقيش حاجة تحرّكها.
--
--   الملف ده بيعمل الصف الناقص من بيانات الطلب، وبعدها بيشغّل svc_money_sync_from_collections.
--   العلامة: reference = 'backfill_135' + proof_note صريح + صف في svc_audit لكل تحصيل.
--   الحالة 'approved' مش 'pending': دي فلوس اتقبضت فعلًا على طلب خلص، ومش عايزينها تملأ طابور المراجعة.
--   (الموافقة على التحصيل بتعمل إيصال/عمولة في دالة المراجعة — مش في trigger — فالإدخال هنا مابيعملش أي أثر مالي جديد.)
--
-- النتيجة جدول في آخر الملف.

begin;

create temp table if not exists _r135 (ord int, item text, result text, detail text);
delete from _r135;

-- ═══ ٠) فحص ═══
do $$
begin
  if to_regprocedure('public.svc_money_sync_from_collections(uuid)') is null then
    raise exception '135: svc_money_sync_from_collections مش موجودة — 133 مش منفّذ';
  end if;
  if not exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_orders' and column_name='collected_amount') then
    raise exception '135: svc_orders.collected_amount مش موجود';
  end if;
  insert into _r135 values (5,'٠) فحص','PASS','الدوال والأعمدة موجودة');
end $$;

-- ═══ ١) بناء صفوف التحصيل الناقصة + مزامنة الحالة ═══
do $$
declare
  r record; v_jid uuid; v_puser uuid; v_by uuid; v_method text; v_mid uuid;
  n_found int := 0; n_have int := 0; n_ins int := 0; n_sync int := 0;
  n_skip_job int := 0; n_skip_prov int := 0; n_skip_user int := 0; n_err int := 0;
  v_msg text; v_state text; v_before text; v_after text;
begin
  select coalesce(money_state,'—') into v_before
    from public.svc_order_money m join public.svc_orders o on o.id = m.order_id
   where o.code = 'SHB-1DDDA' limit 1;

  for r in
    select o.id, o.code, o.provider_id, o.is_test, o.collected_amount, o.collection_method,
           o.collected_at, o.collected_by
      from public.svc_orders o
     where coalesce(o.collected_amount, 0) > 0
     order by o.created_at
  loop
    n_found := n_found + 1;

    if exists (select 1 from public.svc_collections c where c.order_id = r.id) then
      n_have := n_have + 1;
      continue;
    end if;

    select j.id into v_jid from public.svc_jobs j where j.order_id = r.id limit 1;
    if v_jid is null then
      n_skip_job := n_skip_job + 1;
      begin
        perform public.svc_audit_write('collection_backfill_skipped','order', r.id::text, null, null,
          'مفيش صف job للطلب — ماقدرتش أبني تحصيل');
      exception when others then null; end;
      continue;
    end if;

    if r.provider_id is null then
      n_skip_prov := n_skip_prov + 1;
      continue;
    end if;

    select p.user_id into v_puser from public.svc_providers p where p.id = r.provider_id;
    v_by := coalesce(r.collected_by, v_puser);
    if v_by is null then
      n_skip_user := n_skip_user + 1;
      continue;
    end if;

    v_method := case when r.collection_method in ('cash','instapay','vodafone_cash','bank_transfer','wallet','other')
                     then r.collection_method else 'other' end;

    begin
      insert into public.svc_collections(job_id, order_id, provider_id, commission_id, amount, method, reference,
             proof_note, submitted_by, submitted_at, status, is_test)
      values (v_jid, r.id, r.provider_id,
              (select c.id from public.svc_commissions c where c.order_id = r.id order by c.created_at desc limit 1),
              r.collected_amount, v_method, 'backfill_135',
              'تحصيل تاريخي — اتعمل من بيانات الطلب (svc_orders.collected_amount) في 135',
              v_by, coalesce(r.collected_at, now()), 'approved', coalesce(r.is_test, false))
      returning id into v_mid;
      n_ins := n_ins + 1;
      begin
        perform public.svc_audit_write('collection_backfill','collection', v_mid::text, null,
          jsonb_build_object('order_id', r.id, 'order_code', r.code, 'amount', r.collected_amount, 'method', v_method),
          'تحصيل تاريخي اتعمل من بيانات الطلب في 135');
      exception when others then null; end;
    exception when others then
      n_err := n_err + 1; v_msg := sqlerrm;
      continue;
    end;

    begin
      v_state := public.svc_money_sync_from_collections(r.id);
      n_sync := n_sync + 1;
    exception when others then v_msg := sqlerrm; end;
  end loop;

  select coalesce(money_state,'—') into v_after
    from public.svc_order_money m join public.svc_orders o on o.id = m.order_id
   where o.code = 'SHB-1DDDA' limit 1;

  insert into _r135 values (10,'١) بناء التحصيل','PASS',
    'طلبات عليها collected_amount: ' || n_found || ' · كان عندها تحصيل أصلًا: ' || n_have
    || ' · اتبنى ' || n_ins || ' · اتمزامنت ' || n_sync
    || ' · اتخطّت (بلا job ' || n_skip_job || ' · بلا مزوّد ' || n_skip_prov || ' · بلا مسجّل ' || n_skip_user || ')'
    || ' · فشلت ' || n_err || case when v_msg is not null then ' (' || v_msg || ')' else '' end
    || ' · SHB-1DDDA: «' || coalesce(v_before,'مفيش صف') || '» ⟵ «' || coalesce(v_after,'مفيش صف') || '»');
exception when others then
  insert into _r135 values (10,'١) بناء التحصيل','FAIL', sqlerrm);
end $$;

-- ═══ ٢) تحقق: مفيش طلب متحصّل وحالته لسه none/cash_due مع وجود تحصيل سارٍ ═══
do $$
declare n int; v_dist text;
begin
  select count(*) into n
    from public.svc_orders o
    left join public.svc_order_money m on m.order_id = o.id
   where coalesce(o.collected_amount,0) > 0
     and coalesce(m.money_state,'none') in ('none','cash_due')
     and exists (select 1 from public.svc_collections c where c.order_id = o.id and c.status in ('pending','approved'));

  select string_agg(money_state || ': ' || cnt, ' · ' order by cnt desc) into v_dist
    from (select money_state, count(*) cnt from public.svc_order_money group by 1) t;

  if n = 0 then
    insert into _r135 values (20,'٢) تحقق','PASS','مفيش طلب متحصّل وحالته لسه none/cash_due · توزيع الحالات: ' || coalesce(v_dist,'—'));
  else
    insert into _r135 values (20,'٢) تحقق','FAIL', n || ' طلب لسه حالته none/cash_due رغم وجود تحصيل');
  end if;
end $$;

-- ═══ ٣) الحكم ═══
do $$
declare n_pass int; n_fail int; n_other int;
begin
  select count(*) filter (where result='PASS'),
         count(*) filter (where result='FAIL'),
         count(*) filter (where result not in ('PASS','FAIL'))
    into n_pass, n_fail, n_other from _r135;
  insert into _r135 values (90,'النتيجة', case when n_fail = 0 then 'PASS' else 'FAIL' end,
    'نجح ' || n_pass || ' · فشل ' || n_fail || ' · معلومة ' || n_other);
end $$;

commit;

select item as "البند", result as "النتيجة", detail as "التفصيل" from _r135 order by ord;
