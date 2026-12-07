-- 195b: نفس ملف 195 بالحرف، باستثناء سطر واحد.
-- العيب في 195 كما وصل: الاستعلام (44) بيقرا c.status جوه select الـFROM بتاعه x
--   ERROR: 42P01: missing FROM-clause entry for table "c"
--   عند: do block line 68 (insert into _r values (44, ...))
-- التصحيح: c.status → x.status. مفيش أي تغيير تاني.
-- =====================================================================
-- 195_cancelled_commission_and_coverage.sql
--
--   (١) svc_provider_detail — إضافة مفاتيح نطاق العمل (القرى) بدون أي تغيير
--       في التوقيع أو المفاتيح الموجودة.
--   (٢) svc_job_settle — ممنوع يعمل/يحدّث عمولة على شغلانة cancelled.
--   (٣) svc_wallet_charge_commission — ممنوع يحصّل عمولة على شغلانة cancelled.
--   (٤) عكس العمولات المحصّلة على الـ٣ شغلانات الملغية، بالقيمة المسموحة
--       في القيد الحقيقي: refunded (void مش موجودة في القيد).
--   (٥) دليل قبل/بعد + إثبات من الكتالوج.
--
-- التعريفات كاملة من pg_get_functiondef · مفيش تعديل نصي · نفس التوقيعات.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (٠) بوابة: نتأكد من أعمدة نطاق العمل قبل ما نلمس أي تعريف
-- ---------------------------------------------------------------------
do $$
declare v_n int;
begin
  select count(*) into v_n from information_schema.columns
   where table_schema='public' and table_name='svc_provider_areas'
     and column_name in ('provider_id','village_id');
  if v_n <> 2 then
    raise exception 'svc_provider_areas مش فيه provider_id و village_id — وقفت قبل أي تعديل';
  end if;
  insert into _r values (5,'(٠) بوابة','svc_provider_areas',
    'PASS — provider_id و village_id موجودين');
end $$;

-- ---------------------------------------------------------------------
-- (١) svc_provider_detail — تعريف كامل + مفاتيح القرى
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_provider_detail(p_provider uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  res jsonb;
  uid uuid := auth.uid();
  agreed boolean;
  v_area uuid := public.svc_scope_area(null);
begin
  if uid is not null and not public.svc_is_admin() then
    if v_area is null then
      raise exception 'اختار منطقتك الأول عشان تشوف المزوّدين' using errcode = 'P0001';
    end if;
    if not public.svc_provider_in_area(p_provider, v_area) then
      raise exception 'المزوّد ده مش شغال في منطقتك' using errcode = 'P0001';
    end if;
  end if;

  select exists (select 1 from public.svc_orders o
                  where o.resident_id = uid and o.provider_id = p_provider
                    and public.svc_contact_revealed(o.status)) into agreed;

  select jsonb_build_object(
    'provider', to_jsonb(pp),
    'services', coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'name',s.name_ar,'price_min',ps.price_min,'price_max',ps.price_max))
                 from public.svc_provider_services ps join public.svc_services s on s.id = ps.service_id
                 where ps.provider_id = pp.id and ps.is_active), '[]'::jsonb),
    'hours', coalesce((select jsonb_agg(jsonb_build_object('weekday',h.weekday,'from',h.from_time,'to',h.to_time,'is_off',h.is_off) order by h.weekday)
                 from public.svc_provider_hours h where h.provider_id = pp.id), '[]'::jsonb),
    'reviews', coalesce((select jsonb_agg(jsonb_build_object('id',r.id,'stars',r.stars,'tags',r.tags,'comment',r.comment,
                 'reply',r.provider_reply,'created_at',r.created_at,'resident',r.resident_name) order by r.created_at desc)
                 from public.svc_public_reviews r where r.provider_id = pp.id limit 10), '[]'::jsonb),
    'offers', coalesce((select jsonb_agg(jsonb_build_object('id',of.id,'title',of.title,'body',of.body,'type',of.discount_type,'value',of.value,'ends_at',of.ends_at))
                 from public.svc_offers of where of.provider_id = pp.id and of.is_active
                   and (of.ends_at is null or of.ends_at > now())), '[]'::jsonb),
    'phone', case when agreed then (select phone from public.svc_providers where id = p_provider) else null end,
    -- نطاق العمل: كل القرى اللي المزوّد شغال فيها + قريته الأساسية (من غير تكرار)
    'village_ids', coalesce((
        select jsonb_agg(x.id order by x.id) from (
          select pa.village_id as id from public.svc_provider_areas pa where pa.provider_id = pp.id
          union
          select pp.village_id where pp.village_id is not null
        ) x), '[]'::jsonb),
    'villages', coalesce((
        select jsonb_agg(jsonb_build_object('id', v.id, 'name_ar', v.name_ar, 'is_primary', (v.id = pp.village_id))
                         order by v.name_ar) from (
          select pa.village_id as id from public.svc_provider_areas pa where pa.provider_id = pp.id
          union
          select pp.village_id where pp.village_id is not null
        ) x join public.svc_villages v on v.id = x.id), '[]'::jsonb)
  ) into res
  from public.svc_public_providers pp where pp.id = p_provider;

  if res is null then raise exception 'المزّود مش موجود أو لسه مش موثّق' using errcode = 'P0001'; end if;
  return res;
end $function$;

insert into _r values (10,'(١) provider_detail','مفاتيح جديدة',
  'village_ids (مصفوفة uuid) · villages (مصفوفة {id, name_ar, is_primary}) · المفاتيح القديمة كلها زي ما هي');

-- ---------------------------------------------------------------------
-- (٢) svc_job_settle — منع العمولة على الملغي
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_job_settle(p_job uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs; base numeric; rate numeric; amt numeric; st text;
begin
  select * into j from svc_jobs where id = p_job;
  if j.id is null then return null; end if;

  -- شغلانة ملغية: مفيش عمولة بتتولد ولا بتتحدّث ولا حركة مالية بتتسجل
  if j.status = 'cancelled' then
    return (select id from svc_commissions where job_id = j.id);
  end if;

  base := coalesce(nullif(j.agreed_price, 0), j.final_price, j.collected_amount, 0);
  rate := public.svc_commission_rate_for(j.provider_id, j.id);
  amt := public.svc_commission_for_provider(j.provider_id, base, j.id);
  -- 110: الشغلانة المجانية بتتسجل «مفيش عمولة» مش عمولة صفر معلّقة.
  st := case when amt > 0 then 'pending' else 'waived' end;
  insert into svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status, due_at)
  values (j.id, j.order_id, j.provider_id, base, rate, amt, st,
          case when amt > 0 then now() + interval '14 days' else null end)
  on conflict (job_id) do update set base_amount = excluded.base_amount, rate = excluded.rate, amount = excluded.amount
    where svc_commissions.status = 'pending' and svc_commissions.amount <> excluded.amount;
  insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
  values ('job_value', j.id, j.order_id, j.provider_id, j.resident_id, base, 'in', 'direct', 'job:' || j.id || ':value', auth.uid())
  on conflict (idempotency_key) do nothing;
  if amt > 0 then
    insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
    values ('commission', j.id, j.order_id, j.provider_id, j.provider_id, amt, 'out', 'accrual', 'job:' || j.id || ':commission', auth.uid())
    on conflict (idempotency_key) do nothing;
  end if;
  return (select id from svc_commissions where job_id = j.id);
end $function$;

insert into _r values (20,'(٢) svc_job_settle','الحارس',
  'if j.status = ''cancelled'' then return (existing commission id); end if; · قبل أي insert أو حركة مالية');

-- ---------------------------------------------------------------------
-- (٣) svc_wallet_charge_commission — منع التحصيل على الملغي
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.svc_wallet_charge_commission(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; jid uuid; c public.svc_commissions; u uuid; bal numeric;
begin
  perform public.svc_wallet_guard();
  -- 113: تحريك فلوس من محفظة مزوّد — للمالية بس، ومش مفتوحة لأي مستخدم
  perform public.svc_require_permission('finance.collect_review');
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  select id into jid from public.svc_jobs where order_id = o.id;

  -- شغلانة ملغية: مفيش خصم من محفظة المزوّد ومفيش تحويل العمولة لـcollected
  if jid is not null and exists (select 1 from public.svc_jobs j where j.id = jid and j.status = 'cancelled') then
    return jsonb_build_object('ok', true, 'charged', false, 'reason', 'الشغلانة ملغية');
  end if;

  select * into c from public.svc_commissions where job_id = jid;
  if c.id is null then raise exception 'مفيش عمولة مسجلة على الطلب ده' using errcode = 'P0001'; end if;
  if c.status = 'waived' or coalesce(c.amount, 0) = 0 then
    return jsonb_build_object('ok', true, 'charged', false, 'reason', 'الشغلانة دي مجانية');
  end if;
  if c.status in ('collected', 'settled', 'partially_settled') then
    return jsonb_build_object('ok', true, 'charged', false, 'reason', 'العمولة محصّلة بالفعل');
  end if;

  select p.user_id into u from public.svc_providers p where p.id = c.provider_id;
  if u is null then raise exception 'مفيش حساب للمزوّد' using errcode = 'P0001'; end if;

  bal := public.svc_wallet_apply(u, 'commission', 'debit', c.amount,
           'comm:' || o.id::text, 'order', o.id, 'عمولة الطلب');

  update public.svc_commissions set status = 'collected' where id = c.id;

  return jsonb_build_object('ok', true, 'charged', true, 'amount', c.amount, 'balance', bal);
end $function$;

insert into _r values (30,'(٣) svc_wallet_charge_commission','الحارس',
  'بيرجّع charged=false · reason=الشغلانة ملغية · قبل أي خصم من المحفظة');

-- ---------------------------------------------------------------------
-- (٤) عكس العمولات المحصّلة على الشغلانات الملغية
-- ---------------------------------------------------------------------
do $$
declare
  v_admin  uuid;
  r        record;
  v_res    jsonb;
  v_out    text;
  v_before numeric;
  v_after  numeric;
  v_n      int;
begin
  select coalesce(sum(c.amount),0), count(*) into v_before, v_n
    from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
   where j.status = 'cancelled' and c.status = 'collected';
  insert into _r values (40,'(٤) قبل','عمولات محصّلة على شغلانات ملغية',
    format('عدد=%s · مجموع=%s', v_n, v_before));

  select a.user_id into v_admin from public.svc_admins a order by a.created_at limit 1;
  if v_admin is not null then
    perform set_config('request.jwt.claims', json_build_object('sub', v_admin::text)::text, true);
  end if;

  for r in
    select c.id, c.amount,
           (select col.id from public.svc_collections col
             where col.commission_id = c.id and coalesce(col.status,'') <> 'reversed'
             order by col.id limit 1) as col_id
      from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
     where j.status = 'cancelled' and c.status = 'collected'
     order by c.id
  loop
    v_out := '';
    begin
      if r.col_id is not null then
        v_res := public.svc_admin_collection_reverse(r.col_id, 'عمولة على شغلانة ملغية');
        v_out := format('عكس تحصيل %s → %s', r.col_id, left(v_res::text, 220));
      else
        update public.svc_commissions set status = 'refunded'
         where id = r.id and status = 'collected';
        v_out := format('مفيش تحصيل مربوط (اتحصّلت من المحفظة) → الحالة بقت %s',
                        (select status from public.svc_commissions where id = r.id));
      end if;
    exception when others then
      v_out := 'FAIL: ' || sqlstate || ' · ' || sqlerrm;
    end;
    insert into _r values (41,'(٤) عكس', 'عمولة ' || r.id::text || ' · ' || r.amount::text, v_out);
  end loop;

  -- تمريرة تانية: أي عمولة لسه collected على شغلانة ملغية تتحوّل refunded
  begin
    update public.svc_commissions c set status = 'refunded'
      from public.svc_jobs j
     where j.id = c.job_id and j.status = 'cancelled' and c.status = 'collected';
    get diagnostics v_n = row_count;
    insert into _r values (42,'(٤) عكس','تمريرة تانية',
      case when v_n = 0 then 'مفيش حاجة محتاجة تحويل'
           else format('اتحوّلت %s عمولة لسه collected → refunded', v_n) end);
  exception when others then
    insert into _r values (42,'(٤) عكس','تمريرة تانية FAIL', sqlstate || ' · ' || sqlerrm);
  end;

  select coalesce(sum(c.amount),0), count(*) into v_after, v_n
    from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
   where j.status = 'cancelled' and c.status = 'collected';
  insert into _r values (43,'(٤) بعد','عمولات محصّلة على شغلانات ملغية',
    format('عدد=%s · مجموع=%s · %s', v_n, v_after,
           case when v_n = 0 then 'PASS — صفر' else 'FAIL — لسه فيه' end));

  insert into _r values (44,'(٤) بعد','حالات العمولات على الشغلانات الملغية',
    coalesce((select string_agg(coalesce(x.status,'(null)') || '=' || cnt, ' · ' order by cnt desc)
                from (select c.status, count(*) cnt
                        from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
                       where j.status = 'cancelled' group by c.status) x), '—'));
end $$;

-- ---------------------------------------------------------------------
-- (٥) إثبات من الكتالوج
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 50, '(٥) الكتالوج', p.proname || ' · فيه الحارس؟',
       case when p.prosrc ~* 'cancelled' then 'PASS' else 'FAIL' end ||
       ' · التوقيع (' || pg_get_function_identity_arguments(p.oid) || ')'
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname in ('svc_job_settle','svc_wallet_charge_commission')
 order by p.proname;

insert into _r (ord, sec, item, detail)
select 51, '(٥) الكتالوج', 'svc_provider_detail · مفاتيح القرى',
       case when p.prosrc ilike '%village_ids%' and p.prosrc ilike '%is_primary%' then 'PASS'
            else 'FAIL' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_provider_detail';

select sec, item, detail from _r order by ord, item;
