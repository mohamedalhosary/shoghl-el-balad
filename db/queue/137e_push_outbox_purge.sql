-- 137e_push_outbox_purge.sql
--
-- تنظيف دوري لصندوق الصادر. pg_cron مش مثبّت، فمفيش جدولة من جوه القاعدة.
--
-- البديل اللي اخترته: **تنظيف كسول داخل svc_push_enqueue نفسه**.
--   كل تسجيل إشعار بيعمل فحص واحد رخيص (فهرس) هل فيه صفوف منتهية الصلاحية؟
--   لو أيوة، بيمسح لحد ٥٠٠ صف وخلاص. يعني الصندوق بينضف نفسه مع الاستخدام العادي
--   من غير أي مهمة مجدولة، ومن غير امتداد، ومن غير ما حد يفتكر يشغّله.
--   وزيادة: دالة إدارية svc_admin_push_purge للتنظيف اليدوي/المجدول لو حبيت بعدين.
--
-- سياسة الاحتفاظ: sent/skipped بعد ٣٠ يوم · failed بعد ٩٠ يوم (للمراجعة) · pending عمره ما يتمسح (ده عطل بيتصلح مش بيتشال).

begin;

create temp table if not exists _r137e (ord integer, item text, result text, detail text);
truncate _r137e;

-- ═══ ٠) حرس ═══
do $$
begin
  if not exists (select 1 from information_schema.tables
                  where table_schema='public' and table_name='svc_push_outbox') then
    raise exception '137e: svc_push_outbox مش موجود — نفّذ 137c الأول';
  end if;
  if not exists (select 1 from pg_proc p where p.pronamespace='public'::regnamespace and p.proname='svc_push_enqueue') then
    raise exception '137e: svc_push_enqueue مش موجودة';
  end if;
end $$;

-- ═══ ١) فهرس للتنظيف ═══
create index if not exists svc_push_outbox_purge_idx on public.svc_push_outbox(created_at)
  where status in ('sent','skipped');

-- ═══ ٢) المسح الفعلي (داخلية) ═══
create or replace function public.svc_push_purge(p_keep_sent_days integer default 30,
                                                 p_keep_failed_days integer default 90,
                                                 p_limit integer default 500,
                                                 p_dry_run boolean default false)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_sent int; v_failed int; v_deleted int := 0; v_ids uuid[];
begin
  select count(*) into v_sent from public.svc_push_outbox
   where status in ('sent','skipped')
     and created_at < now() - make_interval(days => greatest(1, coalesce(p_keep_sent_days, 30)));
  select count(*) into v_failed from public.svc_push_outbox
   where status = 'failed'
     and created_at < now() - make_interval(days => greatest(1, coalesce(p_keep_failed_days, 90)));

  if p_dry_run then
    return jsonb_build_object('ok', true, 'dry_run', true, 'sent_expired', v_sent, 'failed_expired', v_failed);
  end if;

  select coalesce(array_agg(id), '{}') into v_ids from (
    select id from public.svc_push_outbox
     where (status in ('sent','skipped')
            and created_at < now() - make_interval(days => greatest(1, coalesce(p_keep_sent_days, 30))))
        or (status = 'failed'
            and created_at < now() - make_interval(days => greatest(1, coalesce(p_keep_failed_days, 90))))
     order by created_at
     limit greatest(1, least(coalesce(p_limit, 500), 5000))) t;

  if coalesce(array_length(v_ids, 1), 0) > 0 then
    delete from public.svc_push_outbox where id = any(v_ids);
    v_deleted := array_length(v_ids, 1);
  end if;

  if v_deleted > 0 then
    perform public.svc_audit_write('push_purge', 'push_outbox', null, null,
      jsonb_build_object('deleted', v_deleted, 'keep_sent_days', p_keep_sent_days,
                         'keep_failed_days', p_keep_failed_days),
      'تنظيف صندوق إشعارات الإرسال');
  end if;

  return jsonb_build_object('ok', true, 'deleted', v_deleted,
                            'sent_expired_before', v_sent, 'failed_expired_before', v_failed);
end $f$;
revoke all on function public.svc_push_purge(integer, integer, integer, boolean) from public, anon, authenticated;

-- ═══ ٣) نفس الدالة للمستخدمين بصلاحية (تنظيف يدوي/مجدول) ═══
create or replace function public.svc_admin_push_purge(p_keep_sent_days integer default 30,
                                                       p_keep_failed_days integer default 90,
                                                       p_dry_run boolean default true)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  perform public.svc_require_permission('orders.read');
  return public.svc_push_purge(p_keep_sent_days, p_keep_failed_days, 5000, p_dry_run);
end $f$;
revoke all on function public.svc_admin_push_purge(integer, integer, boolean) from public, anon;
grant execute on function public.svc_admin_push_purge(integer, integer, boolean) to authenticated;

-- ═══ ٤) التنظيف الكسول: نفس توقيع svc_push_enqueue، نفس شكل الرد ═══
create or replace function public.svc_push_enqueue(
  p_user uuid, p_kind text, p_title text, p_body text,
  p_data jsonb default '{}'::jsonb, p_dedupe text default null, p_is_test boolean default false)
returns uuid language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_id uuid;
begin
  if p_user is null or coalesce(btrim(p_title), '') = '' then return null; end if;
  insert into public.svc_push_outbox(user_id, kind, title, body, data, dedupe_key, is_test)
  values (p_user, p_kind, p_title, p_body, coalesce(p_data, '{}'::jsonb), p_dedupe, coalesce(p_is_test, false))
  on conflict (dedupe_key) do nothing
  returning id into v_id;

  -- تنظيف كسول: فحص واحد رخيص، ولو فيه منتهي الصلاحية بيمسح لحد ٥٠٠ صف
  if exists (select 1 from public.svc_push_outbox b
              where b.status in ('sent','skipped')
                and b.created_at < now() - interval '30 days'
              limit 1) then
    begin
      perform public.svc_push_purge(30, 90, 500, false);
    exception when others then
      raise warning 'svc_push_purge فشل: %', sqlerrm;   -- التنظيف عمره ما يكسر تسجيل إشعار
    end;
  end if;

  return v_id;
end $f$;
revoke all on function public.svc_push_enqueue(uuid, text, text, text, jsonb, text, boolean) from public, anon, authenticated;

-- ═══ ٥) تحقق حي ═══
do $$
declare
  v_before int; v_after int; v_res jsonb; v_dry jsonb; v_err text; v_user uuid; v_id uuid;
  v_old1 uuid; v_old2 uuid; v_keep_pending uuid;
begin
  begin
    select user_id into v_user from public.svc_providers where user_id is not null limit 1;
    if v_user is null then raise exception 'فيكستشر ناقص'; end if;

    -- (أ) صف قديم (٤٠ يوم) اتبعت ⇒ لازم يتمسح
    insert into public.svc_push_outbox(user_id, kind, title, body, status, created_at, updated_at)
    values (v_user, 'other', 'قديم للاختبار', null, 'sent', now() - interval '40 days', now() - interval '40 days')
    returning id into v_old1;
    -- (ب) صف فشل قديم (١٠٠ يوم) ⇒ لازم يتمسح
    insert into public.svc_push_outbox(user_id, kind, title, body, status, created_at, updated_at)
    values (v_user, 'other', 'فشل قديم', null, 'failed', now() - interval '100 days', now() - interval '100 days')
    returning id into v_old2;
    -- (ج) صف حديث ⇒ لازم يفضل
    insert into public.svc_push_outbox(user_id, kind, title, body, status, created_at, updated_at)
    values (v_user, 'other', 'حديث', null, 'sent', now() - interval '2 days', now()) returning id into v_id;
    -- (د) صف معلّق قديم ⇒ عمره ما يتمسح
    insert into public.svc_push_outbox(user_id, kind, title, body, status, created_at, updated_at)
    values (v_user, 'other', 'معلّق قديم', null, 'pending', now() - interval '400 days', now() - interval '400 days')
    returning id into v_keep_pending;

    select count(*) into v_before from public.svc_push_outbox;

    v_dry := public.svc_push_purge(30, 90, 500, true);
    if (v_dry->>'sent_expired')::int < 1 then raise exception '(أ) التشغيل التجريبي مش شايف المنتهي'; end if;
    select count(*) into v_after from public.svc_push_outbox;
    if v_after <> v_before then raise exception '(أ) التشغيل التجريبي مسح صفوف فعلًا'; end if;

    v_res := public.svc_push_purge(30, 90, 500, false);
    if (v_res->>'deleted')::int < 2 then raise exception '(ب) اتمسح % صف بس — المتوقع ٢ على الأقل', v_res->>'deleted'; end if;
    if exists (select 1 from public.svc_push_outbox where id = v_old1) then raise exception '(ب) صف sent القديم لسه موجود'; end if;
    if exists (select 1 from public.svc_push_outbox where id = v_old2) then raise exception '(ب) صف failed القديم لسه موجود'; end if;

    if not exists (select 1 from public.svc_push_outbox where id = v_id) then
      raise exception '(ج) الصف الحديث اتمسح بالغلط';
    end if;
    if not exists (select 1 from public.svc_push_outbox where id = v_keep_pending) then
      raise exception '(د) الصف المعلّق القديم اتمسح — ممنوع';
    end if;

    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then v_err := sqlerrm; end if;
  end;

  if v_err is null then
    insert into _r137e values (40, 'تحقق حي', 'PASS',
      'قديم sent اتمسح · قديم failed اتمسح · حديث فَضل · معلّق قديم مالمتلمسش · التشغيل التجريبي مامسحش حاجة');
  else
    insert into _r137e values (40, 'تحقق حي', 'FAIL', v_err);
  end if;
end $$;

do $$
declare n_fail int;
begin
  select count(*) into n_fail from _r137e where result = 'FAIL';
  insert into _r137e values (90, 'النتيجة', case when n_fail = 0 then 'PASS' else 'FAIL' end,
    case when n_fail = 0 then 'التنظيف شغّال ومربوط بالتسجيل من غير أي جدولة' else n_fail || ' فشل' end);
end $$;

commit;

select item as "البند", result as "النتيجة", detail as "التفصيل" from _r137e order by ord;
