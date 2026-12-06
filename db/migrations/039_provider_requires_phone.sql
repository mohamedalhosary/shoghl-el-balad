-- 039_provider_requires_phone.sql
-- تسجيل الدخول بجوجل: مستخدم OAuth بيوصل من غير رقم موبايل.
-- svc_ensure_profile(p_name, p_phone) أصلاً بتقبل رقم فاضي وبتنشئ profile عادي (اتأكدت بالاختبار)،
-- لكن svc_register_provider كانت بتقبل رقم فاضي وتعمل مزوّد من غير رقم بدل ما تطلب الرقم.
-- التعديل: نفس التوقيع بالحرف، بس بوابة تحقق واحدة في الأول. أي حساب عنده رقم (في profile أو مُرسَل) بيكمّل زي ما هو.
begin;
CREATE OR REPLACE FUNCTION public.svc_register_provider(p_category uuid, p_headline text, p_years integer DEFAULT 0, p_bio text DEFAULT NULL::text, p_service_ids uuid[] DEFAULT '{}'::uuid[], p_village_ids uuid[] DEFAULT '{}'::uuid[], p_display_name text DEFAULT NULL::text, p_phone text DEFAULT NULL::text, p_travel_fee numeric DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); pid uuid; sids uuid[]; vids uuid[]; p public.svc_profiles;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select * into p from public.svc_profiles where user_id = uid;
  if p.user_id is null then raise exception 'اعمل حساب الأول' using errcode = 'P0001'; end if;
  if coalesce(nullif(btrim(coalesce(p_phone, '')), ''), nullif(btrim(coalesce(p.phone, '')), '')) is null then
    raise exception 'سجّل رقم موبايلك في حسابك الأول (الحساب ده معمول بجوجل ومفيهوش رقم) وبعدين قدّم كمزوّد' using errcode = 'P0001';
  end if;
  if (select status from public.svc_categories where id = p_category) is distinct from 'active' then
    raise exception 'القسم ده لسه قريبًا ومش بنسجل فيه مزّودين دلوقتي' using errcode = 'P0001';
  end if;
  select id into pid from public.svc_providers where user_id = uid;
  if pid is null then
    insert into public.svc_providers(user_id, display_name, category_id, headline, bio, years_experience,
             phone, travel_fee, village_id, area_id, governorate_id, verification_status)
    values (uid, coalesce(nullif(p_display_name,''), p.full_name, 'مزّود'), p_category, p_headline, p_bio,
             coalesce(p_years,0), coalesce(p_phone, p.phone), coalesce(p_travel_fee,0),
             p.village_id, p.area_id, p.governorate_id, 'pending')
    returning id into pid;
  else
    update public.svc_providers
       set category_id = p_category, headline = p_headline, bio = p_bio,
           years_experience = coalesce(p_years, years_experience),
           display_name = coalesce(nullif(p_display_name,''), display_name),
           phone = coalesce(p_phone, phone), travel_fee = coalesce(p_travel_fee, travel_fee),
           verification_status = case when verification_status = 'approved' then 'approved' else 'pending' end,
           updated_at = now()
     where id = pid;
  end if;
  select coalesce(array_agg(x), '{}') into sids from unnest(coalesce(p_service_ids, '{}')) x
    where exists (select 1 from public.svc_services s where s.id = x);
  delete from public.svc_provider_services where provider_id = pid and p_service_ids is not null;
  insert into public.svc_provider_services(provider_id, service_id) select pid, x from unnest(sids) x on conflict do nothing;
  select coalesce(array_agg(x), '{}') into vids from unnest(coalesce(p_village_ids, '{}')) x
    where exists (select 1 from public.svc_villages v where v.id = x);
  if array_length(vids,1) is not null then
    insert into public.svc_provider_areas(provider_id, village_id) select pid, x from unnest(vids) x on conflict do nothing;
  end if;
  update public.svc_profiles set role = case when role = 'admin' then 'admin' else 'provider' end, updated_at = now()
   where user_id = uid;
  return (select to_jsonb(x) from public.svc_providers x where id = pid);
end $function$;

commit;
