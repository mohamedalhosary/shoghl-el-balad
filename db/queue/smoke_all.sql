-- smoke_all.sql — فحص دخان سريع: بتنادي كل دالة جديدة مرة وتقول النتيجة
--
-- الغرض: بدل ما كل عيب يظهر في شاشة لوحة مختلفة، الملف ده بينادي كل دوال 072→096
-- مرة واحدة جوه ترانزاكشن واحدة ويعمل rollback. أي خطأ زي «column does not exist»
-- أو «syntax error» أو «function does not exist» بيبان هنا كله مرة واحدة.
--
-- **ده مش اختبار قبول.** FAIL هنا معناه «الدالة رمت استثناء» — اقرأ الرسالة:
--   * «column/relation does not exist» أو «syntax error» = عيب حقيقي في الدالة.
--   * رسالة عربية عن شرط عمل (مفيش منطقة، مش عندك صلاحية، الطلب مش موجود) = مش عيب.
--
-- مفيش أي كتابة بتفضل: كله جوه ترانزاكشن و rollback.
begin;

create temp table _smoke(n serial, fn text, kind text, ok boolean, err text) on commit drop;

do $smoke$
declare
  names text[] := array[
    'svc_admin_audit',
    'svc_admin_cancellations',
    'svc_admin_dashboard',
    'svc_admin_errors',
    'svc_admin_errors_summary',
    'svc_admin_finance_summary',
    'svc_admin_jobs',
    'svc_admin_local_posts_v2',
    'svc_admin_orders_no_quotes_report',
    'svc_admin_orders_range',
    'svc_admin_place_suggestions',
    'svc_admin_pricing_report',
    'svc_admin_pricing_review',
    'svc_admin_providers_per_area',
    'svc_admin_role_change_requests',
    'svc_area_open_status',
    'svc_areas_tree',
    'svc_areas_tree_audit',
    'svc_catalog_summary',
    'svc_catalog_v2',
    'svc_job_listings_feed',
    'svc_local_feed',
    'svc_my_cancellations',
    'svc_my_notifications_paged',
    'svc_my_place_suggestions',
    'svc_pricing_validate',
    'svc_profile_me_areas',
    'svc_profile_role',
    'svc_search_providers',
    'svc_search_services',
    'svc_service_stats',
    'svc_sports_feed'
  ];
  stmts text[] := array[
    'select public.svc_admin_audit()',
    'select public.svc_admin_cancellations()',
    'select public.svc_admin_dashboard()',
    'select public.svc_admin_errors()',
    'select public.svc_admin_errors_summary()',
    'select public.svc_admin_finance_summary()',
    'select public.svc_admin_jobs()',
    'select public.svc_admin_local_posts_v2()',
    'select public.svc_admin_orders_no_quotes_report()',
    'select public.svc_admin_orders_range()',
    'select public.svc_admin_place_suggestions()',
    'select public.svc_admin_pricing_report()',
    'select public.svc_admin_pricing_review()',
    'select public.svc_admin_providers_per_area()',
    'select public.svc_admin_role_change_requests()',
    'select public.svc_area_open_status()',
    'select public.svc_areas_tree()',
    'select public.svc_areas_tree_audit()',
    'select public.svc_catalog_summary()',
    'select public.svc_catalog_v2()',
    'select public.svc_job_listings_feed()',
    'select public.svc_local_feed()',
    'select public.svc_my_cancellations()',
    'select public.svc_my_notifications_paged()',
    'select public.svc_my_place_suggestions()',
    'select public.svc_pricing_validate()',
    'select public.svc_profile_me_areas()',
    'select public.svc_profile_role()',
    'select public.svc_search_providers()',
    'select public.svc_search_services()',
    'select public.svc_service_stats()',
    'select public.svc_sports_feed()'
  ];
  only_exists text[] := array[
    'svc_active_offers',
    'svc_admin_offer_save',
    'svc_admin_offer_stats',
    'svc_admin_restore',
    'svc_admin_role_change_review',
    'svc_admin_service_set_pricing',
    'svc_admin_user_roles',
    'svc_area_search',
    'svc_chat_price_guard',
    'svc_classify_pricing',
    'svc_cursor_make',
    'svc_cursor_parse',
    'svc_ensure_profile',
    'svc_local_post_get',
    'svc_offer_apply',
    'svc_offer_set_active',
    'svc_order_apply_offer',
    'svc_order_messages_paged',
    'svc_place_suggest',
    'svc_pricing_norm',
    'svc_provider_detail',
    'svc_provider_in_area',
    'svc_provider_in_village',
    'svc_provider_offer_save',
    'svc_push_kind_enabled',
    'svc_push_prefs_get',
    'svc_push_prefs_set',
    'svc_push_stats',
    'svc_register_role',
    'svc_request_role_change',
    'svc_require_customer',
    'svc_require_provider',
    'svc_require_role',
    'svc_role_canon',
    'svc_scope_area',
    'svc_scope_villages',
    'svc_service_availability'
  ];
  e text;
  i int;
begin
  -- الحساب التجريبي الأدمن الأعلى: عشان فحوص الصلاحيات تعدي
  perform set_config('request.jwt.claims',
    json_build_object('sub', '6157f60b-d18c-48a3-b189-a3d737cdee5d', 'role', 'authenticated')::text, true);

  for i in 1 .. coalesce(array_length(names, 1), 0) loop
    begin
      execute stmts[i];
      insert into _smoke(fn, kind, ok) values (names[i], 'call', true);
    exception when others then
      get stacked diagnostics e = message_text;
      insert into _smoke(fn, kind, ok, err) values (names[i], 'call', false, e);
    end;
  end loop;

  for i in 1 .. coalesce(array_length(only_exists, 1), 0) loop
    if exists (select 1 from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
                where ns.nspname = 'public' and p.proname = only_exists[i]) then
      insert into _smoke(fn, kind, ok) values (only_exists[i], 'exists', true);
    else
      insert into _smoke(fn, kind, ok, err) values (only_exists[i], 'exists', false, 'الدالة مش موجودة في القاعدة');
    end if;
  end loop;
end $smoke$;

select n, case when ok then 'PASS' else 'FAIL' end result, kind, fn, left(coalesce(err, ''), 160) err
  from _smoke order by ok, n;
select count(*) filter (where ok) passed, count(*) total,
       count(*) filter (where not ok) failed
  from _smoke;
rollback;
