select p.id, p.display_name as old_name, p.headline as old_headline, p.bio as old_bio
  from public.svc_providers p
 where p.is_test and (p.display_name ilike '%تجريبي%' or p.display_name ilike '%بروب%' or p.display_name ilike '%اختبار%')
 order by p.display_name, p.id;
