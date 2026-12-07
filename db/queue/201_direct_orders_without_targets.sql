-- =====================================================================
-- 201_direct_orders_without_targets.sql   (قراءة فقط — مفيش أي تعديل)
--
-- طلبات direct اللي اتعملت من غير أي مزوّد (أثر الباگ اللي اتقفل في 199):
-- قايمة مفصّلة + توصية لكل صف: تتشال ولا تتحوّل لطلب عروض سعر.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (١) ملخص
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 10, '(١) ملخص', 'إجمالي الطلبات المباشرة من غير مزوّد', count(*)::text
  from public.svc_orders o
 where o.mode = 'direct'
   and not exists (select 1 from public.svc_order_targets t where t.order_id = o.id);

insert into _r (ord, sec, item, detail)
select 11, '(١) ملخص', 'توزيعها على الحالة',
       coalesce(string_agg(coalesce(o.status,'(null)') || '=' || n, ' · ' order by n desc), 'مفيش')
  from (select o.status, count(*) n
          from public.svc_orders o
         where o.mode = 'direct'
           and not exists (select 1 from public.svc_order_targets t where t.order_id = o.id)
         group by o.status) o;

insert into _r (ord, sec, item, detail)
select 12, '(١) ملخص', 'منها عليها نشاط (أكتر من حدث عرض واحد)',
       count(*)::text
  from public.svc_orders o
 where o.mode = 'direct'
   and not exists (select 1 from public.svc_order_targets t where t.order_id = o.id)
   and (select count(*) from public.svc_quote_events q where q.order_id = o.id) > 1;

-- ---------------------------------------------------------------------
-- (٢) القايمة التفصيلية + التوصية
-- ---------------------------------------------------------------------
do $$
declare
  r      record;
  v_cand int;
  v_rec  text;
  v_why  text;
begin
  for r in
    select o.id, o.code, o.created_at, o.status, o.resident_id, o.service_id,
           o.village_id, o.area_id, o.description, o.estimate_max,
           coalesce(to_jsonb(pr)->>'full_name',
                    to_jsonb(pr)->>'name',
                    to_jsonb(pr)->>'display_name',
                    '(من غير اسم)') as resident_name,
           (select s.name_ar from public.svc_services s where s.id = o.service_id) as service_name,
           (select a.name_ar from public.svc_areas a where a.id = o.area_id) as area_name,
           (select v.name_ar from public.svc_villages v where v.id = o.village_id) as village_name,
           (select count(*) from public.svc_quote_events q where q.order_id = o.id) as events,
           (select count(*) from public.svc_order_targets t where t.order_id = o.id) as targets
      from public.svc_orders o
      left join public.svc_profiles pr on pr.user_id = o.resident_id
     where o.mode = 'direct'
       and not exists (select 1 from public.svc_order_targets t where t.order_id = o.id)
     order by o.created_at desc
  loop
    v_cand := null;
    begin
      v_cand := coalesce(array_length(public.svc_candidate_providers(r.service_id, r.village_id, r.area_id, 10), 1), 0);
    exception when others then
      v_cand := null;
    end;

    if r.events > 1 then
      v_rec := 'تتشال';
      v_why := 'عليها أحداث عرض (' || r.events || ') — تحويلها لطلب عروض سعر هيلخبط تاريخها';
    elsif coalesce(r.status,'') in ('cancelled','canceled','expired','rejected','closed','done','completed','finished') then
      v_rec := 'تتشال';
      v_why := 'حالتها "' || coalesce(r.status,'—') || '" — مفيش حد مستنيها';
    elsif coalesce(r.status,'') in ('sent','open','pending','active','new') then
      if v_cand is null then
        v_rec := 'تراجع يدوي';
        v_why := 'حالتها لسه مفتوحة بس مش عارف أحسب المرشّحين دلوقتي';
      elsif v_cand = 0 then
        v_rec := 'تتشال';
        v_why := 'حالتها مفتوحة بس مفيش ولا مزوّد مرشّح دلوقتي — التحويل هيفشل';
      else
        v_rec := 'تتحوّل لطلب عروض سعر';
        v_why := 'حالتها مفتوحة وفيه ' || v_cand || ' مزوّد مرشّح — التحويل هينفع فورًا';
      end if;
    else
      v_rec := 'تراجع يدوي';
      v_why := 'حالة مش متوقعة: ' || coalesce(r.status,'—');
    end if;

    insert into _r values (20, '(٢) التفاصيل',
      r.code || ' · ' || to_char(r.created_at, 'YYYY-MM-DD HH24:MI'),
      'المقيم: ' || r.resident_name ||
      ' · الخدمة: ' || coalesce(r.service_name,'—') ||
      ' · الحالة: ' || coalesce(r.status,'—') ||
      ' · المكان: ' || coalesce(r.village_name, r.area_name, '—') ||
      ' · المبلغ التقديري: ' || coalesce(r.estimate_max::text,'—') ||
      ' · أحداث العرض: ' || r.events ||
      ' · مرشّحين دلوقتي: ' || coalesce(v_cand::text,'؟') ||
      ' · التوصية: ' || v_rec || ' (' || v_why || ')');
  end loop;

  insert into _r values (21,'(٢) التفاصيل','order_id',
    coalesce((select string_agg(o.code || '=' || o.id::text, ' · ' order by o.code)
                from public.svc_orders o
               where o.mode='direct'
                 and not exists (select 1 from public.svc_order_targets t where t.order_id=o.id)), 'مفيش'));
end $$;

-- ---------------------------------------------------------------------
-- (٣) حصيلة التوصيات
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 30, '(٣) حصيلة', 'توصية: تتشال',
       count(*)::text || ' طلب'
  from public.svc_orders o
 where o.mode = 'direct'
   and not exists (select 1 from public.svc_order_targets t where t.order_id = o.id)
   and ( (select count(*) from public.svc_quote_events q where q.order_id = o.id) > 1
      or coalesce(o.status,'') not in ('sent','open','pending','active','new') );

insert into _r (ord, sec, item, detail)
select 31, '(٣) حصيلة', 'توصية: تتحوّل لطلب عروض سعر',
       count(*)::text || ' طلب'
  from public.svc_orders o
 where o.mode = 'direct'
   and not exists (select 1 from public.svc_order_targets t where t.order_id = o.id)
   and (select count(*) from public.svc_quote_events q where q.order_id = o.id) <= 1
   and coalesce(o.status,'') in ('sent','open','pending','active','new');

select sec, item, detail from _r order by ord, item;
