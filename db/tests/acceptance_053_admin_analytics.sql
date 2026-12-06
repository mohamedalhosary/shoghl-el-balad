-- acceptance_053_admin_analytics.sql — تحليلات الأدمن. كله rollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_admin uuid; v_res uuid; r jsonb; r2 jsonb; t text; n int; k text; leak text;
begin
  select coalesce((select user_id from public.svc_admins where user_id='6157f60b-d18c-48a3-b189-a3d737cdee5d'),
                  (select user_id from public.svc_admins order by user_id limit 1)) into v_admin;
  select user_id into v_res from public.svc_profiles where role='resident' order by user_id limit 1;

  perform set_config('request.jwt.claims', json_build_object('sub',v_admin,'role','authenticated')::text, true);

  -- 01 الاستدعاء الأساسي
  begin
    r := public.svc_admin_analytics();
    perform pg_temp.chk('01 admin call ok', (r->>'ok')::boolean, 'from='||(r->>'from')||' to='||(r->>'to'));
  exception when others then perform pg_temp.chk('01 admin call ok', false, sqlerrm); end;

  -- 02 كل المجموعات موجودة
  select string_agg(x, ',') into t from unnest(array['users','providers_by_area','requests','offers','jobs','disputes','timing','money','provider_activity']) x
   where not (r ? x);
  perform pg_temp.chk('02 all sections present', t is null, coalesce(t,'all present'));

  -- 03 المعدلات بين 0 و1
  perform pg_temp.chk('03 rates in range',
    (r->'requests'->>'cancellation_rate')::numeric between 0 and 1
    and (r->'offers'->>'conversion_rate')::numeric between 0 and 1
    and (r->'offers'->>'acceptance_rate')::numeric between 0 and 1
    and (r->'jobs'->>'completion_rate')::numeric between 0 and 1
    and (r->'disputes'->>'rate')::numeric between 0 and 1,
    (r->'requests'->>'cancellation_rate')||'/'||(r->'offers'->>'conversion_rate')||'/'||(r->'jobs'->>'completion_rate'));

  -- 04 الفلوس أرقام
  perform pg_temp.chk('04 money numeric',
    jsonb_typeof(r->'money'->'commission_due') = 'number' and jsonb_typeof(r->'money'->'collected_service_value') = 'number',
    (r->'money')::text);

  -- 05 فترة مستقبلية = أصفار
  r2 := public.svc_admin_analytics(now() + interval '10 days', now() + interval '20 days');
  perform pg_temp.chk('05 future period empty', (r2->'requests'->>'total')::int = 0 and (r2->'offers'->>'total')::int = 0,
    (r2->'requests'->>'total')||'/'||(r2->'offers'->>'total'));

  -- 06 الفترة الحالية بترجع نفس أرقام الجدول
  perform pg_temp.chk('06 total matches table',
    (r->'requests'->>'total')::int = (select count(*) from public.svc_orders where created_at between (r->>'from')::timestamptz and (r->>'to')::timestamptz),
    (r->'requests'->>'total')||' vs '||(select count(*) from public.svc_orders where created_at between (r->>'from')::timestamptz and (r->>'to')::timestamptz)::text);

  -- 07 مفيش داتا شخصية: ولا اسم مستخدم ولا رقم تليفون
  select count(*) into n from public.svc_profiles p
   where coalesce(p.full_name,'') <> '' and position(p.full_name in r::text) > 0;
  perform pg_temp.chk('07 no personal names', n = 0, n::text||' matches');
  select count(*) into n from public.svc_profiles p
   where coalesce(p.phone,'') <> '' and position(p.phone in r::text) > 0;
  perform pg_temp.chk('08 no phone numbers', n = 0, n::text||' matches');

  -- 09 الأماكن والأقسام أسماء عامة
  perform pg_temp.chk('09 places are array', jsonb_typeof(r->'requests'->'by_place') = 'array', jsonb_typeof(r->'requests'->'by_place'));
  perform pg_temp.chk('10 categories are array', jsonb_typeof(r->'requests'->'by_category') = 'array', jsonb_typeof(r->'requests'->'by_category'));

  -- 11 فترة مقلوبة مرفوضة
  begin
    r2 := public.svc_admin_analytics(now(), now() - interval '1 day');
    perform pg_temp.chk('11 reversed period rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('11 reversed period rejected', true, sqlerrm); end;

  -- 12 مواطن عادي ممنوع
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  begin
    r2 := public.svc_admin_analytics();
    perform pg_temp.chk('12 non-admin rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('12 non-admin rejected', true, sqlerrm); end;
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
