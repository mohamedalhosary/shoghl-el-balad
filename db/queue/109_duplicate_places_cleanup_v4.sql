-- 109_duplicate_places_cleanup.sql — خطة تنظيف الأماكن المكرّرة
--
-- **مش للتنفيذ دلوقتي.** الملف بيشتغل افتراضيًا في وضع «تقرير بس»:
-- بيطبع كل مجموعة أماكن مكرّرة (نفس الاسم المطبّع في نفس المركز) مع عدد المراجع
-- لكل صف، ومين المرشّح يفضل، ومين هيتشال — ومابيكتبش أي حاجة على القاعدة.
--
-- للتنفيذ: غيّر السطر `v_apply boolean := false;` لـ`true` وشغّل الملف تاني.
--
-- قاعدة الاختيار: الصف اللي عليه مراجع أكتر يفضل (عشان أقل ترحيل بيانات).
-- لو متساويين: الأقدم created_at. لو برضه متساويين: الأصغر في الـid (ثابت).
--
-- ترتيب التنفيذ جوه المجموعة:
--   1. svc_provider_areas و svc_service_areas عندهم مفاتيح فريدة على (المزوّد/الخدمة، القرية)،
--      فلو الصف المكرّر عنده نفس المزوّد/الخدمة على الصف اللي هيفضل → بنمسح المكرر،
--      غير كده بنرحّل.
--   2. باقي الجداول: ترحيل مباشر للمراجع (svc_orders, svc_jobs, svc_profiles, svc_providers,
--      svc_job_listings, svc_local_posts, svc_mkt_listings, svc_mkt_sellers,
--      svc_sports_teams, svc_sports_matches, svc_sports_tournaments, svc_community_events,
--      svc_place_suggestions.created_village_id, svc_villages.parent_village_id).
--   3. مسح صف القرية المكرّر.
-- كل ده في ترانزاكشن واحدة: أي خطأ بيرجّع كل حاجة.

begin;

create temp table if not exists _dup109(
  area_name text, name text, keeper_id uuid, dup_id uuid,
  keeper_refs int, dup_refs int, keeper_info jsonb, dup_refs_detail jsonb, action text
) on commit drop;

do $$
declare
  v_apply boolean := false;   -- ← true عشان التنفيذ الفعلي
  g record; vr record;
  keeper uuid; dup uuid;
  krefs int; drefs int; kdet jsonb; ddet jsonb; ktot int; dtot int;
  n int; total int := 0; groups int := 0;
begin
  for g in
    select v.area_id, v.name_norm, min(v.name_ar) as name_ar, count(*) as cnt
      from public.svc_villages v
     where v.name_norm is not null and btrim(v.name_norm) <> ''
     group by v.area_id, v.name_norm
    having count(*) > 1
  loop
    groups := groups + 1;
    keeper := null;

    -- دور على الصف اللي عليه أكتر مراجع
    for vr in
      select x.id, x.name_ar, x.is_active, x.kind, x.created_at,
             (select count(*) from public.svc_orders            where village_id = x.id)
           + (select count(*) from public.svc_jobs              where village_id = x.id)
           + (select count(*) from public.svc_profiles          where village_id = x.id)
           + (select count(*) from public.svc_providers         where village_id = x.id)
           + (select count(*) from public.svc_provider_areas    where village_id = x.id)
           + (select count(*) from public.svc_service_areas     where village_id = x.id)
           + (select count(*) from public.svc_job_listings      where village_id = x.id)
           + (select count(*) from public.svc_local_posts       where village_id = x.id)
           + (select count(*) from public.svc_mkt_listings      where village_id = x.id)
           + (select count(*) from public.svc_mkt_sellers       where village_id = x.id)
           + (select count(*) from public.svc_sports_teams      where village_id = x.id)
           + (select count(*) from public.svc_sports_matches    where village_id = x.id)
           + (select count(*) from public.svc_sports_tournaments where village_id = x.id)
           + (select count(*) from public.svc_community_events  where village_id = x.id)
           + (select count(*) from public.svc_place_suggestions where created_village_id = x.id)
           + (select count(*) from public.svc_villages          where parent_village_id = x.id) as refs
        from public.svc_villages x
       where x.area_id = g.area_id and x.name_norm = g.name_norm
       order by refs desc, x.created_at asc, x.id asc
    loop
      if keeper is null then
        keeper := vr.id; krefs := vr.refs;
        kdet := jsonb_build_object('name', vr.name_ar, 'is_active', vr.is_active,
                                   'kind', vr.kind, 'created_at', vr.created_at);
      else
        dup := vr.id; drefs := vr.refs;
        ddet := jsonb_build_object(
          'orders', (select count(*) from public.svc_orders where village_id = dup),
          'jobs', (select count(*) from public.svc_jobs where village_id = dup),
          'profiles', (select count(*) from public.svc_profiles where village_id = dup),
          'providers', (select count(*) from public.svc_providers where village_id = dup),
          'provider_areas', (select count(*) from public.svc_provider_areas where village_id = dup),
          'service_areas', (select count(*) from public.svc_service_areas where village_id = dup),
          'job_listings', (select count(*) from public.svc_job_listings where village_id = dup),
          'local_posts', (select count(*) from public.svc_local_posts where village_id = dup),
          'mkt_listings', (select count(*) from public.svc_mkt_listings where village_id = dup),
          'mkt_sellers', (select count(*) from public.svc_mkt_sellers where village_id = dup),
          'sports_teams', (select count(*) from public.svc_sports_teams where village_id = dup),
          'sports_matches', (select count(*) from public.svc_sports_matches where village_id = dup),
          'sports_tournaments', (select count(*) from public.svc_sports_tournaments where village_id = dup),
          'community_events', (select count(*) from public.svc_community_events where village_id = dup),
          'place_suggestions', (select count(*) from public.svc_place_suggestions where created_village_id = dup),
          'child_villages', (select count(*) from public.svc_villages where parent_village_id = dup));

        insert into _dup109(area_name, name, keeper_id, dup_id, keeper_refs, dup_refs, keeper_info, dup_refs_detail, action)
        select a.name_ar, g.name_ar, keeper, dup, krefs, drefs, kdet, ddet,
               case when v_apply then 'اتنفّذ' else 'خطة: ترحيل المراجع ثم مسح المكرر' end
          from public.svc_areas a where a.id = g.area_id;

        if v_apply then
          total := total + 1;

          -- الجداول اللي عندها مفتاح فريد على (X, village_id): امسح لو موجود عند اللي هيفضل
          delete from public.svc_provider_areas pa
           where pa.village_id = dup
             and exists (select 1 from public.svc_provider_areas pk
                          where pk.provider_id = pa.provider_id and pk.village_id = keeper);
          update public.svc_provider_areas set village_id = keeper where village_id = dup;

          delete from public.svc_service_areas sa
           where sa.village_id = dup
             and exists (select 1 from public.svc_service_areas sk
                          where sk.service_id = sa.service_id and sk.village_id = keeper);
          update public.svc_service_areas set village_id = keeper where village_id = dup;

          -- باقي المراجع
          update public.svc_orders            set village_id = keeper where village_id = dup;
          update public.svc_jobs              set village_id = keeper where village_id = dup;
          update public.svc_profiles          set village_id = keeper where village_id = dup;
          update public.svc_providers         set village_id = keeper where village_id = dup;
          update public.svc_job_listings      set village_id = keeper where village_id = dup;
          update public.svc_local_posts       set village_id = keeper where village_id = dup;
          update public.svc_mkt_listings      set village_id = keeper where village_id = dup;
          update public.svc_mkt_sellers       set village_id = keeper where village_id = dup;
          update public.svc_sports_teams      set village_id = keeper where village_id = dup;
          update public.svc_sports_matches    set village_id = keeper where village_id = dup;
          update public.svc_sports_tournaments set village_id = keeper where village_id = dup;
          update public.svc_community_events  set village_id = keeper where village_id = dup;
          update public.svc_place_suggestions set created_village_id = keeper where created_village_id = dup;
          update public.svc_villages          set parent_village_id = keeper where parent_village_id = dup;

          delete from public.svc_villages where id = dup;
        end if;
      end if;
    end loop;
  end loop;

  raise notice '109: % مجموعة مكرّرة. %',
    groups, case when v_apply then total || ' صف اتدمج واتمسح.' else 'وضع تقرير — مفيش أي كتابة.' end;
end $$;

-- التقرير: صف واحد لكل مجموعة مكرّرة. ده آخر استعلام في الملف عشان SQL Editor يعرضه.
select d.name                     as الاسم,
       d.area_name                as المركز,
       d.keeper_id                as هيفضل,
       (d.keeper_info->>'name')   as اسم_اللي_هيفضل,
       d.keeper_refs              as مراجع_اللي_هيفضل,
       d.dup_id                   as هيتشال,
       d.dup_refs                 as مراجع_اللي_هيتشال,
       d.dup_refs_detail          as تفاصيل_مراجع_المكرر,
       d.action                   as الحالة,
       count(*) over ()           as عدد_المجموعات,
       sum(d.dup_refs) over ()    as مجموع_المراجع_اللي_هتترحّل
  from _dup109 d
 order by d.area_name, d.name;

commit;
