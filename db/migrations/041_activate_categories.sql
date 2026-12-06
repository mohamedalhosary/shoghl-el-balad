-- 041_activate_categories.sql
-- قرار المالك (6 ديسمبر 2026): تفعيل الأقسام الـ120 اللي كانت coming_soon،
-- مع استثناء الـ8 المخفيين (is_hidden = true) — دول بيفضلوا coming_soon زي ما هم.
-- القرار مأخوذ بمعرفة إن الأقسام دي ممكن تكون لسه من غير مزوّدين، فالتطبيق لازم
-- يتعامل مع «قسم مفتوح بس مفيش مزوّد» بالرسالة الموجودة أصلاً (svc_service_availability).
begin;

do $$
declare n_before_active int; n_before_soon int; n_before_hidden_soon int; n_after_active int; n_after_soon int; n_changed int;
begin
  select count(*) into n_before_active from public.svc_categories where status = 'active';
  select count(*) into n_before_soon   from public.svc_categories where status = 'coming_soon';
  select count(*) into n_before_hidden_soon from public.svc_categories where status = 'coming_soon' and is_hidden;

  update public.svc_categories
     set status = 'active'
   where status = 'coming_soon' and is_hidden = false;
  get diagnostics n_changed = row_count;

  select count(*) into n_after_active from public.svc_categories where status = 'active';
  select count(*) into n_after_soon   from public.svc_categories where status = 'coming_soon';

  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (null, 'categories_activate', 'category', null,
          jsonb_build_object('reason', 'قرار المالك 6 ديسمبر: تفعيل الأقسام غير المخفية',
                             'active_before', n_before_active, 'active_after', n_after_active,
                             'coming_soon_before', n_before_soon, 'coming_soon_after', n_after_soon,
                             'hidden_kept_coming_soon', n_before_hidden_soon, 'changed', n_changed));

  if n_after_soon <> n_before_hidden_soon then
    raise exception 'عدد الـcoming_soon بعد التحديث (%) مش مطابق لعدد المخفيين (%)', n_after_soon, n_before_hidden_soon
      using errcode = 'P0001';
  end if;
  raise notice 'active: % -> % | coming_soon: % -> % | hidden kept: %',
    n_before_active, n_after_active, n_before_soon, n_after_soon, n_before_hidden_soon;
end $$;

commit;
