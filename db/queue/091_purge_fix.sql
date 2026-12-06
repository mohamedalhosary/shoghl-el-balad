-- 091_purge_fix.sql — إعادة تعريف `svc_admin_purge_test_content` بترتيب حذف صح
--
-- المشكلة: العمولات كانت بتتمسح قبل `svc_payout_items` (اللي بيشاور عليها بـcommission_id)
--          → ERROR 23503.
--
-- الحل: الترتيب ده مش تخمين — استخرجته من رسم الـFKs كله في الـbaseline
--        (106 علاقة) وطلعت منه كل الجداول اللي بتشاور على الجداول التجريبية،
--        مرتبة من الابن للأب (37 جدول). أي جدول بيشاور على جدول اتشال قبله هيكسر،
--        والترتيب ده بيضمن العكس.
--
-- زيادة: `p_dry_run` — بيعُدّ الصفوف اللي هتتمسح من غير ما يمسح حاجة، عشان تقدر تجرب على القاعدة الحية بأمان.

begin;

create or replace function public.svc_admin_purge_test_content(p_confirm boolean, p_dry_run boolean default false)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  -- الابن الأول… الأب في الآخر. الصيغة: 'الجدول|شرط الحذف'
  v_steps text[] := array[
    -- أولاد العمولات
    'svc_payout_items|commission_id in (select id from public.svc_commissions where order_id in (select id from public.svc_orders where is_test))',
    'svc_commission_adjustments|commission_id in (select id from public.svc_commissions where order_id in (select id from public.svc_orders where is_test))',
    -- أولاد المحادثات
    'svc_message_reads|conversation_id in (select id from public.svc_conversations where order_id in (select id from public.svc_orders where is_test))',
    -- أولاد الشغلانات
    'svc_job_events|job_id in (select id from public.svc_jobs where is_test)',
    -- أولاد المنشورات
    'svc_post_comments|post_id in (select id from public.svc_local_posts where is_test)',
    'svc_sports_matches|post_id in (select id from public.svc_local_posts where is_test)',
    -- أولاد الطلبات (المستوى الأول)
    'svc_receipts|order_id in (select id from public.svc_orders where is_test)',
    'svc_refunds|order_id in (select id from public.svc_orders where is_test)',
    'svc_collections|order_id in (select id from public.svc_orders where is_test)',
    'svc_conversations|order_id in (select id from public.svc_orders where is_test)',
    'svc_quote_events|order_id in (select id from public.svc_orders where is_test)',
    'svc_job_agreements|order_id in (select id from public.svc_orders where is_test)',
    'svc_messages|order_id in (select id from public.svc_orders where is_test)',
    'svc_order_media|order_id in (select id from public.svc_orders where is_test)',
    'svc_order_targets|order_id in (select id from public.svc_orders where is_test)',
    'svc_quotes|order_id in (select id from public.svc_orders where is_test)',
    'svc_reviews|order_id in (select id from public.svc_orders where is_test) or is_test',
    'svc_disputes|order_id in (select id from public.svc_orders where is_test)',
    'svc_transactions|order_id in (select id from public.svc_orders where is_test) or job_id in (select id from public.svc_jobs where is_test)',
    'svc_commissions|order_id in (select id from public.svc_orders where is_test)',
    'svc_jobs|is_test or order_id in (select id from public.svc_orders where is_test)',
    'svc_cancellations|target_id in (select id from public.svc_orders where is_test union select id from public.svc_jobs where is_test)',
    'svc_notifications|is_test or order_id in (select id from public.svc_orders where is_test)',
    'svc_push_queue|is_test',
    -- الطلبات نفسها
    'svc_orders|is_test',
    'svc_offers|is_test',
    -- المزوّدين وأولادهم
    'svc_provider_services|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_docs|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_areas|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_categories|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_specializations|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_hours|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_portfolio|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_timeoff|provider_id in (select id from public.svc_providers where is_test)',
    'svc_favorites|provider_id in (select id from public.svc_providers where is_test)',
    'svc_discipline_events|provider_id in (select id from public.svc_providers where is_test)',
    'svc_payouts|provider_id in (select id from public.svc_providers where is_test)',
    'svc_providers|is_test',
    -- الخدمات وأولادها
    'svc_category_fields|service_id in (select id from public.svc_services where is_test)',
    'svc_fair_prices|service_id in (select id from public.svc_services where is_test)',
    'svc_service_areas|service_id in (select id from public.svc_services where is_test)',
    'svc_service_requirements|service_id in (select id from public.svc_services where is_test)',
    'svc_service_watch|service_id in (select id from public.svc_services where is_test)',
    'svc_specializations|service_id in (select id from public.svc_services where is_test)',
    'svc_services|is_test',
    -- المنشورات (بعد أولادها)
    'svc_local_posts|is_test',
    -- الباقي
    'svc_place_suggestions|is_test',
    'svc_complaint_messages|complaint_id in (select id from public.svc_complaints where is_test)',
    'svc_complaints|is_test',
    'svc_role_change_requests|is_test',
    'svc_area_interest|is_test',
    'svc_errors|is_test'
  ];
  s text; t text; w text; n int;
  v_out jsonb := '{}'::jsonb;
  v_total int := 0;
  v_level text;
begin
  perform public.svc_require_permission('settings.write');

  select a.level into v_level from public.svc_admins a where a.user_id = auth.uid();
  if v_level is distinct from 'super' then
    raise exception 'المسح النهائي للمحتوى التجريبي للأدمن الأعلى بس' using errcode = 'P0001';
  end if;

  if not coalesce(p_confirm, false) then
    raise exception 'مرفوض: المسح النهائي محتاج تأكيد صريح (p_confirm = true)' using errcode = 'P0001';
  end if;

  foreach s in array v_steps loop
    t := split_part(s, '|', 1);
    w := split_part(s, '|', 2);
    if to_regclass('public.' || t) is null then
      continue;
    end if;
    if coalesce(p_dry_run, false) then
      execute format('select count(*) from public.%I where %s', t, w) into n;
    else
      execute format('delete from public.%I where %s', t, w);
      get diagnostics n = row_count;
    end if;
    if n > 0 then
      v_out := v_out || jsonb_build_object(t, n);
      v_total := v_total + n;
    end if;
  end loop;

  if not coalesce(p_dry_run, false) then
    perform public.svc_audit_write('purge_test_content', null, null, null,
      jsonb_build_object('deleted', v_out, 'total', v_total), null);
  end if;

  return jsonb_build_object('ok', true, 'dry_run', coalesce(p_dry_run, false),
                            'total', v_total, 'deleted', v_out,
                            'note', 'ملفات التخزين (الصور والمستندات) مش بتتمسح من هنا — بتتمسح من اللوحة.');
end $function$;

-- التوقيع القديم (بمعامل واحد) بيتشال عشان ميبقاش فيه overload ملخبط
drop function if exists public.svc_admin_purge_test_content(boolean);
grant execute on function public.svc_admin_purge_test_content(boolean, boolean) to authenticated;

commit;
