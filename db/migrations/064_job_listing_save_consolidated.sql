-- 064_job_listing_save_consolidated.sql
-- svc_admin_job_listing_save كانت موجودة أصلاً بتوقيع (p jsonb) لكن من غير تدقيق،
-- ومن غير is_test، وبتفوت على governorate/area/village في التحديث.
-- هنا بنجمّعها في توقيع واحد (p jsonb) — نفس التوقيع القديم، مفيش overload جديد —
-- ونقرأ السبب من p->>'reason'، وبنقبل المفتاحين employer/employer_name و phone/contact.

drop function if exists public.svc_admin_job_listing_save(jsonb, text);

create or replace function public.svc_admin_job_listing_save(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  j public.svc_job_listings;
  before_row jsonb;
  st text;
  v_employer text := coalesce(p->>'employer', p->>'employer_name');
  v_phone text := coalesce(p->>'contact', p->>'phone');
  v_reason text := nullif(btrim(coalesce(p->>'reason','')), '');
begin
  perform set_config('app.reason', coalesce(v_reason, ''), true);
  perform svc_require_permission('community.publish');

  st := coalesce(nullif(btrim(coalesce(p->>'status','')), ''), 'pending_review');
  if st not in ('pending_review','published','rejected','closed','expired') then
    raise exception 'حالة غير مسموحة: %', st using errcode = 'P0001';
  end if;

  if coalesce(p->>'id','') <> '' then
    select to_jsonb(x) into before_row from public.svc_job_listings x where x.id = (p->>'id')::uuid;
    if before_row is null then raise exception 'فرصة العمل مش موجودة' using errcode = 'P0001'; end if;
    update public.svc_job_listings set
      title = coalesce(p->>'title', title),
      employer_name = coalesce(v_employer, employer_name),
      phone = coalesce(v_phone, phone),
      description = coalesce(p->>'description', description),
      wage = coalesce((p->>'wage')::numeric, wage),
      wage_unit = coalesce(p->>'wage_unit', wage_unit),
      governorate_id = coalesce(nullif(p->>'governorate_id','')::uuid, governorate_id),
      area_id = coalesce(nullif(p->>'area_id','')::uuid, area_id),
      village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
      work_date = coalesce(nullif(p->>'work_date','')::date, work_date),
      seats = coalesce((p->>'seats')::int, seats),
      status = st,
      expires_at = coalesce(nullif(p->>'expires_at','')::timestamptz, expires_at),
      is_test = coalesce((p->>'is_test')::boolean, is_test),
      reviewed_by = auth.uid(), reviewed_at = now(),
      review_note = coalesce(p->>'note', review_note)
     where id = (p->>'id')::uuid returning * into j;
  else
    insert into public.svc_job_listings(title, employer_name, phone, description, wage, wage_unit,
      governorate_id, area_id, village_id, work_date, seats, status, posted_by, reviewed_by, reviewed_at,
      review_note, expires_at, is_test)
    values (coalesce(p->>'title','فرصة عمل'), v_employer, v_phone, p->>'description',
      (p->>'wage')::numeric, p->>'wage_unit',
      nullif(p->>'governorate_id','')::uuid, nullif(p->>'area_id','')::uuid, nullif(p->>'village_id','')::uuid,
      nullif(p->>'work_date','')::date, coalesce((p->>'seats')::int, 1), st, auth.uid(), auth.uid(), now(),
      p->>'note', nullif(p->>'expires_at','')::timestamptz, coalesce((p->>'is_test')::boolean, false))
    returning * into j;
  end if;

  perform public.svc_audit_write('job_listing_save', 'svc_job_listings', j.id::text, before_row, to_jsonb(j), v_reason);
  return jsonb_build_object('ok', true, 'id', j.id, 'status', j.status, 'is_test', j.is_test);
end $function$;

revoke all on function public.svc_admin_job_listing_save(jsonb) from public;
grant execute on function public.svc_admin_job_listing_save(jsonb) to authenticated;
