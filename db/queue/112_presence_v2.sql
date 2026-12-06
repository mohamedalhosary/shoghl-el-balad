-- 112_presence.sql — الحضور: آخر ظهور + متاح/مشغول
--
-- **الاسم 112 مش 111** لأن `111` محجوز لملف تغطية المراكز (`111_coverage_tables.sql`).
-- لو عايزه 111 بالاسم قوللي وأغيّره، بس ساعتها يبقى فيه ملفين برقم واحد.
--
-- اللي بيعمله:
--   ١. عمود `svc_profiles.last_seen` — `add column if not exists`، مفيش أي تغيير على جداول تانية.
--   ٢. `svc_heartbeat()` — بتحدّث `last_seen` للنداء الحالي، بحد أقصى كتابة كل ٣٠ ثانية للمستخدم.
--   ٣. `svc_peer_presence(p_other)` — بترجّع `last_seen` و`is_online` (آخر دقيقتين)،
--      **بس** لو فيه طلب مشترك بين الاتنين. غير كده بترفض برسالة.
--   ٤. فهرس على `last_seen`.
--
-- الخصوصية: `svc_profiles` سياستها `user_id = auth.uid() or svc_is_admin()` — يعني العمود
-- مابيتقراش مباشرة من حد تاني أبدًا؛ القراءة الوحيدة لبيانات حد تاني هي `svc_peer_presence`
-- وبعد فحص الطلب المشترك.

begin;

-- ═══ ١) العمود والفهرس ═══
alter table public.svc_profiles add column if not exists last_seen timestamptz;
create index if not exists svc_profiles_last_seen_idx on public.svc_profiles(last_seen desc);

-- ═══ ٢) الهارتبيت ═══
create or replace function public.svc_heartbeat()
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  ts timestamptz;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  -- مفيش كتابة أكتر من مرة كل ٣٠ ثانية لنفس المستخدم
  update public.svc_profiles
     set last_seen = now()
   where user_id = uid
     and (last_seen is null or last_seen < now() - interval '30 seconds')
  returning last_seen into ts;
  if ts is null then
    select last_seen into ts from public.svc_profiles where user_id = uid;
  end if;
  if ts is null then raise exception 'الملف الشخصي مش موجود' using errcode = 'P0001'; end if;
  return jsonb_build_object('ok', true, 'last_seen', ts);
end $function$;

-- ═══ ٣) حالة الطرف التاني — بطلب **شغال** مشترك بس ═══
-- قرار محمد ٦ ديسمبر: بعد ما الشغلانة تخلص أو تتلغي مفيش سبب إن حد يشوف التاني.
-- «شغال» = من لحظة ما الطلب يتنشر للمزوّدين لحد تأكيد الإتمام، ومعاه النزاع المفتوح.
-- (مش draft لأن مالوش مزوّد، ومش completed/cancelled/expired.)
create or replace function public.svc_peer_presence(p_other uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  ts timestamptz;
  shared boolean;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  if p_other is null then raise exception 'حدّد المستخدم' using errcode = 'P0001'; end if;

  if p_other <> uid then
    if not exists (select 1 from public.svc_profiles where user_id = p_other) then
      raise exception 'المستخدم مش موجود' using errcode = 'P0001';
    end if;
    select exists (
      select 1
        from public.svc_orders o
        join public.svc_providers p on p.id = o.provider_id
       where o.status in ('sent','quoted','agreed','on_way','arrived','started','provider_done','disputed')
         and ((o.resident_id = uid and p.user_id = p_other)
           or (o.resident_id = p_other and p.user_id = uid))
    ) into shared;
    if not coalesce(shared, false) then
      raise exception 'مالكش صلاحية تشوف حالة الشخص ده — مفيش طلب مشترك بينكم' using errcode = 'P0001';
    end if;
  end if;

  select last_seen into ts from public.svc_profiles where user_id = p_other;
  return jsonb_build_object(
    'ok', true,
    'user_id', p_other,
    'last_seen', ts,
    'is_online', coalesce(ts > now() - interval '2 minutes', false)
  );
end $function$;

grant execute on function public.svc_heartbeat() to authenticated;
grant execute on function public.svc_peer_presence(uuid) to authenticated;
revoke all on function public.svc_heartbeat() from public;
revoke all on function public.svc_peer_presence(uuid) from public;

-- ═══ بلوك تحقق ═══
do $$
declare
  u uuid := '11111111-1111-1111-1111-111111111101';
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  sid uuid; vid uuid; p1 uuid; u1 uuid;
  minamt numeric; o jsonb; oid uuid; q jsonb; qa uuid; r jsonb; err text;
begin
  begin
    update public.svc_settings set max_orders_per_day = 100 where id = 1;
    select coalesce(min_order_amount,150) into minamt from public.svc_settings where id = 1;
    select sv.id into sid from public.svc_services sv
      join public.svc_categories c on c.id = sv.category_id
     where sv.is_active and c.status = 'active' order by sv.name_ar limit 1;
    select v.id into vid from public.svc_villages v
      join public.svc_areas a on a.id = v.area_id
     where v.is_active and a.is_open order by v.name_ar limit 1;
    select p.id, p.user_id into p1, u1 from public.svc_providers p
     where p.verification_status = 'approved' and p.user_id is not null
     order by p.is_test, p.created_at limit 1;
    if sid is null or vid is null or p1 is null then
      raise notice '112: التحقق متخطّى — ناقص خدمة/قرية مفتوحة/مزوّد';
      raise exception using errcode = 'P0001', message = '__OK__';
    end if;

    -- الهارتبيت
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_heartbeat();
    if (r->>'last_seen') is null then raise exception 'التحقق فشل: الهارتبيت ماسجلش last_seen'; end if;
    if (select last_seen from public.svc_profiles where user_id = u) is null then
      raise exception 'التحقق فشل: العمود ماتكتبش';
    end if;

    -- قبل أي طلب مشترك: ممنوع
    begin
      r := public.svc_peer_presence(u1);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'التحقق فشل: حالة مزوّد اتكشفت من غير طلب مشترك!'; end if;
    if err not like '%مفيش طلب مشترك%' then raise exception 'التحقق فشل: رسالة الرفض مختلفة: %', err; end if;

    -- طلب مشترك
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    o := public.svc_create_order(sid, 'تحقق 112: حضور', vid, null, null, null, null, array[p1]);
    oid := (o->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    q := public.svc_submit_quote(oid, minamt + 100);
    qa := (q->>'id')::uuid;
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_accept_quote(qa);

    -- بعد الطلب: مسموح، والمزوّد لسه مش أونلاين
    r := public.svc_peer_presence(u1);
    if (r->>'ok')::boolean is not true then raise exception 'التحقق فشل: الرد مش ok'; end if;
    if (r->>'is_online')::boolean is not false then
      raise exception 'التحقق فشل: مزوّد ماعملش هارتبيت ظهر أونلاين';
    end if;

    -- المزوّد يعمل هارتبيت → أونلاين
    perform set_config('request.jwt.claims', json_build_object('sub', u1::text, 'role','authenticated')::text, true);
    perform public.svc_heartbeat();
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_peer_presence(u1);
    if (r->>'is_online')::boolean is not true then
      raise exception 'التحقق فشل: المزوّد بعد الهارتبيت مش أونلاين';
    end if;

    -- أدمن من غير طلب مشترك: ممنوع
    perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
    begin
      r := public.svc_peer_presence(u1);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm; end;
    if err = 'NO_ERROR' then raise exception 'التحقق فشل: أدمن من غير طلب مشترك شاف الحالة'; end if;

    -- نفسه
    perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);
    r := public.svc_peer_presence(u);
    if (r->>'is_online')::boolean is not true then raise exception 'التحقق فشل: المستخدم مش شايف نفسه أونلاين'; end if;

    raise notice '112: التحقق نجح — الهارتبيت شغال، والحالة للمشتركين بس، وأونلاين/أوفلاين مضبوط.';
    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm = '__OK__' then
      raise notice '112: خلص التحقق ورجّع كل بياناته (مفيش أي صف اتسجل).';
    else
      raise exception '112: التحقق فشل — %', sqlerrm;
    end if;
  end;
end $$;

commit;
