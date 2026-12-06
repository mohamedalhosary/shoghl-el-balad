-- 132_refund_commission_tiebreak.sql
--   أ) تشخيص **قبل أي تعديل**: إعادة إنتاج سيناريو الاسترداد الجزئي ثم الكامل، وطبع الأرقام الفعلية
--      (العمولة الأصلية · كل صفوف التعديل · المستحقات · اللي رجع للمزوّد · صافي المنصة).
--   ب) الإصلاح: عمود `seq bigserial` على svc_commission_adjustments + قراءة «آخر تصحيح» بـ`seq desc`
--      بدل `created_at desc`. السبب: `created_at` افتراضيًا `now()` = وقت بداية الترانزاكشن،
--      فصفّين في نفس الترانزاكشن بياخدوا نفس القيمة بالظبط، و`limit 1` بيرجّع واحد عشوائي منهم.
--   ج) تحقق بعد الإصلاح: الاسترداد الكامل ⇒ آخر تصحيح = 0 وصافي المنصة = 0.
--   د) تحقق: استردادات جزئية متكررة مابتعدّيش العمولة الأصلية.
--
-- مفيش تغيير في توقيع أي دالة: الدالتين بتتبدّل نفس النص بـ`pg_get_functiondef` + `replace`
-- وبيرفض التنفيذ لو النص المتوقع مش موجود (يعني مفيش كتابة عمياء على دالة مش عارف شكلها).
-- النتيجة جدول في آخر الملف.

begin;

create temp table if not exists _r132 (ord int, item text, result text, detail text);
delete from _r132;

-- ═══ ٠) فحص الأعمدة ═══
do $$
declare v_missing text;
begin
  select string_agg(c, ', ') into v_missing
    from unnest(array['commission_id','old_amount','new_amount','reason','created_at']) c
   where not exists (select 1 from information_schema.columns
                      where table_schema='public' and table_name='svc_commission_adjustments' and column_name = c);
  if v_missing is not null then
    raise exception '132: أعمدة ناقصة في svc_commission_adjustments: %', v_missing;
  end if;
  insert into _r132 values (5,'٠) فحص','PASS','الأعمدة المطلوبة موجودة');
end $$;

-- ═══ أ) تشخيص قبل التعديل ═══
do $$
declare
  adm uuid; prov uuid; prov_user uuid; res_user uuid; svc uuid; cat uuid; vil uuid; ar uuid;
  o5 uuid; jid uuid; cid uuid; rf uuid; r jsonb; b0 numeric; b1 numeric;
  n_adj int; n_dist int; v_adj text; v_latest numeric; v_phys numeric; recv1 numeric; recv2 numeric;
  v_ms text; orig numeric; v_err text;
begin
  begin
    select a.user_id into adm from public.svc_admins a where a.level='super' limit 1;
    select p.id, p.user_id into prov, prov_user from public.svc_providers p
     where p.verification_status='approved' and p.user_id is not null order by p.is_test, p.created_at limit 1;
    select p.user_id into res_user from public.svc_profiles p
     where p.user_id <> prov_user and (adm is null or p.user_id <> adm) order by p.is_test, p.created_at limit 1;
    select s.id, s.category_id into svc, cat from public.svc_services s
      join public.svc_categories c on c.id = s.category_id
     where s.is_active and c.status = 'active' order by s.name_ar limit 1;
    select v.id, v.area_id into vil, ar from public.svc_villages v
      join public.svc_areas a on a.id = v.area_id
     where v.is_active and a.is_open order by v.name_ar limit 1;
    if adm is null or prov is null or prov_user is null or res_user is null or svc is null or vil is null then
      raise exception 'فيكستشر ناقص (admin/provider/resident/service/village)';
    end if;
    update public.svc_settings set payments_mode='simulation', wallet_enabled=true where id=1;

    select coalesce((select balance from public.svc_wallets where user_id = prov_user), 0) into b0;

    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('D132' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'تشخيص ١٣٢', 'direct', 'provider_done', 1000, true) returning id into o5;
    insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status)
    values ('D132J' || substr(replace(gen_random_uuid()::text,'-',''),1,8), o5, res_user, prov, svc, vil, 1000, 'completed')
    returning id into jid;
    insert into public.svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status)
    values (jid, o5, prov, 1000, 0.10, 100, 'collected') returning id into cid;
    select amount into orig from public.svc_commissions where id = cid;

    perform set_config('request.jwt.claims', json_build_object('sub', prov_user::text,'role','authenticated')::text, true);
    perform public.svc_payments_record_cash(o5, 1000, 'd132:cash');

    perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
    r := public.svc_refund_request(o5, 300, 'تشخيص جزئي', 'd132:rf1');
    rf := (r->>'refund_id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', adm::text,'role','authenticated')::text, true);
    perform public.svc_admin_refund_decide(rf, true, 'موافقة تشخيص');
    select amount into recv1 from public.svc_provider_receivables where refund_id = rf;

    perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
    r := public.svc_refund_request(o5, 700, 'تشخيص كامل', 'd132:rf2');
    rf := (r->>'refund_id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', adm::text,'role','authenticated')::text, true);
    perform public.svc_admin_refund_decide(rf, true, 'موافقة تشخيص');
    select amount into recv2 from public.svc_provider_receivables where refund_id = rf;

    select coalesce((select balance from public.svc_wallets where user_id = prov_user), 0) into b1;

    select count(*), count(distinct created_at),
           string_agg(old_amount || '→' || new_amount, ', ' order by ctid)
      into n_adj, n_dist, v_adj
      from public.svc_commission_adjustments where commission_id = cid;
    select new_amount into v_latest from public.svc_commission_adjustments
     where commission_id = cid order by created_at desc limit 1;
    select new_amount into v_phys from public.svc_commission_adjustments
     where commission_id = cid order by ctid desc limit 1;
    select money_state into v_ms from public.svc_order_money where order_id = o5;

    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then v_err := sqlerrm; end if;
  end;

  if v_err is not null then
    insert into _r132 values (10,'أ) تشخيص قبل التعديل','FAIL', v_err);
  else
    insert into _r132 values (10,'أ) تشخيص قبل التعديل','معلومة',
      'العمولة الأصلية ' || orig
      || ' · صفوف التعديل ' || n_adj || ' [' || coalesce(v_adj,'—') || ']'
      || ' · عدد قيم created_at المختلفة ' || n_dist
      || ' · «الأحدث بـcreated_at» رجّع ' || coalesce(v_latest::text,'—')
      || ' · «آخر صف فعليًا» ' || coalesce(v_phys::text,'—')
      || ' · مستحقات ' || coalesce(recv1::text,'—') || ' + ' || coalesce(recv2::text,'—')
      || ' · رجع للمزوّد ' || (b1 - b0) || ' · حالة الفلوس ' || coalesce(v_ms,'—'));
  end if;
end $$;

-- ═══ ب) الإصلاح: seq + قراءة «آخر تصحيح» بالـseq ═══
alter table public.svc_commission_adjustments add column if not exists seq bigserial;
create index if not exists svc_comm_adj_seq_idx on public.svc_commission_adjustments(commission_id, seq desc);

do $$
declare
  v_fn text; v_def text; v_n int := 0;
begin
  foreach v_fn in array array['svc_refund_commission_trg','svc_admin_reconcile'] loop
    select pg_get_functiondef(p.oid) into v_def
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = v_fn limit 1;
    if v_def is null then
      insert into _r132 values (20 + v_n,'ب) إصلاح: ' || v_fn,'FAIL','الدالة مش موجودة');
      v_n := v_n + 1;
      continue;
    end if;
    if position('a.seq desc' in v_def) > 0 then
      insert into _r132 values (20 + v_n,'ب) إصلاح: ' || v_fn,'PASS','متعالج أصلًا (بيقرا بالـseq)');
    elsif position('a.created_at desc limit 1' in v_def) = 0 then
      insert into _r132 values (20 + v_n,'ب) إصلاح: ' || v_fn,'FAIL','النص المتوقع مش موجود — مالمستش حاجة');
    else
      v_def := replace(v_def, 'a.created_at desc limit 1', 'a.seq desc limit 1');
      if position('a.seq desc' in v_def) = 0 then
        insert into _r132 values (20 + v_n,'ب) إصلاح: ' || v_fn,'FAIL','الاستبدال مانفعش');
      else
        execute v_def;
        insert into _r132 values (20 + v_n,'ب) إصلاح: ' || v_fn,'PASS','«آخر تصحيح» بقى بـseq desc');
      end if;
    end if;
    v_n := v_n + 1;
  end loop;
end $$;

-- ═══ ج) تحقق بعد الإصلاح: جزئي ٣٠٠ ثم كامل ٧٠٠ ═══
do $$
declare
  adm uuid; prov uuid; prov_user uuid; res_user uuid; svc uuid; cat uuid; vil uuid; ar uuid;
  o5 uuid; jid uuid; cid uuid; rf uuid; r jsonb; b0 numeric; b1 numeric;
  n_adj int; v_adj text; v_last numeric; recv1 numeric; recv2 numeric; v_ms text; v_err text;
  orig numeric;
begin
  begin
    select a.user_id into adm from public.svc_admins a where a.level='super' limit 1;
    select p.id, p.user_id into prov, prov_user from public.svc_providers p
     where p.verification_status='approved' and p.user_id is not null order by p.is_test, p.created_at limit 1;
    select p.user_id into res_user from public.svc_profiles p
     where p.user_id <> prov_user and (adm is null or p.user_id <> adm) order by p.is_test, p.created_at limit 1;
    select s.id, s.category_id into svc, cat from public.svc_services s
      join public.svc_categories c on c.id = s.category_id
     where s.is_active and c.status = 'active' order by s.name_ar limit 1;
    select v.id, v.area_id into vil, ar from public.svc_villages v
      join public.svc_areas a on a.id = v.area_id
     where v.is_active and a.is_open order by v.name_ar limit 1;

    update public.svc_settings set payments_mode='simulation', wallet_enabled=true where id=1;

    select coalesce((select balance from public.svc_wallets where user_id = prov_user), 0) into b0;

    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('T132' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'تحقق ١٣٢', 'direct', 'provider_done', 1000, true) returning id into o5;
    insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status)
    values ('T132J' || substr(replace(gen_random_uuid()::text,'-',''),1,8), o5, res_user, prov, svc, vil, 1000, 'completed')
    returning id into jid;
    insert into public.svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status)
    values (jid, o5, prov, 1000, 0.10, 100, 'collected') returning id into cid;
    select amount into orig from public.svc_commissions where id = cid;

    perform set_config('request.jwt.claims', json_build_object('sub', prov_user::text,'role','authenticated')::text, true);
    perform public.svc_payments_record_cash(o5, 1000, 't132:cash');

    perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
    r := public.svc_refund_request(o5, 300, 'جزئي ١٣٢', 't132:rf1');
    rf := (r->>'refund_id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', adm::text,'role','authenticated')::text, true);
    perform public.svc_admin_refund_decide(rf, true, 'موافقة');
    select amount into recv1 from public.svc_provider_receivables where refund_id = rf;
    if coalesce(recv1,-1) <> 270 then raise exception 'المستحق الجزئي % مش ٢٧٠', recv1; end if;

    perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
    r := public.svc_refund_request(o5, 700, 'باقي ١٣٢', 't132:rf2');
    rf := (r->>'refund_id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', adm::text,'role','authenticated')::text, true);
    perform public.svc_admin_refund_decide(rf, true, 'موافقة');
    select amount into recv2 from public.svc_provider_receivables where refund_id = rf;

    select coalesce((select balance from public.svc_wallets where user_id = prov_user), 0) into b1;

    select count(*), string_agg(old_amount || '→' || new_amount, ', ' order by seq)
      into n_adj, v_adj from public.svc_commission_adjustments where commission_id = cid;
    select new_amount into v_last from public.svc_commission_adjustments
     where commission_id = cid order by seq desc limit 1;
    select money_state into v_ms from public.svc_order_money where order_id = o5;

    if n_adj <> 2 then raise exception 'عدد صفوف التعديل % مش ٢', n_adj; end if;
    if v_last <> 0 then raise exception 'آخر تصحيح % مش صفر', v_last; end if;
    if (b1 - b0) <> orig then raise exception 'اللي رجع للمزوّد % مش % (صافي المنصة مش صفر)', (b1 - b0), orig; end if;
    if coalesce(recv2,-1) <> 630 then raise exception 'المستحق على الشريحة التانية % مش ٦٣٠', recv2; end if;
    if v_ms <> 'refunded' then raise exception 'حالة الفلوس % مش refunded', v_ms; end if;

    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then v_err := sqlerrm; end if;
  end;

  if v_err is null then
    insert into _r132 values (30,'ج) استرداد كامل بعد الإصلاح','PASS',
      'تعديلات [' || coalesce(v_adj,'—') || '] · آخر تصحيح 0 · رجع للمزوّد ' || (b1 - b0)
      || ' = العمولة الأصلية · مستحقات 270 + 630 · الحالة refunded');
  else
    insert into _r132 values (30,'ج) استرداد كامل بعد الإصلاح','FAIL', v_err);
  end if;
end $$;

-- ═══ د) استردادات جزئية متكررة (٣ × ٢٠٠) ═══
do $$
declare
  adm uuid; prov uuid; prov_user uuid; res_user uuid; svc uuid; cat uuid; vil uuid; ar uuid;
  o5 uuid; jid uuid; cid uuid; rf uuid; r jsonb; b0 numeric; b1 numeric;
  v_adj text; v_last numeric; v_max numeric; recv numeric; v_err text; orig numeric;
begin
  begin
    select a.user_id into adm from public.svc_admins a where a.level='super' limit 1;
    select p.id, p.user_id into prov, prov_user from public.svc_providers p
     where p.verification_status='approved' and p.user_id is not null order by p.is_test, p.created_at limit 1;
    select p.user_id into res_user from public.svc_profiles p
     where p.user_id <> prov_user and (adm is null or p.user_id <> adm) order by p.is_test, p.created_at limit 1;
    select s.id, s.category_id into svc, cat from public.svc_services s
      join public.svc_categories c on c.id = s.category_id
     where s.is_active and c.status = 'active' order by s.name_ar limit 1;
    select v.id, v.area_id into vil, ar from public.svc_villages v
      join public.svc_areas a on a.id = v.area_id
     where v.is_active and a.is_open order by v.name_ar limit 1;

    update public.svc_settings set payments_mode='simulation', wallet_enabled=true where id=1;

    select coalesce((select balance from public.svc_wallets where user_id = prov_user), 0) into b0;

    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('P132' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'جزئي متكرر ١٣٢', 'direct', 'provider_done', 1000, true) returning id into o5;
    insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status)
    values ('P132J' || substr(replace(gen_random_uuid()::text,'-',''),1,8), o5, res_user, prov, svc, vil, 1000, 'completed')
    returning id into jid;
    insert into public.svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status)
    values (jid, o5, prov, 1000, 0.10, 100, 'collected') returning id into cid;
    select amount into orig from public.svc_commissions where id = cid;

    perform set_config('request.jwt.claims', json_build_object('sub', prov_user::text,'role','authenticated')::text, true);
    perform public.svc_payments_record_cash(o5, 1000, 'p132:cash');

    for i in 1..3 loop
      perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
      r := public.svc_refund_request(o5, 200, 'جزئي متكرر ' || i, 'p132:rf' || i);
      rf := (r->>'refund_id')::uuid;
      perform set_config('request.jwt.claims', json_build_object('sub', adm::text,'role','authenticated')::text, true);
      perform public.svc_admin_refund_decide(rf, true, 'موافقة');
    end loop;

    select coalesce((select balance from public.svc_wallets where user_id = prov_user), 0) into b1;

    select string_agg(old_amount || '→' || new_amount, ', ' order by seq) into v_adj
      from public.svc_commission_adjustments where commission_id = cid;
    select new_amount into v_last from public.svc_commission_adjustments
     where commission_id = cid order by seq desc limit 1;
    select coalesce(max(new_amount),0) into v_max from public.svc_commission_adjustments where commission_id = cid;
    select coalesce(sum(amount),0) into recv from public.svc_provider_receivables where order_id = o5;

    if v_last <> 40 then raise exception 'آخر تصحيح % مش ٤٠', v_last; end if;
    if v_max > orig then raise exception 'تصحيح % أكبر من العمولة الأصلية %', v_max, orig; end if;
    if (b1 - b0) <> 60 then raise exception 'اللي رجع للمزوّد % مش ٦٠', (b1 - b0); end if;
    if recv <> 540 then raise exception 'إجمالي المستحقات % مش ٥٤٠', recv; end if;

    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then v_err := sqlerrm; end if;
  end;

  if v_err is null then
    insert into _r132 values (40,'د) جزئي متكرر ٣×٢٠٠','PASS',
      'تعديلات [' || coalesce(v_adj,'—') || '] · مفيش تصحيح أكبر من الأصل · رجع للمزوّد ' || (b1 - b0) || ' · مستحقات ' || recv);
  else
    insert into _r132 values (40,'د) جزئي متكرر ٣×٢٠٠','FAIL', v_err);
  end if;
end $$;

-- ═══ هـ) الحكم ═══
do $$
declare n_pass int; n_fail int; n_other int;
begin
  select count(*) filter (where result='PASS'),
         count(*) filter (where result='FAIL'),
         count(*) filter (where result not in ('PASS','FAIL'))
    into n_pass, n_fail, n_other from _r132;
  insert into _r132 values (90,'النتيجة', case when n_fail = 0 then 'PASS' else 'FAIL' end,
    'نجح ' || n_pass || ' · فشل ' || n_fail || ' · معلومة ' || n_other);
end $$;

commit;

select item as "البند", result as "النتيجة", detail as "التفصيل" from _r132 order by ord;
