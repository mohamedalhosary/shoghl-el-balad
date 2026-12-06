-- 082_stale_orders_and_area_scoped_notify.sql
-- الطلب اللي محدش بيرد عليه + إشعار المزوّدين في نفس المركز بس.
--
-- أ) `svc_notify_event_trg` بيستبدل نسخة 067 بإضافة **فلتر المركز** على إشعار «طلب جديد»:
--    المزوّد بياخد إشعار بس لو شغال في نفس مركز الطلب (أو نفس القرية)، أو لو معندوش مركز
--    محدد وموجود في نفس المحافظة. الباقي زي 067 بالحرف.
--    لازم يتنفّذ **بعد** 067. فيه حارس بيوقف الملف لو التعريف الحي مش نسخة 067.
--
-- ب) `svc_stale_orders_sweep()` — طلب من غير أي عرض:
--    بعد ساعتين → إشعار `order_no_quotes` للعميل برسالة مطمّنة (مش «فشلت»).
--    بعد 24 ساعة → إغلاق تلقائي (status='expired') + إشعار `order_expired` بيقترح إعادة النشر.
--
-- ج) `svc_admin_orders_no_quotes_report()` — عدّاد بلا عروض لكل مركز ولكل قسم.
--
-- مفيش دالة موجودة اتغيّر توقيعها أو شكل ردّها. مفيش أي تغيير على شكل ردود 067.

begin;

-- ---------------------------------------------------------------------------
-- أ) حارس: التعريف الحي لازم يكون نسخة 067
-- ---------------------------------------------------------------------------
do $$
begin
  if not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = 'svc_notify_event_trg'
       and p.prosrc like '%quote_not_selected%'
       and p.prosrc like '%job_scheduled%') then
    raise exception 'توقفت: svc_notify_event_trg مش نسخة 067 — نفّذ 067 الأول أو راجع الفرق قبل التطبيق';
  end if;
end $$;

create or replace function public.svc_notify_event_trg()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_kind text; v_title text; v_body text; v_link text;
  v_user uuid; v_order uuid; v_test boolean := false; v_body_src text;
  r record;
  v_hide_test boolean := coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false);
begin
  -- 1) طلب جديد اتنشر → إشعار المزوّدين اللي بيقدّموا الخدمة
  if tg_table_name = 'svc_orders' and tg_op = 'INSERT' and new.status in ('sent','quoted') then
    v_kind := 'order_new'; v_title := 'طلب جديد مطابق لشغلك';
    v_body := left(coalesce(new.description,''), 120);
    v_link := '/orders/' || new.id::text; v_order := new.id; v_test := new.is_test;
    if v_test and v_hide_test then return null; end if;   -- صف تجريبي والإخفاء مفعّل: مفيش إشعار
    for r in select p.user_id from public.svc_providers p
               join public.svc_provider_services ps on ps.provider_id = p.id
               left join public.svc_profiles pf on pf.user_id = p.user_id
              where ps.service_id = new.service_id and p.user_id is not null
                and p.verification_status = 'approved' and p.is_test = new.is_test
                and coalesce(pf.is_blocked, false) = false
                and (new.area_id is null
                     or p.area_id = new.area_id
                     or (new.village_id is not null and p.village_id = new.village_id)
                     or (p.area_id is null and p.village_id is null and p.governorate_id =
                          (select a.governorate_id from public.svc_areas a where a.id = new.area_id)))
              limit 50 loop
      if not exists (select 1 from public.svc_notifications n where n.user_id = r.user_id
                      and n.kind = v_kind and n.order_id = v_order and n.created_at > now() - interval '1 minute') then
        insert into public.svc_notifications(user_id, kind, title, body, order_id, link, is_test)
        values (r.user_id, v_kind, v_title, v_body, v_order, v_link, v_test);
      end if;
    end loop;
    return null;
  end if;

  -- 2) الطلب اتفق على مزوّد → إشعار باقي المزوّدين اللي عروضهم لسه معلّقة
  if tg_table_name = 'svc_orders' and tg_op = 'UPDATE' and new.status = 'agreed' and old.status is distinct from 'agreed' then
    v_kind := 'quote_not_selected'; v_title := 'الطلب اتقفل على مزوّد تاني';
    v_link := '/orders/' || new.id::text; v_order := new.id; v_test := new.is_test;
    if v_test and v_hide_test then return null; end if;
    for r in select p.user_id from public.svc_quotes q
               join public.svc_providers p on p.id = q.provider_id
               left join public.svc_profiles pf on pf.user_id = p.user_id
              where q.order_id = new.id and q.status in ('sent','countered') and p.user_id is not null
                and coalesce(pf.is_blocked, false) = false loop
      if not exists (select 1 from public.svc_notifications n where n.user_id = r.user_id
                      and n.kind = v_kind and n.order_id = v_order and n.created_at > now() - interval '1 minute') then
        insert into public.svc_notifications(user_id, kind, title, body, order_id, link, is_test)
        values (r.user_id, v_kind, v_title, 'اختار العميل مزوّد تاني. العرض بتاعك اتقفل.', v_order, v_link, v_test);
      end if;
    end loop;
    return null;
  end if;

  -- 3) تحديد موعد الشغل (شغلانة اتجدولت) → الطرفين
  if tg_table_name = 'svc_jobs' and ((tg_op = 'INSERT' and new.status = 'scheduled')
       or (tg_op = 'UPDATE' and new.status = 'scheduled' and old.status is distinct from 'scheduled')) then
    v_kind := 'job_scheduled'; v_title := 'اتحدد موعد الشغل';
    v_link := '/jobs/' || new.id::text; v_order := new.order_id; v_test := new.is_test;
    if v_test and v_hide_test then return null; end if;
    for r in select u.uid from (select new.resident_id as uid
                                union select p.user_id from public.svc_providers p where p.id = new.provider_id) u
               left join public.svc_profiles pf on pf.user_id = u.uid
              where u.uid is not null and coalesce(pf.is_blocked, false) = false loop
      if not exists (select 1 from public.svc_notifications n where n.user_id = r.uid
                      and n.kind = v_kind and n.order_id = v_order and n.created_at > now() - interval '1 minute') then
        insert into public.svc_notifications(user_id, kind, title, body, order_id, link, is_test)
        values (r.uid, v_kind, v_title, 'الشغلانة ' || coalesce(new.code,'') || ' اتحددلها موعد.', v_order, v_link, v_test);
      end if;
    end loop;
    return null;
  end if;

  -- 4) بدء الشغل → إشعار العميل
  if tg_table_name = 'svc_jobs' and tg_op = 'UPDATE' and new.status = 'in_progress' and old.status is distinct from 'in_progress' then
    v_kind := 'job_started'; v_title := 'المزوّد بدأ الشغل';
    v_link := '/jobs/' || new.id::text; v_order := new.order_id; v_test := new.is_test;
    if v_test and v_hide_test then return null; end if;
    if new.resident_id is not null
       and coalesce((select pf.is_blocked from public.svc_profiles pf where pf.user_id = new.resident_id), false) = false
       and not exists (
      select 1 from public.svc_notifications n where n.user_id = new.resident_id
       and n.kind = v_kind and n.order_id = v_order and n.created_at > now() - interval '1 minute') then
      insert into public.svc_notifications(user_id, kind, title, body, order_id, link, is_test)
      values (new.resident_id, v_kind, v_title, 'الشغلانة ' || coalesce(new.code,'') || ' بدأت.', v_order, v_link, v_test);
    end if;
    return null;
  end if;

  -- 5) اعتماد/رفض التوثيق → إشعار المزوّد
  if tg_table_name = 'svc_providers' and tg_op = 'UPDATE'
     and new.verification_status is distinct from old.verification_status
     and new.verification_status in ('approved','rejected') then
    v_kind := 'verification_' || new.verification_status;
    v_title := case when new.verification_status = 'approved' then 'تم اعتماد توثيقك' else 'التوثيق اترفض' end;
    v_link := '/provider/profile'; v_test := new.is_test;
    if v_test and v_hide_test then return null; end if;
    if new.user_id is not null
       and coalesce((select pf.is_blocked from public.svc_profiles pf where pf.user_id = new.user_id), false) = false
       and not exists (
      select 1 from public.svc_notifications n where n.user_id = new.user_id
       and n.kind = v_kind and n.created_at > now() - interval '1 minute') then
      insert into public.svc_notifications(user_id, kind, title, body, link, is_test)
      values (new.user_id, v_kind, v_title, null, v_link, v_test);
    end if;
    return null;
  end if;

  return null;
end $function$;
-- ---------------------------------------------------------------------------
-- ب) مسح الطلبات اللي محدش رد عليها
--    بتتنادى من cron أو من اللوحة. مش متاحة للمستخدم العادي.
-- ---------------------------------------------------------------------------
create or replace function public.svc_stale_orders_sweep(
  p_notify_after_minutes integer default 120,
  p_close_after_hours integer default 24,
  p_dry_run boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  r record;
  v_nudge int := 0;
  v_closed int := 0;
  v_seen int := 0;
  v_hide_test boolean := coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false);
  v_age interval;
begin
  if auth.uid() is not null and not public.svc_is_admin() then
    raise exception 'الدالة دي للنظام بس' using errcode = 'P0001';
  end if;

  for r in
    select o.id, o.resident_id, o.code, o.created_at, o.is_test,
           s.name_ar as service_name
      from public.svc_orders o
      left join public.svc_services s on s.id = o.service_id
     where o.status = 'sent'
       and not exists (select 1 from public.svc_quotes q where q.order_id = o.id)
       and o.created_at < now() - make_interval(mins => greatest(coalesce(p_notify_after_minutes, 120), 5))
     order by o.created_at
     for update of o skip locked
  loop
    v_seen := v_seen + 1;
    v_age := now() - r.created_at;

    if r.is_test and v_hide_test then
      continue;
    end if;

    if v_age >= make_interval(hours => greatest(coalesce(p_close_after_hours, 24), 1)) then
      -- إغلاق تلقائي برسالة واضحة
      if not v_dry_run then
        update public.svc_orders
           set status = 'expired', cancel_reason = 'no_quotes', updated_at = now()
         where id = r.id and status = 'sent';
        if not exists (select 1 from public.svc_notifications n
                        where n.user_id = r.resident_id and n.kind = 'order_expired' and n.order_id = r.id) then
          insert into public.svc_notifications(user_id, kind, title, body, order_id, link, is_test)
          values (r.resident_id, 'order_expired', 'طلبك اتقفل مؤقتاً',
                  'مفيش عروض وصلت لطلبك «' || coalesce(r.service_name, '') || '» خلال 24 ساعة. ده مش رفض — السوق لسه بيكبر في منطقتك. تقدر تعيد نشر الطلب أو توسّع النطاق.',
                  r.id, '/orders/' || r.id::text, r.is_test);
        end if;
      end if;
      v_closed := v_closed + 1;
    else
      -- تنبيه مطمّن (مرة واحدة لكل طلب)
      if not v_dry_run
         and not exists (select 1 from public.svc_notifications n
                          where n.user_id = r.resident_id and n.kind = 'order_no_quotes' and n.order_id = r.id) then
        insert into public.svc_notifications(user_id, kind, title, body, order_id, link, is_test)
        values (r.resident_id, 'order_no_quotes', 'طلبك لسه مستني عروض',
                'طلبك «' || coalesce(r.service_name, '') || '» اتنشر وبنجمّع له عروض من مزوّدين في منطقتك. لو حبيت توسّع النطاق أو تزوّد تفاصيل، الطلب لسه مفتوح.',
                r.id, '/orders/' || r.id::text, r.is_test);
        v_nudge := v_nudge + 1;
      elsif not v_dry_run then
        v_nudge := v_nudge + 1;
      end if;
    end if;
  end loop;

  return jsonb_build_object('ok', true, 'dry_run', v_dry_run, 'scanned', v_seen,
                            'nudged', v_nudge, 'closed', v_closed);
end $function$;

-- ---------------------------------------------------------------------------
-- ج) عدّاد الطلبات بلا عروض (مركز / قسم)
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_orders_no_quotes_report(p_min_minutes integer default 120)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v jsonb;
begin
  perform public.svc_require_permission('orders.read');

  with stale as (
    select o.id, o.area_id, o.category_id, o.created_at
      from public.svc_orders o
     where o.status = 'sent'
       and not exists (select 1 from public.svc_quotes q where q.order_id = o.id)
       and o.created_at < now() - make_interval(mins => greatest(coalesce(p_min_minutes, 120), 5))
  )
  select jsonb_build_object(
    'total_stale', (select count(*) from stale),
    'by_area', coalesce((select jsonb_agg(t order by t.orders desc) from (
        select coalesce(a.name_ar, '(بدون مكان)') as area,
               coalesce(g.name_ar, '') as governorate,
               count(*) as orders,
               min(s.created_at) as oldest
          from stale s
          left join public.svc_areas a on a.id = s.area_id
          left join public.svc_governorates g on g.id = a.governorate_id
         group by 1,2) t), '[]'::jsonb),
    'by_category', coalesce((select jsonb_agg(t order by t.orders desc) from (
        select coalesce(c.name_ar, '(بدون قسم)') as category, count(*) as orders
          from stale s
          left join public.svc_categories c on c.id = s.category_id
         group by 1) t), '[]'::jsonb)
  ) into v;

  return v;
end $function$;

-- إشعارات النظام للعميل حرجة (مش بتتقفل بتفضيلات الـpush) — نفس منطق 079
grant execute on function public.svc_stale_orders_sweep(integer, integer, boolean) to authenticated;
grant execute on function public.svc_admin_orders_no_quotes_report(integer) to authenticated;

commit;
