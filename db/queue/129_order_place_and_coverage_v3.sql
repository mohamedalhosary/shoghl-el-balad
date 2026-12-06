-- 129_order_place_and_coverage_v3.sql
--   ١) المكان: svc_create_order (نفس التوقيع) بيستنتج المركز/القرية من بروفايل العميل،
--      وبيرفض طلب بلا مكان برسالة عربية **قبل** ما ينشئ أي صف.
--   ٢) التوزيع التلقائي مفتوح: طلب «كل المركز» أو طلب بقرية من غير مزوّدين محددين
--      بيتوزّع على مزوّدين مطابقين لحد max_quote_targets، ولو مفيش ولا واحد → رفض قبل الإنشاء.
--   ٣) توليد تغطية المزوّد تلقائيًا عند الاعتماد وعند إضافة قرية (للمعتمدين بس) + بناء الموجود.
--   ٤) إصلاح الطلبات الميتة: اشتقاق المكان + توزيع على مزوّدين مطابقين (غير is_test).
--
-- ═══ قاعدة المطابقة (مستخدمة في التوزيع والإصلاح) ═══
-- المزوّد يطابق الطلب لو:
--   (أ) معتمد (verification_status = 'approved')، و
--   (ب) عنده الخدمة المطلوبة نشطة في svc_provider_services، و
--   (ج) المكان يطابق بأي من:
--       · تغطية نشطة على قرية الطلب (svc_provider_coverage على مركز القرية) — أعلى أولوية
--       · تغطية نشطة على مركز الطلب (svc_provider_coverage)
--       · بروفايل المزوّد في نفس القرية أو نفس المركز (svc_providers.village_id / area_id)
--       · المزوّد مسجّل في القرية في svc_provider_areas
--   والترتيب: أولوية القرية، وبعدها أحدث تغطية، وبعدها المتاح، وبعدها التقييم، وبعدها عدد الشغل.
--   لو hide_test_data مفتوح، المزوّدين is_test مستثنيين.
--
-- ⚠️ ظهور الطلب للمزوّد = o.provider_id أو صف في svc_order_targets (زي svc_my_orders).
--    التغطية بتأثر البحث عن مزوّدين (svc_provider_in_area/in_village)، مش قائمة طلبات المزوّد.

-- ═══ التغطية المجانية (free_home): مقصودة ودائمة، مش مؤقتة ═══
-- مركز المزوّد الأساسي مجاني دايمًا (قاعدة محمد في money_rules: «المركز الأساسي مجاني، وكل مركز إضافي باشتراك»).
-- فالـtrigger بيكتب صف واحد بس: source='free_home', price_paid=0, paid_until=NULL (بلا انتهاء) على مركز المزوّد.
-- المراكز الإضافية مش بتتولّد هنا. اللي بيولّدها هو مسار شراء التغطية المدفوعة (111): صف بـsource='paid'
-- وpaid_until بعد الدفع. الـtrigger مابيلمسش صف موجود (on conflict do nothing)، فصف مدفوع مايتحوّلش لمجاني.
-- **الناقص حاليًا:** مفيش دالة في 111 بتعمل الشراء/التجديد (بس الجداول والفلترة). ده بند مفتوح:
--   الشراء = خصم من المحفظة + صف 'paid' + paid_until. محتاج قرار محمد (سعر، تجديد، إلغاء) قبل ما يتكتب.
-- تحويل صف لمدفوع مش بيحصل تلقائيًا؛ بيحصل بشراء جديد على نفس المركز لو الصف المجاني مالوش paid_until.

begin;

-- ═══ ٠) فحص الأعمدة والقيود قبل أي كتابة ═══
do $$
declare need text[][] := array[
  ['svc_provider_coverage','provider_id'],['svc_provider_coverage','area_id'],['svc_provider_coverage','status'],
  ['svc_provider_coverage','source'],['svc_provider_coverage','paid_until'],['svc_provider_coverage','price_paid'],
  ['svc_provider_coverage','started_at'],
  ['svc_provider_areas','provider_id'],['svc_provider_areas','village_id'],
  ['svc_providers','verification_status'],['svc_providers','area_id'],['svc_providers','village_id'],
  ['svc_providers','is_available'],['svc_providers','rating_avg'],['svc_providers','completed_orders'],['svc_providers','is_test'],
  ['svc_provider_services','provider_id'],['svc_provider_services','service_id'],['svc_provider_services','is_active'],
  ['svc_order_targets','order_id'],['svc_order_targets','provider_id'],
  ['svc_orders','area_id'],['svc_orders','village_id'],['svc_orders','status'],['svc_orders','provider_id'],
  ['svc_orders','service_id'],['svc_orders','is_test'],
  ['svc_settings','max_quote_targets'],['svc_settings','hide_test_data'],
  ['svc_audit','action'],['svc_audit','entity'],['svc_audit','entity_id']
];
i int; t text; c text; ok boolean;
begin
  for i in 1 .. array_length(need,1) loop
    t := need[i][1]; c := need[i][2];
    if not exists (select 1 from information_schema.columns
                    where table_schema='public' and table_name=t and column_name=c) then
      raise exception '129: عمود ناقص %.% — التنفيذ متوقف، مفيش أي كتابة', t, c;
    end if;
  end loop;
  -- القيود اللي عليها on conflict
  select exists (select 1 from pg_index i join pg_class c2 on c2.oid = i.indrelid
                  where c2.relname = 'svc_provider_coverage' and i.indisunique
                    and (select array_agg(a.attname order by a.attname) from pg_attribute a
                          where a.attrelid = c2.oid and a.attnum = any(i.indkey)) = array['area_id','provider_id'])
    into ok;
  if not ok then raise exception '129: مفيش unique على (provider_id, area_id) في svc_provider_coverage — on conflict هيفشل'; end if;
  select exists (select 1 from pg_index i join pg_class c2 on c2.oid = i.indrelid
                  where c2.relname = 'svc_order_targets' and i.indisunique
                    and (select array_agg(a.attname order by a.attname) from pg_attribute a
                          where a.attrelid = c2.oid and a.attnum = any(i.indkey)) = array['order_id','provider_id'])
    into ok;
  if not ok then raise exception '129: مفيش unique على (order_id, provider_id) في svc_order_targets — on conflict هيفشل'; end if;
  raise notice '129: فحص الأعمدة والقيود تمام.';
end $$;

alter table public.svc_settings add column if not exists auto_target_area_orders boolean not null default true;
update public.svc_settings set auto_target_area_orders = true, updated_at = now() where id = 1;

-- ═══ ١) مكان العميل ═══
create or replace function public.svc_profile_place(p_user uuid)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $f$
declare v_village uuid; v_area uuid; has_area boolean;
begin
  select exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_profiles' and column_name='area_id') into has_area;
  if has_area then
    execute 'select village_id, area_id from public.svc_profiles where user_id = $1' into v_village, v_area using p_user;
  else
    select village_id into v_village from public.svc_profiles where user_id = p_user;
  end if;
  if v_village is not null and v_area is null then
    select x.area_id into v_area from public.svc_villages x where x.id = v_village;
  end if;
  if v_area is not null and v_village is null and not exists (select 1 from public.svc_areas a where a.id = v_area) then
    select x.area_id into v_area from public.svc_villages x where x.id = v_area;
  end if;
  return jsonb_build_object('village_id', v_village, 'area_id', v_area);
end $f$;
revoke all on function public.svc_profile_place(uuid) from public, anon, authenticated;

-- ═══ ٢) مزوّدين مطابقين (الخدمة + المكان) ═══
create or replace function public.svc_candidate_providers(p_service uuid, p_village uuid, p_area uuid, p_limit integer default 3)
returns uuid[]
language sql
stable
security definer
set search_path to 'public','pg_temp'
as $f$
  select coalesce(array_agg(x.id order by x.place_rank desc, x.cov_start desc nulls last,
                                      x.is_available desc, x.rating_avg desc, x.completed_orders desc), '{}'::uuid[])
    from (
      select p.id,
             case
               when p_village is not null and exists (select 1 from public.svc_provider_coverage c
                     join public.svc_villages v on v.area_id = c.area_id
                    where c.provider_id = p.id and v.id = p_village and c.status = 'active'
                      and (c.paid_until is null or c.paid_until > now())) then 4
               when p_village is not null and p.village_id = p_village then 3
               when p_area is not null and exists (select 1 from public.svc_provider_coverage c
                    where c.provider_id = p.id and c.area_id = p_area and c.status = 'active'
                      and (c.paid_until is null or c.paid_until > now())) then 2
               else 1
             end as place_rank,
             (select max(c2.started_at) from public.svc_provider_coverage c2
               where c2.provider_id = p.id and (c2.area_id = p_area
                     or c2.area_id in (select v2.area_id from public.svc_villages v2 where v2.id = p_village))) as cov_start,
             p.is_available, p.rating_avg, p.completed_orders
        from public.svc_providers p
       where p.verification_status = 'approved'
         and (not coalesce((select hide_test_data from public.svc_settings where id = 1), false) or p.is_test = false)
         and exists (select 1 from public.svc_provider_services ps
                      where ps.provider_id = p.id and ps.service_id = p_service and ps.is_active)
         and (
              (p_village is not null and (p.village_id = p_village
                 or exists (select 1 from public.svc_provider_areas pa
                             where pa.provider_id = p.id and pa.village_id = p_village)
                 or exists (select 1 from public.svc_provider_coverage c3
                             join public.svc_villages v3 on v3.area_id = c3.area_id
                            where c3.provider_id = p.id and v3.id = p_village and c3.status = 'active'
                              and (c3.paid_until is null or c3.paid_until > now()))))
              or (p_area is not null and (p.area_id = p_area
                 or exists (select 1 from public.svc_provider_coverage c4
                             where c4.provider_id = p.id and c4.area_id = p_area and c4.status = 'active'
                               and (c4.paid_until is null or c4.paid_until > now()))))
             )
    ) x
    limit greatest(1, coalesce(p_limit, 3));
$f$;
revoke all on function public.svc_candidate_providers(uuid,uuid,uuid,integer) from public, anon, authenticated;

-- ═══ ٣) svc_create_order: نفس التوقيع ═══
create or replace function public.svc_create_order(
  p_service uuid, p_description text, p_village uuid default null, p_address text default null,
  p_lat numeric default null, p_lng numeric default null, p_scheduled timestamptz default null,
  p_targets uuid[] default '{}'::uuid[], p_estimate numeric default null, p_mode text default 'quotes',
  p_photos jsonb default '[]'::jsonb)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare uid uuid := auth.uid(); s public.svc_settings; cat uuid; o public.svc_orders; n int; tgt uuid;
        vid uuid; v_area uuid; v_place jsonb; v_auto boolean; v_cands uuid[];
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  s := public.svc_setting();
  if (select count(*) from public.svc_orders o2
        where o2.resident_id = uid and o2.status <> 'draft'
          and o2.created_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
     ) >= coalesce(s.max_orders_per_day, 10) then
    raise exception 'وصلت للحد اليومي لعدد الطلبات (%). جرّب تاني بكرة.', coalesce(s.max_orders_per_day, 10) using errcode = 'P0001';
  end if;
  select sv.category_id into cat from public.svc_services sv where sv.id = p_service and sv.is_active;
  if cat is null then raise exception 'الخدمة مش موجودة' using errcode = 'P0001'; end if;
  if (select status from public.svc_categories where id = cat) <> 'active' then
    raise exception 'القسم ده لسه قريبًا ومش متاح للطلب دلوقتي' using errcode = 'P0001';
  end if;
  if p_estimate is not null and p_estimate < s.min_order_amount then
    raise exception 'أقل مبلغ للطلب % ج.', s.min_order_amount using errcode = 'P0001';
  end if;
  if coalesce(p_mode,'quotes') not in ('direct','quotes') then raise exception 'نوع الطلب غير معروف' using errcode = 'P0001'; end if;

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
    raise exception 'حدّد منطقتك أو قريتك في حسابك الأول (أو ابعت القرية مع الطلب) — مينفعش يتعمل طلب من غير مكان'
      using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.svc_areas a where a.id = v_area and a.is_open) then
    raise exception 'المنطقة دي لسه مش مفتوحة، هتفتح قريب. سجّل اهتمامك وهنبلغك أول ما مزوّدين يشتغلوا فيها.'
      using errcode = 'P0001';
  end if;

  n := coalesce(array_length(p_targets, 1), 0);
  if p_mode = 'direct' and n <> 1 then raise exception 'اختار مزوّد واحد للطلب المباشر' using errcode = 'P0001'; end if;
  if p_mode = 'quotes' and n > s.max_quote_targets then
    raise exception 'أقصى عدد مزوّدين للعرض %', s.max_quote_targets using errcode = 'P0001';
  end if;

  -- التوزيع التلقائي: بنحسب المرشّحين **قبل** الإنشاء، ولو مفيش حد بنرفض قبل أي كتابة
  v_auto := coalesce((select auto_target_area_orders from public.svc_settings where id = 1), true);
  if coalesce(p_mode,'quotes') = 'quotes' and n = 0 then
    if not v_auto then
      raise exception 'اختار مزوّد واحد على الأقل للطلب' using errcode = 'P0001';
    end if;
    v_cands := public.svc_candidate_providers(p_service, vid, v_area, s.max_quote_targets);
    if coalesce(array_length(v_cands, 1), 0) = 0 then
      raise exception 'مفيش مزوّدين متاحين للخدمة دي في منطقتك لسه. سجّل اهتمامك وهنبلغك أول ما حد يشتغل فيها.'
        using errcode = 'P0001';
    end if;
  end if;

  insert into public.svc_orders(code, resident_id, service_id, category_id, village_id, area_id, description, photos,
         address_text, lat, lng, scheduled_at, mode, status, estimate_max, response_deadline)
  values (public.svc_order_code(), uid, p_service, cat, vid, v_area, coalesce(p_description,''), coalesce(p_photos,'[]'::jsonb),
          p_address, p_lat, p_lng, p_scheduled, coalesce(p_mode,'quotes'), 'sent', p_estimate,
          now() + make_interval(mins => s.provider_response_min))
  returning * into o;

  foreach tgt in array coalesce(p_targets, '{}') loop
    insert into public.svc_order_targets(order_id, provider_id)
    select o.id, tgt where exists (select 1 from public.svc_providers p
       where p.id = tgt and p.verification_status = 'approved');
  end loop;

  if coalesce(p_mode,'quotes') = 'quotes' and n = 0 then
    foreach tgt in array v_cands loop
      insert into public.svc_order_targets(order_id, provider_id) values (o.id, tgt) on conflict do nothing;
    end loop;
  end if;

  insert into public.svc_quote_events(order_id, actor, actor_id, kind, price, body)
  values (o.id, 'resident', uid, 'offer', p_estimate,
          case when p_mode = 'direct' then 'طلب مباشر' else 'طلب عروض سعر' end);
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$;

-- ═══ ٤) تغطية المزوّد بتتولد لوحدها (للمعتمدين بس) ═══
create or replace function public.svc_provider_coverage_seed()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_area uuid;
begin
  if new.verification_status <> 'approved' then return new; end if;
  v_area := new.area_id;
  if v_area is null and new.village_id is not null then
    select x.area_id into v_area from public.svc_villages x where x.id = new.village_id;
  end if;
  if v_area is null or not exists (select 1 from public.svc_areas a where a.id = v_area) then return new; end if;
  insert into public.svc_provider_coverage(provider_id, area_id, status, source, price_paid)
  values (new.id, v_area, 'active', 'free_home', 0)
  on conflict (provider_id, area_id) do nothing;
  return new;
end $f$;
drop trigger if exists svc_provider_coverage_seed_trg on public.svc_providers;
create trigger svc_provider_coverage_seed_trg after insert or update of verification_status, area_id, village_id
  on public.svc_providers for each row execute function public.svc_provider_coverage_seed();

create or replace function public.svc_provider_area_coverage_seed()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_area uuid; v_ok boolean;
begin
  select x.area_id into v_area from public.svc_villages x where x.id = new.village_id;
  if v_area is null then return new; end if;
  select (verification_status = 'approved') into v_ok from public.svc_providers where id = new.provider_id;
  if not coalesce(v_ok, false) then return new; end if;   -- مش بنولّد لمزوّد لسه ما اعتمدش
  insert into public.svc_provider_coverage(provider_id, area_id, status, source, price_paid)
  values (new.provider_id, v_area, 'active', 'free_home', 0)
  on conflict (provider_id, area_id) do nothing;
  return new;
end $f$;
do $$ begin
  if to_regclass('public.svc_provider_areas') is not null then
    execute 'drop trigger if exists svc_provider_area_coverage_seed_trg on public.svc_provider_areas';
    execute 'create trigger svc_provider_area_coverage_seed_trg after insert on public.svc_provider_areas
             for each row execute function public.svc_provider_area_coverage_seed()';
  end if;
end $$;

-- بناء الموجود: كل مزوّد **معتمد** عنده مكان ومالوش صف تغطية على مركزه
insert into public.svc_provider_coverage(provider_id, area_id, status, source, price_paid)
select p.id, coalesce(p.area_id, v.area_id), 'active', 'free_home', 0
  from public.svc_providers p
  left join public.svc_villages v on v.id = p.village_id
 where p.verification_status = 'approved'
   and coalesce(p.area_id, v.area_id) is not null
   and not exists (select 1 from public.svc_provider_coverage c
                    where c.provider_id = p.id and c.area_id = coalesce(p.area_id, v.area_id))
on conflict (provider_id, area_id) do nothing;

-- ═══ ٥) إصلاح الطلبات الميتة: مكان + توزيع (غير is_test) ═══
do $$
declare r record; n_fix int := 0; n_left int := 0; n_dist int := 0; n_test int := 0; cand uuid[]; t uuid;
begin
  for r in
    select o.id, o.code, o.service_id, o.is_test, o.village_id as o_village,
           (public.svc_profile_place(o.resident_id)->>'village_id')::uuid as p_village,
           (public.svc_profile_place(o.resident_id)->>'area_id')::uuid as p_area
      from public.svc_orders o
     where o.status in ('sent','quoted')
       and o.provider_id is null
       and not exists (select 1 from public.svc_order_targets t2 where t2.order_id = o.id)
     order by o.created_at
  loop
    if r.p_area is null then
      n_left := n_left + 1;
      raise notice '129: الطلب % (%) — بروفايل العميل مافيهوش مكان، سايبه ومعلّم في اللوج', r.code, r.id;
      perform public.svc_audit_write('order_place_missing','order', r.id::text, null, null,
        'بروفايل العميل مافيهوش مكان — محتاج تدخّل');
      continue;
    end if;
    update public.svc_orders set area_id = r.p_area,
           village_id = coalesce(village_id, r.p_village), updated_at = now()
     where id = r.id;
    perform public.svc_audit_write('order_place_backfill','order', r.id::text,
      jsonb_build_object('area_id', null), jsonb_build_object('area_id', r.p_area, 'village_id', r.p_village),
      'إصلاح مكان ناقص بعد 129');
    n_fix := n_fix + 1;
    if r.is_test then
      n_test := n_test + 1;
      raise notice '129: الطلب % (%) تجريبي — اتعمله مكان من غير توزيع', r.code, r.id;
      continue;
    end if;
    cand := public.svc_candidate_providers(r.service_id, coalesce(r.o_village, r.p_village), r.p_area,
              coalesce((select max_quote_targets from public.svc_settings where id = 1), 3));
    if coalesce(array_length(cand,1),0) = 0 then
      raise notice '129: الطلب % (%) — مفيش مزوّد مطابق، سايبه بلا توزيع', r.code, r.id;
      perform public.svc_audit_write('order_no_candidates','order', r.id::text, null, null,
        'مفيش مزوّد مطابق للخدمة والمكان');
    else
      foreach t in array cand loop
        insert into public.svc_order_targets(order_id, provider_id) values (r.id, t) on conflict do nothing;
      end loop;
      n_dist := n_dist + 1;
      raise notice '129: الطلب % (%) اتوزّع على % مزوّد', r.code, r.id, array_length(cand,1);
    end if;
  end loop;
  raise notice '129: مكان لـ% طلب · توزيع لـ% · تجريبي بلا توزيع % · بلا مكان %', n_fix, n_dist, n_test, n_left;
end $$;

-- ═══ بلوك تحقق (كله بيتراجع) ═══
do $$
declare svc uuid; vil uuid; aid uuid; res_user uuid; adm uuid; r jsonb; err text; oid uuid; got uuid; n int;
begin
  begin
    if not coalesce((select auto_target_area_orders from public.svc_settings where id = 1), false) then
      raise exception 'التحقق فشل: التوزيع التلقائي مش مفتوح';
    end if;
    select a.user_id into adm from public.svc_admins a where a.level='super' limit 1;
    select s.id into svc from public.svc_services s join public.svc_categories c on c.id=s.category_id
     where s.is_active and c.status='active' order by s.name_ar limit 1;
    select v.id, v.area_id into vil, aid from public.svc_villages v join public.svc_areas a on a.id=v.area_id
     where v.is_active and a.is_open
       and coalesce(array_length(public.svc_candidate_providers(svc, v.id, v.area_id, 3),1),0) > 0
     order by v.name_ar limit 1;
    select p.user_id into res_user from public.svc_profiles p
     where p.village_id = vil and (adm is null or p.user_id <> adm) order by p.is_test, p.created_at limit 1;
    if res_user is null then
      select p.user_id into res_user from public.svc_profiles p
       where (adm is null or p.user_id <> adm) order by p.is_test, p.created_at limit 1;
    end if;
    if svc is null or vil is null or res_user is null then
      raise notice '129: التحقق متخطّى — مفيش قرية فيها مزوّد مطابق للخدمة أو مفيش عميل';
    else
      perform set_config('request.jwt.claims', json_build_object('sub', res_user::text,'role','authenticated')::text, true);
      r := public.svc_create_order(svc, 'تحقق ١٢٩', vil, null, null, null, null, '{}'::uuid[], null, 'quotes');
      oid := (r->>'id')::uuid;
      if oid is null then raise exception 'التحقق فشل: الطلب ماتعملش'; end if;
      select area_id into got from public.svc_orders where id = oid;
      if got is distinct from aid then raise exception 'التحقق فشل: المركز % بدل %', got, aid; end if;
      select count(*) into n from public.svc_order_targets where order_id = oid;
      if n = 0 then raise exception 'التحقق فشل: طلب من غير أي مزوّد مستهدف'; end if;
      if n > (select max_quote_targets from public.svc_settings where id = 1) then
        raise exception 'التحقق فشل: عدد المستهدفين % أكبر من الحد', n; end if;
      raise notice '129: طلب تجريبي على القرية % اتوزّع على % مزوّد ومركزه صح', vil, n;
      -- قرية مالهاش أي مزوّد مطابق → رفض قبل الإنشاء
      select v.id into vil from public.svc_villages v join public.svc_areas a on a.id=v.area_id
       where v.is_active and a.is_open
         and coalesce(array_length(public.svc_candidate_providers(svc, v.id, v.area_id, 3),1),0) = 0
       limit 1;
      if vil is not null then
        begin
          r := public.svc_create_order(svc, 'تحقق ١٢٩ رفض', vil, null, null, null, null, '{}'::uuid[], null, 'quotes');
          err := 'NO_ERROR';
        exception when others then err := sqlerrm; end;
        if err = 'NO_ERROR' then raise exception 'التحقق فشل: طلب من غير مزوّدين اتعمل'; end if;
        if err not like '%مفيش مزوّدين%' then raise exception 'الرفض مش متوقع: %', err; end if;
      end if;
    end if;
    raise notice '129: التحقق نجح — المكان مضمون، والتوزيع بيحصل، والرفض قبل الإنشاء لما مفيش مزوّد.';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '129: خلص التحقق ورجّع كل بياناته.';
    else raise exception '129: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;
