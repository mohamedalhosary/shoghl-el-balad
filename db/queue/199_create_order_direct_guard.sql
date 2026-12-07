-- =====================================================================
-- 199_create_order_direct_guard.sql
--
--   svc_create_order — في وضع direct، لو التارجت مش موجود أو
--   verification_status <> 'approved' → raise برسالة عربية واضحة،
--   بدل ما سطر التارجت يتخطّى بصمت والطلب يتعمل من غير مزوّد.
--
--   نفس التوقيع بالحرف · نفس شكل الرد في كل المسارات التانية.
--   الحارس بيقع قبل أي insert على svc_orders — يعني مفيش طلب بيتسجل.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

CREATE OR REPLACE FUNCTION public.svc_create_order(p_service uuid, p_description text, p_village uuid DEFAULT NULL::uuid, p_address text DEFAULT NULL::text, p_lat numeric DEFAULT NULL::numeric, p_lng numeric DEFAULT NULL::numeric, p_scheduled timestamp with time zone DEFAULT NULL::timestamp with time zone, p_targets uuid[] DEFAULT '{}'::uuid[], p_estimate numeric DEFAULT NULL::numeric, p_mode text DEFAULT 'quotes'::text, p_photos jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  uid uuid := auth.uid();
  s public.svc_settings;
  cat uuid;
  o public.svc_orders;
  n int;
  tgt uuid;
  vid uuid;
  v_area uuid;
  v_place jsonb;
  v_auto boolean;
  v_cands uuid[];
begin
  if uid is null then
    raise exception 'لازم تسجل دخول' using errcode = 'P0001';
  end if;

  s := public.svc_setting();

  if (select count(*) from public.svc_orders o2
       where o2.resident_id = uid
         and o2.status <> 'draft'
         and o2.created_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
     ) >= coalesce(s.max_orders_per_day, 10) then
    raise exception 'وصلت للحد اليومي لعدد الطلبات (%). جرّب تاني بكرة.', coalesce(s.max_orders_per_day, 10) using errcode = 'P0001';
  end if;

  select sv.category_id into cat from public.svc_services sv where sv.id = p_service and sv.is_active;
  if cat is null then
    raise exception 'الخدمة مش موجودة' using errcode = 'P0001';
  end if;

  if (select status from public.svc_categories where id = cat) <> 'active' then
    raise exception 'القسم ده لسه قريبًا ومش متاح للطلب دلوقتي' using errcode = 'P0001';
  end if;

  if p_estimate is not null and p_estimate < s.min_order_amount then
    raise exception 'أقل مبلغ للطلب % ج.', s.min_order_amount using errcode = 'P0001';
  end if;

  if coalesce(p_mode,'quotes') not in ('direct','quotes') then
    raise exception 'نوع الطلب غير معروف' using errcode = 'P0001';
  end if;

  -- المكان
  v_place := public.svc_profile_place(uid);
  vid := coalesce(p_village, (v_place->>'village_id')::uuid);
  v_area := (v_place->>'area_id')::uuid;

  if vid is not null then
    select x.area_id into v_area from public.svc_villages x where x.id = vid;
  elsif p_village is not null then
    select x.id into v_area from public.svc_areas x where x.id = p_village;
    if v_area is not null then vid := null; end if;
  end if;

  if v_area is null then
    raise exception 'حدّد منطقتك أو قريتك في حسابك الأول (أو ابعت القرية مع الطلب) — مينفعش يتعمل طلب من غير مكان' using errcode = 'P0001';
  end if;

  if not exists (select 1 from public.svc_areas a where a.id = v_area and a.is_open) then
    raise exception 'المنطقة دي لسه مش مفتوحة، هتفتح قريب. سجّل اهتمامك وهنبلغك أول ما مزوّدين يشتغلوا فيها.' using errcode = 'P0001';
  end if;

  n := coalesce(array_length(p_targets, 1), 0);

  if p_mode = 'direct' and n <> 1 then
    raise exception 'اختار مزوّد واحد للطلب المباشر' using errcode = 'P0001';
  end if;

  if p_mode = 'quotes' and n > s.max_quote_targets then
    raise exception 'أقصى عدد مزوّدين للعرض %', s.max_quote_targets using errcode = 'P0001';
  end if;

  -- 199: التارجت لازم يكون موجود ومعتمد — مفيش طلب بيتعمل من غير مزوّد.
  -- كان قبل كده السطر بيتخطّى بصمت لو verification_status <> 'approved'
  -- فالطلب المباشر كان بيتسجل بمزوّد ولا حاجة، ويفضل مفتوح كأنه طلب عادي.
  if n > 0 then
    if coalesce(p_mode,'quotes') = 'direct' then
      tgt := p_targets[1];
      if not exists (select 1 from public.svc_providers p
                      where p.id = tgt and p.verification_status = 'approved') then
        raise exception 'المزوّد ده مش متاح للطلب المباشر دلوقتي — حسابه لسه مش معتمد. اختار مزوّد تاني، أو ابعت طلب عروض سعر وهنوصّله لمزوّدين تانيين.' using errcode = 'P0001';
      end if;
    elsif not exists (select 1 from unnest(p_targets) as tt(pid)
                        join public.svc_providers p on p.id = tt.pid
                       where p.verification_status = 'approved') then
      raise exception 'مفيش ولا مزوّد معتمد في المزوّدين اللي اخترتهم — اختار غيرهم أو ابعت طلب عروض سعر.' using errcode = 'P0001';
    end if;
  end if;

  -- التوزيع التلقائي: بنحسب المرشّحين **قبل** الإنشاء، ولو مفيش حد بنرفض قبل أي كتابة
  v_auto := coalesce((select auto_target_area_orders from public.svc_settings where id = 1), true);

  if coalesce(p_mode,'quotes') = 'quotes' and n = 0 then
    if not v_auto then
      raise exception 'اختار مزوّد واحد على الأقل للطلب' using errcode = 'P0001';
    end if;
    v_cands := public.svc_candidate_providers(p_service, vid, v_area, s.max_quote_targets);
    if coalesce(array_length(v_cands, 1), 0) = 0 then
      raise exception 'مفيش مزوّدين متاحين للخدمة دي في منطقتك لسه. سجّل اهتمامك وهنبلغك أول ما حد يشتغل فيها.' using errcode = 'P0001';
    end if;
  end if;

  insert into public.svc_orders(code, resident_id, service_id, category_id, village_id, area_id, description, photos, address_text, lat, lng, scheduled_at, mode, status, estimate_max, response_deadline)
  values (public.svc_order_code(), uid, p_service, cat, vid, v_area, coalesce(p_description,''), coalesce(p_photos,'[]'::jsonb), p_address, p_lat, p_lng, p_scheduled, coalesce(p_mode,'quotes'), 'sent', p_estimate, now() + make_interval(mins => s.provider_response_min))
  returning * into o;

  foreach tgt in array coalesce(p_targets, '{}') loop
    insert into public.svc_order_targets(order_id, provider_id)
    select o.id, tgt where exists (select 1 from public.svc_providers p where p.id = tgt and p.verification_status = 'approved');
  end loop;

  if coalesce(p_mode,'quotes') = 'quotes' and n = 0 then
    foreach tgt in array v_cands loop
      insert into public.svc_order_targets(order_id, provider_id) values (o.id, tgt) on conflict do nothing;
    end loop;
  end if;

  insert into public.svc_quote_events(order_id, actor, actor_id, kind, price, body)
  values (o.id, 'resident', uid, 'offer', p_estimate, case when p_mode = 'direct' then 'طلب مباشر' else 'طلب عروض سعر' end);

  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$;

-- ---------------------------------------------------------------------
-- (١) إثبات من الكتالوج
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 10, '(١) الكتالوج', 'الحارس موجود في الجسم المنشور',
       case when p.prosrc like '%199: التارجت لازم يكون موجود ومعتمد%'
                  and p.prosrc like '%مش متاح للطلب المباشر دلوقتي%'
             then 'PASS' else 'FAIL' end
       || ' · التوقيع (' || pg_get_function_identity_arguments(p.oid) || ')'
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and p.proname = 'svc_create_order';

insert into _r (ord, sec, item, detail)
select 11, '(١) الكتالوج', 'الحارس قبل أي insert على svc_orders',
       case when position('199: التارجت' in p.prosrc) < position('insert into public.svc_orders' in p.prosrc)
             then 'PASS — الحارس قبل الإنشاء'
             else 'FAIL' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and p.proname = 'svc_create_order';

insert into _r (ord, sec, item, detail)
select 12, '(١) الكتالوج', 'نفس التوقيع (11 وسيط)',
       'عدد الوسائط=' || p.pronargs::text || ' · افتراضيات=' || p.pronargdefaults::text || ' · ' ||
       case when p.pronargs = 11 and p.pronargdefaults = 9 then 'PASS — التوقيع زي ما هو'
            else 'FAIL — التوقيع اتغيّر' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname = 'public' and p.proname = 'svc_create_order';

-- ---------------------------------------------------------------------
-- (٢) أثر الباگ القديم — طلبات direct اتعملت من غير مزوّد
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 20, '(٢) أثر', 'طلبات direct من غير أي مزوّد',
       count(*)::text || ' · ' ||
       case when count(*) = 0 then 'مفيش أثر — الباگ مامرّش على داتا'
            else 'محتاج قرار: تتشال ولا تتحوّل لطلب عروض سعر' end
  from public.svc_orders o
 where o.mode = 'direct'
   and not exists (select 1 from public.svc_order_targets t where t.order_id = o.id);

insert into _r (ord, sec, item, detail)
select 21, '(٢) أثر', 'طلب ' || o.code || ' · ' || coalesce(o.status,'—'),
       'created=' || o.created_at::text || ' · area=' || coalesce(o.area_id::text,'—')
  from public.svc_orders o
 where o.mode = 'direct'
   and not exists (select 1 from public.svc_order_targets t where t.order_id = o.id)
 order by o.created_at desc
 limit 20;

insert into _r (ord, sec, item, detail)
select 22, '(٢) أثر', 'طلبات direct كل تارجتاتها مش معتمدة',
       count(*)::text
  from public.svc_orders o
 where o.mode = 'direct'
   and exists (select 1 from public.svc_order_targets t where t.order_id = o.id)
   and not exists (select 1 from public.svc_order_targets t
                     join public.svc_providers p on p.id = t.provider_id
                    where t.order_id = o.id and p.verification_status = 'approved');

select sec, item, detail from _r order by ord, item;
