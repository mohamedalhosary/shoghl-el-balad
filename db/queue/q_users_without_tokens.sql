-- قراءة بس: مستخدمين حقيقيين مالهمش توكن جهاز (عشان اختبار المسار من غير إشعار حقيقي).
select 'أ: مرشحون'::text as s,
  (select string_agg(left(p.user_id::text,8) || ' · ' || coalesce(p.full_name,'(بدون اسم)') || ' · ' || coalesce(p.account_status,'—'), ' ⟂ ')
     from public.svc_profiles p
    where not exists (select 1 from public.svc_device_tokens d where d.user_id = p.user_id)
      and p.deleted_at is null
    order by p.created_at
    limit 5) as d
union all
select 'ب: عددهم', (select count(*)::text from public.svc_profiles p
     where not exists (select 1 from public.svc_device_tokens d where d.user_id = p.user_id) and p.deleted_at is null);
