-- 063_admin_jobs_filter_settings_contact_place_slug_reports.sql
-- الغرض:
--   1) svc_admin_jobs: كانت بتستثني is_test دايمًا فالشغلانات التجريبية مش بتظهر للوحة.
--      بقت تحترم svc_settings.hide_test_data زي باقي الشاشات.
--   2) svc_settings: أعمدة تواصل جديدة contact_email / contact_whatsapp / contact_address (13.10).
--   3) svc_admin_settings_patch: بتحفظ أعمدة التواصل + بترفض أي مفتاح مش معروف بخطأ واضح.
--   4) svc_admin_place_save: بتولّد slug من الاسم لو مش مبعوت، وبترجّع is_test في الرد.
--   5) svc_report_content: أي بلاغ من حساب is_test بيتعلّم is_test أوتوماتيك.
--   6) svc_admin_job_listing_save: دالة حفظ جديدة لفرص العمل + تدقيق قبل/بعد.

-- 1) svc_admin_jobs
create or replace function public.svc_admin_jobs(p_status text default 'all', p_limit integer default 100, p_offset integer default 0)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare hide_test boolean := coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false);
begin
  perform svc_require_permission('jobs.read');
  return coalesce((select jsonb_agg(t) from (
    select j.id, j.code, j.status, j.agreed_price, j.final_price, j.created_at, j.completed_at, j.is_test,
           o.code as order_code, o.description, o.address_text,
           pr.display_name as provider_name, pf.full_name as resident_name, pf.phone as resident_phone,
           (select c.amount from svc_commissions c where c.job_id = j.id) as commission,
           (select c.status from svc_commissions c where c.job_id = j.id) as commission_status
      from svc_jobs j
      join svc_orders o on o.id = j.order_id
      left join svc_providers pr on pr.id = j.provider_id
      left join svc_profiles pf on pf.user_id = j.resident_id
     where (p_status = 'all' or j.status = p_status)
       and (not hide_test or not j.is_test)
     order by j.created_at desc limit p_limit offset p_offset) t), '[]'::jsonb);
end $function$;

-- 2) أعمدة التواصل
alter table public.svc_settings add column if not exists contact_email text;
alter table public.svc_settings add column if not exists contact_whatsapp text;
alter table public.svc_settings add column if not exists contact_address text;

-- 3) svc_admin_settings_patch
create or replace function public.svc_admin_settings_patch(p jsonb, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  allowed text[] := array['provider_response_min','max_quote_targets','max_counters','max_orders_per_day',
                          'auto_review_hours','min_order_amount','hide_test_data','support_phone',
                          'marketplace_enabled','contact_email','contact_whatsapp','contact_address'];
  bad text[];
  before_row jsonb; after_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform svc_require_permission('settings.write');

  if p is null or jsonb_typeof(p) <> 'object' then
    raise exception 'لازم تبعت كائن JSON' using errcode = 'P0001';
  end if;

  select array_agg(k) into bad from jsonb_object_keys(p) k where k <> all (allowed);
  if bad is not null then
    raise exception 'مفاتيح غير معروفة: %', array_to_string(bad, ', ') using errcode = 'P0001';
  end if;

  select to_jsonb(s) into before_row from public.svc_settings s where s.id = 1;
  update public.svc_settings set
    provider_response_min = coalesce((p->>'provider_response_min')::int, provider_response_min),
    max_quote_targets     = coalesce((p->>'max_quote_targets')::int, max_quote_targets),
    max_counters          = coalesce((p->>'max_counters')::int, max_counters),
    max_orders_per_day    = coalesce((p->>'max_orders_per_day')::int, max_orders_per_day),
    auto_review_hours     = coalesce((p->>'auto_review_hours')::int, auto_review_hours),
    min_order_amount      = coalesce((p->>'min_order_amount')::numeric, min_order_amount),
    hide_test_data        = coalesce((p->>'hide_test_data')::boolean, hide_test_data),
    marketplace_enabled   = coalesce((p->>'marketplace_enabled')::boolean, marketplace_enabled),
    support_phone         = coalesce(p->>'support_phone', support_phone),
    contact_email         = coalesce(p->>'contact_email', contact_email),
    contact_whatsapp      = coalesce(p->>'contact_whatsapp', contact_whatsapp),
    contact_address       = coalesce(p->>'contact_address', contact_address),
    updated_at = now()
  where id = 1 returning to_jsonb(svc_settings) into after_row;

  perform public.svc_audit_write('settings_patch', 'svc_settings', '1', before_row, after_row, p_reason);
  return after_row;
end $function$;

-- 4) svc_admin_place_save
create or replace function public.svc_admin_place_save(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare lvl text := p->>'level'; rid uuid; tst boolean; sl text; rtest boolean;
begin
  perform svc_require_permission('places.write');
  tst := coalesce((p->>'is_test')::boolean, false);
  -- slug من الاسم لو مش مبعوت
  sl := nullif(btrim(coalesce(p->>'slug','')), '');
  if sl is null then
    sl := lower(regexp_replace(btrim(coalesce(p->>'name_ar','')), '\s+', '-', 'g'));
    sl := regexp_replace(sl, '[^[:alnum:]\u0600-\u06FF_-]', '', 'g');
    if sl = '' or sl is null then sl := 'place-' || substr(gen_random_uuid()::text,1,8); end if;
  end if;

  if lvl = 'governorate' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_governorates(slug, name_ar, is_active, sort)
      values (sl, p->>'name_ar', coalesce((p->>'is_active')::boolean,true), coalesce((p->>'sort')::int,0)) returning id into rid;
    else
      update svc_governorates set name_ar = coalesce(p->>'name_ar', name_ar), slug = coalesce(nullif(btrim(coalesce(p->>'slug','')),''), slug),
        is_active = coalesce((p->>'is_active')::boolean, is_active), sort = coalesce((p->>'sort')::int, sort)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
    select is_active into rtest from svc_governorates where id = rid;
  elsif lvl = 'area' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_areas(governorate_id, kind, slug, name_ar, parent_area_id, lat, lng, is_active, is_open, sort, is_test)
      values ((p->>'governorate_id')::uuid, coalesce(p->>'kind','city'), sl, p->>'name_ar',
              nullif(p->>'parent_area_id','')::uuid, (p->>'lat')::numeric, (p->>'lng')::numeric,
              coalesce((p->>'is_active')::boolean,true), coalesce((p->>'is_open')::boolean,true),
              coalesce((p->>'sort')::int,0), tst) returning id into rid;
    else
      update svc_areas set name_ar = coalesce(p->>'name_ar', name_ar), kind = coalesce(p->>'kind', kind),
        slug = coalesce(nullif(btrim(coalesce(p->>'slug','')),''), slug),
        parent_area_id = coalesce(nullif(p->>'parent_area_id','')::uuid, parent_area_id),
        is_active = coalesce((p->>'is_active')::boolean, is_active), is_open = coalesce((p->>'is_open')::boolean, is_open),
        sort = coalesce((p->>'sort')::int, sort), lat = coalesce((p->>'lat')::numeric, lat), lng = coalesce((p->>'lng')::numeric, lng),
        is_test = coalesce((p->>'is_test')::boolean, is_test)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
    select is_test into rtest from svc_areas where id = rid;
  elsif lvl = 'village' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_villages(area_id, kind, slug, name_ar, parent_village_id, lat, lng, is_active, is_open, sort, is_test)
      values ((p->>'area_id')::uuid, coalesce(p->>'kind','village'), sl, p->>'name_ar',
              nullif(p->>'parent_village_id','')::uuid, (p->>'lat')::numeric, (p->>'lng')::numeric,
              coalesce((p->>'is_active')::boolean,true), coalesce((p->>'is_open')::boolean,true),
              coalesce((p->>'sort')::int,0), tst) returning id into rid;
    else
      update svc_villages set name_ar = coalesce(p->>'name_ar', name_ar), kind = coalesce(p->>'kind', kind),
        slug = coalesce(nullif(btrim(coalesce(p->>'slug','')),''), slug),
        parent_village_id = coalesce(nullif(p->>'parent_village_id','')::uuid, parent_village_id),
        is_active = coalesce((p->>'is_active')::boolean, is_active), is_open = coalesce((p->>'is_open')::boolean, is_open),
        sort = coalesce((p->>'sort')::int, sort), lat = coalesce((p->>'lat')::numeric, lat), lng = coalesce((p->>'lng')::numeric, lng),
        is_test = coalesce((p->>'is_test')::boolean, is_test)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
    select is_test into rtest from svc_villages where id = rid;
  else
    raise exception 'مستوى غير معروف: %', lvl using errcode = 'P0001';
  end if;
  return jsonb_build_object('ok', true, 'id', rid, 'slug', sl, 'is_test', coalesce(rtest, false));
end $function$;

-- 5) svc_report_content — بلاغ من حساب is_test بيتعلّم is_test
drop function if exists public.svc_report_content(text, uuid, text, text);
create or replace function public.svc_report_content(
  p_target_type text, p_target_id uuid, p_reason_code text, p_body text
) returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare r public.svc_reports; uid uuid := auth.uid(); tst boolean;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  if p_target_type not in ('provider','post','listing','job_listing','review','order') then
    raise exception 'نوع هدف غير معروف: %', p_target_type using errcode = 'P0001';
  end if;
  if coalesce(btrim(p_reason_code), '') = '' then
    raise exception 'سبب البلاغ مطلوب' using errcode = 'P0001';
  end if;
  select coalesce(is_test, false) into tst from public.svc_profiles where user_id = uid;
  insert into public.svc_reports(reporter_id, target_type, target_id, reason_code, body, is_test)
  values (uid, p_target_type, p_target_id, p_reason_code, p_body, coalesce(tst, false))
  returning * into r;
  perform public.svc_audit_write('report_create', 'svc_reports', r.id::text, null, to_jsonb(r), null);
  return to_jsonb(r);
end $function$;

-- 6) svc_admin_job_listing_save
create or replace function public.svc_admin_job_listing_save(p jsonb, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare j public.svc_job_listings; before_row jsonb; st text;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform svc_require_permission('community.publish');

  st := coalesce(nullif(btrim(coalesce(p->>'status','')), ''), 'published');
  if st not in ('pending_review','published','rejected','closed','expired') then
    raise exception 'حالة غير مسموحة: %', st using errcode = 'P0001';
  end if;

  if coalesce(p->>'id','') <> '' then
    select to_jsonb(x) into before_row from public.svc_job_listings x where x.id = (p->>'id')::uuid;
    if before_row is null then raise exception 'فرصة العمل مش موجودة' using errcode = 'P0001'; end if;
    update public.svc_job_listings set
      title = coalesce(p->>'title', title),
      employer_name = coalesce(p->>'employer', employer_name),
      phone = coalesce(p->>'contact', phone),
      description = coalesce(p->>'description', description),
      wage = coalesce((p->>'wage')::numeric, wage),
      wage_unit = coalesce(p->>'wage_unit', wage_unit),
      governorate_id = coalesce(nullif(p->>'governorate_id','')::uuid, governorate_id),
      area_id = coalesce(nullif(p->>'area_id','')::uuid, area_id),
      village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
      work_date = coalesce((p->>'work_date')::date, work_date),
      seats = coalesce((p->>'seats')::int, seats),
      status = st,
      expires_at = coalesce((p->>'expires_at')::timestamptz, expires_at),
      is_test = coalesce((p->>'is_test')::boolean, is_test),
      reviewed_by = auth.uid(), reviewed_at = now(),
      review_note = coalesce(p->>'note', review_note)
     where id = (p->>'id')::uuid returning * into j;
  else
    insert into public.svc_job_listings(title, employer_name, phone, description, wage, wage_unit,
      governorate_id, area_id, village_id, work_date, seats, status, posted_by, reviewed_by, reviewed_at,
      review_note, expires_at, is_test)
    values (coalesce(p->>'title','فرصة عمل'), p->>'employer', p->>'contact', p->>'description',
      (p->>'wage')::numeric, p->>'wage_unit',
      nullif(p->>'governorate_id','')::uuid, nullif(p->>'area_id','')::uuid, nullif(p->>'village_id','')::uuid,
      (p->>'work_date')::date, coalesce((p->>'seats')::int, 1), st, auth.uid(), auth.uid(), now(),
      p->>'note', (p->>'expires_at')::timestamptz, coalesce((p->>'is_test')::boolean, false))
    returning * into j;
  end if;

  perform public.svc_audit_write('job_listing_save', 'svc_job_listings', j.id::text, before_row, to_jsonb(j), p_reason);
  return to_jsonb(j);
end $function$;

revoke all on function public.svc_admin_job_listing_save(jsonb, text) from public;
grant execute on function public.svc_admin_job_listing_save(jsonb, text) to authenticated;
