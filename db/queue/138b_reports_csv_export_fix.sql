-- 138b_reports_csv_export_fix.sql
--
-- تصدير CSV للوحة (Part 13.7 — «Export reports»): الطلبات · العمولات · التحصيل.
-- دالة واحدة لكل نوع، بفلتر تاريخ، وبيرجّع نص CSV جاهز للتنزيل.
-- كل تصدير بيتسجل في التدقيق: مين صدّر، أنهي نوع، الفترة، وكام صف — عشان أي رقم يطلع من
-- النظام يبقى معروف مصدره ومين اللي طلعه.
--
-- مفيش تغيير في أي دالة موجودة. كله دوال جديدة.
--
-- 138b: منطق التصدير نفسه مالمسناهوش. اللي اتصلح هو معيار الفحص بس:
--   كان بيعدّ السطور بـ array_length(string_to_array(...)) وده بيحسب سطر فاضي زيادة
--   لو النص انتهى بـ CRLF (وبيحصل أكيد لما الفترة تطلع صفر صفوف).
--   المعيار الجديد بيعدّ السطور اللي فيها محتوى فعلًا، فمابيتأثرش بأي سطر فاضي في الآخر.

begin;

create temp table if not exists _r138b (ord integer, item text, result text, detail text);
truncate _r138b;

-- ═══ ٠) حرس ═══
do $$
begin
  if not exists (select 1 from information_schema.tables where table_schema='public' and table_name='svc_orders') then
    raise exception '138: svc_orders مش موجود';
  end if;
  if not exists (select 1 from information_schema.tables where table_schema='public' and table_name='svc_commissions') then
    raise exception '138: svc_commissions مش موجود';
  end if;
  if not exists (select 1 from information_schema.tables where table_schema='public' and table_name='svc_collections') then
    raise exception '138: svc_collections مش موجود';
  end if;
end $$;

-- ═══ ١) تهريب خانات CSV ═══
create or replace function public.svc_csv_escape(p_value text)
returns text language sql immutable set search_path to 'public','pg_temp' as $f$
  select case
           when p_value is null then ''
           when p_value ~ '[",\r\n]' then '"' || replace(p_value, '"', '""') || '"'
           else p_value
         end;
$f$;

-- ═══ ٢) الطلبات ═══
create or replace function public.svc_admin_export_orders(p_from date default null, p_to date default null)
returns text language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v text; n int;
begin
  perform public.svc_require_permission('orders.read');

  select count(*) into n from public.svc_orders o
   where (p_from is null or o.created_at >= p_from::timestamptz)
     and (p_to is null or o.created_at < (p_to + 1)::timestamptz);

  select chr(65279) || 'كود الطلب,التاريخ,الحالة,الخدمة,القسم,المزوّد,المتفق,النهائي,المحصّل,طريقة التحصيل,المنطقة,تجريبي'
         || E'\r\n' ||
         coalesce(string_agg(
           public.svc_csv_escape(o.code) || ','
           || public.svc_csv_escape(to_char(o.created_at, 'YYYY-MM-DD HH24:MI')) || ','
           || public.svc_csv_escape(o.status) || ','
           || public.svc_csv_escape(s.name_ar) || ','
           || public.svc_csv_escape(c.name_ar) || ','
           || public.svc_csv_escape(p.display_name) || ','
           || public.svc_csv_escape(o.agreed_price::text) || ','
           || public.svc_csv_escape(o.final_price::text) || ','
           || public.svc_csv_escape(o.collected_amount::text) || ','
           || public.svc_csv_escape(o.collection_method) || ','
           || public.svc_csv_escape(coalesce(v.name_ar, a.name_ar)) || ','
           || case when o.is_test then 'نعم' else 'لا' end,
           E'\r\n' order by o.created_at desc), '')
    into v
    from public.svc_orders o
    left join public.svc_services s on s.id = o.service_id
    left join public.svc_categories c on c.id = o.category_id
    left join public.svc_providers p on p.id = o.provider_id
    left join public.svc_villages v on v.id = o.village_id
    left join public.svc_areas a on a.id = o.area_id
   where (p_from is null or o.created_at >= p_from::timestamptz)
     and (p_to is null or o.created_at < (p_to + 1)::timestamptz);

  perform public.svc_audit_write('export', 'orders', null, null,
    jsonb_build_object('from', p_from, 'to', p_to, 'rows', n, 'format', 'csv'),
    'تصدير تقرير الطلبات');

  return v;
end $f$;
revoke all on function public.svc_admin_export_orders(date, date) from public, anon;
grant execute on function public.svc_admin_export_orders(date, date) to authenticated;

-- ═══ ٣) العمولات ═══
create or replace function public.svc_admin_export_commissions(p_from date default null, p_to date default null)
returns text language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v text; n int;
begin
  perform public.svc_require_permission('finance.read');

  select count(*) into n from public.svc_commissions cm
   where (p_from is null or cm.created_at >= p_from::timestamptz)
     and (p_to is null or cm.created_at < (p_to + 1)::timestamptz);

  select chr(65279) || 'كود الشغلانة,كود الطلب,المزوّد,الوعاء,النسبة,العمولة,الحالة,تاريخ التحصيل,تاريخ الإنشاء'
         || E'\r\n' ||
         coalesce(string_agg(
           public.svc_csv_escape(j.code) || ','
           || public.svc_csv_escape(o.code) || ','
           || public.svc_csv_escape(p.display_name) || ','
           || public.svc_csv_escape(cm.base_amount::text) || ','
           || public.svc_csv_escape((cm.rate * 100)::text) || ','
           || public.svc_csv_escape(cm.amount::text) || ','
           || public.svc_csv_escape(cm.status) || ','
           || public.svc_csv_escape(to_char(cm.collected_at, 'YYYY-MM-DD HH24:MI')) || ','
           || public.svc_csv_escape(to_char(cm.created_at, 'YYYY-MM-DD HH24:MI')),
           E'\r\n' order by cm.created_at desc), '')
    into v
    from public.svc_commissions cm
    left join public.svc_jobs j on j.id = cm.job_id
    left join public.svc_orders o on o.id = cm.order_id
    left join public.svc_providers p on p.id = cm.provider_id
   where (p_from is null or cm.created_at >= p_from::timestamptz)
     and (p_to is null or cm.created_at < (p_to + 1)::timestamptz);

  perform public.svc_audit_write('export', 'commissions', null, null,
    jsonb_build_object('from', p_from, 'to', p_to, 'rows', n, 'format', 'csv'),
    'تصدير تقرير العمولات');

  return v;
end $f$;
revoke all on function public.svc_admin_export_commissions(date, date) from public, anon;
grant execute on function public.svc_admin_export_commissions(date, date) to authenticated;

-- ═══ ٤) التحصيل ═══
create or replace function public.svc_admin_export_collections(p_from date default null, p_to date default null)
returns text language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v text; n int;
begin
  perform public.svc_require_permission('finance.read');

  select count(*) into n from public.svc_collections c
   where (p_from is null or c.submitted_at >= p_from::timestamptz)
     and (p_to is null or c.submitted_at < (p_to + 1)::timestamptz);

  select chr(65279) || 'كود الطلب,المزوّد,المبلغ,الطريقة,الحالة,المصدر,المرجع,تاريخ التقديم,تجريبي'
         || E'\r\n' ||
         coalesce(string_agg(
           public.svc_csv_escape(o.code) || ','
           || public.svc_csv_escape(p.display_name) || ','
           || public.svc_csv_escape(c.amount::text) || ','
           || public.svc_csv_escape(c.method) || ','
           || public.svc_csv_escape(c.status) || ','
           || public.svc_csv_escape(to_jsonb(c)->>'source') || ','
           || public.svc_csv_escape(c.reference) || ','
           || public.svc_csv_escape(to_char(c.submitted_at, 'YYYY-MM-DD HH24:MI')) || ','
           || case when c.is_test then 'نعم' else 'لا' end,
           E'\r\n' order by c.submitted_at desc), '')
    into v
    from public.svc_collections c
    left join public.svc_orders o on o.id = c.order_id
    left join public.svc_providers p on p.id = c.provider_id
   where (p_from is null or c.submitted_at >= p_from::timestamptz)
     and (p_to is null or c.submitted_at < (p_to + 1)::timestamptz);

  perform public.svc_audit_write('export', 'collections', null, null,
    jsonb_build_object('from', p_from, 'to', p_to, 'rows', n, 'format', 'csv'),
    'تصدير تقرير التحصيل');

  return v;
end $f$;
revoke all on function public.svc_admin_export_collections(date, date) from public, anon;
grant execute on function public.svc_admin_export_collections(date, date) to authenticated;

-- ═══ ٥) تحقق حي ═══
do $$
declare
  adm uuid; plain uuid; v text; n int; v_err text; v_before int; v_after int; v_lines int;
begin
  begin
    select a.user_id into adm from public.svc_admins a where a.level = 'super' limit 1;
    select p.user_id into plain from public.svc_providers p where p.user_id is not null order by p.is_test, p.created_at limit 1;
    if adm is null or plain is null then raise exception 'فيكستشر ناقص'; end if;
    perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true);

    select count(*) into v_before from public.svc_audit where action = 'export';

    -- (أ) الطلبات: نص CSV سليم بعدد سطور = عدد الصفوف + الهيدر
    v := public.svc_admin_export_orders(null, null);
    select count(*) into n from public.svc_orders;
    if left(v, 1) <> chr(65279) then raise exception '(أ) مفيش BOM في أول الملف'; end if;
    if position('كود الطلب' in v) <> 2 then raise exception '(أ) الهيدر مش في مكانه'; end if;
    select count(*) into v_lines from regexp_split_to_table(v, E'\r\n') ln where btrim(ln) <> '';
    if v_lines <> n + 1 then
      raise exception '(أ) عدد السطور اللي فيها محتوى % بدل % (طلبات = %)', v_lines, n + 1, n;
    end if;

    -- (ب) العمولات والتحصيل بيرجعوا نص مش فاضي
    v := public.svc_admin_export_commissions(null, null);
    if v is null or length(v) < 20 then raise exception '(ب) تصدير العمولات فاضي'; end if;
    v := public.svc_admin_export_collections(null, null);
    if v is null or length(v) < 20 then raise exception '(ب) تصدير التحصيل فاضي'; end if;

    -- (ج) فلتر التاريخ بيقلّل الصفوف (فترة قديمة جدًا = هيدر بس)
    v := public.svc_admin_export_orders('2000-01-01', '2000-01-02');
    select count(*) into v_lines from regexp_split_to_table(v, E'\r\n') ln where btrim(ln) <> '';
    if v_lines <> 1 then raise exception '(ج) فلتر التاريخ مش شغّال: % سطر بدل هيدر واحد', v_lines; end if;

    -- (د) كل تصدير مسجّل في التدقيق
    select count(*) into v_after from public.svc_audit where action = 'export';
    if v_after - v_before <> 4 then raise exception '(د) التدقيق سجّل % تصدير بدل ٤', v_after - v_before; end if;

    -- (هـ) مستخدم عادي مايقدرش يصدّر
    perform set_config('request.jwt.claims', json_build_object('sub', plain, 'role', 'authenticated')::text, true);
    begin
      perform public.svc_admin_export_orders(null, null);
      raise exception '(هـ) التصدير اشتغل لمستخدم عادي';
    exception when others then
      if sqlerrm like '(هـ)%' then raise; end if;  -- الرفض هو المطلوب
    end;
    perform set_config('request.jwt.claims', '', true);

    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then v_err := sqlerrm; end if;
  end;

  if v_err is null then
    insert into _r138b values (40, 'تحقق حي', 'PASS',
      'CSV بـBOM وهيدر وعدد سطور مطابق · العمولات والتحصيل بيرجعوا بيانات · فلتر التاريخ شغّال · ٤ عمليات تصدير مسجلة في التدقيق · المستخدم العادي مرفوض');
  else
    insert into _r138b values (40, 'تحقق حي', 'FAIL', v_err);
  end if;
end $$;

do $$
declare n_pass int; n_fail int; n_other int;
begin
  select count(*) filter (where result = 'PASS'),
         count(*) filter (where result = 'FAIL'),
         count(*) filter (where result not in ('PASS','FAIL'))
    into n_pass, n_fail, n_other from _r138b;
  insert into _r138b values (90, 'النتيجة', case when n_fail = 0 then 'PASS' else 'FAIL' end,
    'نجح ' || n_pass || ' · فشل ' || n_fail || ' · معلومة ' || n_other);
end $$;

commit;

select item as "البند", result as "النتيجة", detail as "التفصيل" from _r138b order by ord;
