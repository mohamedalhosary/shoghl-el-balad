-- 088_admin_local_posts_and_purge.sql — إصلاحات لوحة الإدارة (البند ٥)
--
-- ١) `is_test` في المنشورات: الدالة الأصلية `svc_admin_local_post_save(p jsonb)` **مش موجودة عندي**
--    (جاية من 043–058 على الحي)، فمش هعيد كتابتها على العميان. عملت `svc_admin_local_post_save_v2`
--    بتحفظ `is_test` وبترفض القيم الغلط، واللوحة تحوّل عليها. لو محمد بعتلي تعريف الدالة الأصلية
--    أدمجها في نفس الاسم.
-- ٢) `svc_admin_local_posts_v2` بترجّع `body` و`area_id` و`is_test` (وأكتر) — دالة جديدة،
--    والأصلية زي ما هي.
-- ٣) `svc_admin_purge_test_content(p_confirm boolean)` — مسح نهائي للمحتوى التجريبي بترانزاكشن واحدة.
--
-- مفيش دالة موجودة اتغيّر توقيعها أو شكل ردّها.

begin;

-- ---------------------------------------------------------------------------
-- ١) حفظ منشور محلي (بحفظ is_test)
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_local_post_save_v2(p jsonb, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  v_id uuid := nullif(btrim(coalesce(p->>'id', '')), '')::uuid;
  v_kind text := nullif(btrim(coalesce(p->>'kind', '')), '');
  v_title text := btrim(coalesce(p->>'title', ''));
  v_status text := coalesce(nullif(btrim(coalesce(p->>'status', '')), ''), 'draft');
  v_scope text := coalesce(nullif(btrim(coalesce(p->>'audience_scope', '')), ''), 'area');
  v_before jsonb;
begin
  perform public.svc_require_permission('community.write');

  if v_title = '' then
    raise exception 'عنوان المنشور مطلوب' using errcode = 'P0001';
  end if;
  if v_kind is null or v_kind not in ('news','announcement','event','alert','sports','initiative','match_result') then
    raise exception 'نوع المنشور غير معروف: %', coalesce(v_kind, '(فاضي)') using errcode = 'P0001';
  end if;
  if v_status not in ('draft','pending_review','published','rejected','archived') then
    raise exception 'حالة المنشور غير معروفة: %', v_status using errcode = 'P0001';
  end if;
  if v_scope not in ('country','governorate','area','village') then
    raise exception 'نطاق الجمهور غير معروف: %', v_scope using errcode = 'P0001';
  end if;

  if v_id is not null then
    select to_jsonb(x) into v_before from public.svc_local_posts x where x.id = v_id;
    if v_before is null then
      return jsonb_build_object('ok', false, 'error', 'not_found');
    end if;
    update public.svc_local_posts
       set kind = v_kind,
           title = v_title,
           body = coalesce(nullif(p->>'body', ''), body),
           media = coalesce(p->'media', media),
           governorate_id = coalesce(nullif(p->>'governorate_id','')::uuid, governorate_id),
           area_id = coalesce(nullif(p->>'area_id','')::uuid, area_id),
           village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
           audience_scope = v_scope,
           status = v_status,
           publish_at = coalesce(nullif(p->>'publish_at','')::timestamptz, publish_at),
           expires_at = coalesce(nullif(p->>'expires_at','')::timestamptz, expires_at),
           is_pinned = coalesce((p->>'is_pinned')::boolean, is_pinned),
           comments_enabled = coalesce((p->>'comments_enabled')::boolean, comments_enabled),
           is_test = coalesce((p->>'is_test')::boolean, is_test),
           updated_at = now()
     where id = v_id;
  else
    insert into public.svc_local_posts(kind, title, body, media, governorate_id, area_id, village_id,
                                       audience_scope, status, publish_at, expires_at, is_pinned,
                                       comments_enabled, is_test, author_id, created_by)
    values (v_kind, v_title, nullif(p->>'body',''), coalesce(p->'media','[]'::jsonb),
            nullif(p->>'governorate_id','')::uuid, nullif(p->>'area_id','')::uuid, nullif(p->>'village_id','')::uuid,
            v_scope, v_status,
            nullif(p->>'publish_at','')::timestamptz, nullif(p->>'expires_at','')::timestamptz,
            coalesce((p->>'is_pinned')::boolean, false),
            coalesce((p->>'comments_enabled')::boolean, false),
            coalesce((p->>'is_test')::boolean, false),
            uid, uid)
    returning id into v_id;
  end if;

  perform public.svc_audit_write('local_post_save', 'svc_local_posts', v_id::text, v_before,
    (select to_jsonb(x) from public.svc_local_posts x where x.id = v_id), nullif(btrim(coalesce(p_reason,'')), ''));

  return (select jsonb_build_object('ok', true, 'post_id', x.id, 'status', x.status,
                                    'is_test', x.is_test, 'area_id', x.area_id, 'body', x.body)
            from public.svc_local_posts x where x.id = v_id);
end $function$;

-- ---------------------------------------------------------------------------
-- ٢) قايمة المنشورات للوحة (بعمود body و area_id و is_test)
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_local_posts_v2(
  p_status text default 'all',
  p_limit integer default 100,
  p_offset integer default 0
)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  perform public.svc_require_permission('community.read');
  return coalesce((select jsonb_agg(t order by t.created_at desc) from (
    select x.id, x.kind, x.title, x.body, x.media, x.status, x.audience_scope,
           x.governorate_id, x.area_id, x.village_id, x.is_test, x.is_pinned,
           x.comments_enabled, x.publish_at, x.expires_at, x.created_at, x.updated_at, x.views,
           g.name_ar as governorate_name, a.name_ar as area_name, v.name_ar as village_name,
           pf.full_name as author_name
      from public.svc_local_posts x
      left join public.svc_governorates g on g.id = x.governorate_id
      left join public.svc_areas a on a.id = x.area_id
      left join public.svc_villages v on v.id = x.village_id
      left join public.svc_profiles pf on pf.user_id = x.author_id
     where (p_status is null or p_status = 'all' or x.status = p_status)
     order by x.created_at desc
     limit greatest(coalesce(p_limit, 100), 1) offset greatest(coalesce(p_offset, 0), 0)) t), '[]'::jsonb);
end $function$;

-- ---------------------------------------------------------------------------
-- ٣) مسح نهائي للمحتوى التجريبي
--    بترفض من غير تأكيد صريح، وبتحتاج صلاحية settings.write + أدمن مستوى super.
--    بتمسح من الجداول الابن للأب بترتيب آمن، وبترجّع عدد الصفوف لكل جدول.
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_purge_test_content(p_confirm boolean)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_steps text[] := array[
    'svc_messages|order_id in (select id from public.svc_orders where is_test)',
    'svc_quotes|order_id in (select id from public.svc_orders where is_test)',
    'svc_reviews|order_id in (select id from public.svc_orders where is_test) or is_test',
    'svc_disputes|order_id in (select id from public.svc_orders where is_test)',
    'svc_cancellations|target_id in (select id from public.svc_orders where is_test union select id from public.svc_jobs where is_test)',
    'svc_commissions|order_id in (select id from public.svc_orders where is_test)',
    'svc_transactions|order_id in (select id from public.svc_orders where is_test)',
    'svc_push_queue|is_test',
    'svc_notifications|is_test',
    'svc_jobs|is_test or order_id in (select id from public.svc_orders where is_test)',
    'svc_orders|is_test',
    'svc_offers|is_test',
    'svc_provider_services|provider_id in (select id from public.svc_providers where is_test)',
    'svc_provider_docs|provider_id in (select id from public.svc_providers where is_test)',
    'svc_providers|is_test',
    'svc_services|is_test',
    'svc_local_posts|is_test',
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
    execute format('delete from public.%I where %s', t, w);
    get diagnostics n = row_count;
    if n > 0 then
      v_out := v_out || jsonb_build_object(t, n);
      v_total := v_total + n;
    end if;
  end loop;

  perform public.svc_audit_write('purge_test_content', null, null, null,
    jsonb_build_object('deleted', v_out, 'total', v_total), null);

  return jsonb_build_object('ok', true, 'total', v_total, 'deleted', v_out,
                            'note', 'ملفات التخزين (الصور والمستندات) مش بتتمسح من هنا — بتتمسح من اللوحة.');
end $function$;

grant execute on function public.svc_admin_local_post_save_v2(jsonb, text) to authenticated;
grant execute on function public.svc_admin_local_posts_v2(text, integer, integer) to authenticated;
grant execute on function public.svc_admin_purge_test_content(boolean) to authenticated;

commit;
