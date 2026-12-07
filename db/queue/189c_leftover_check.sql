select id, display_name, headline, bio, verification_note, category_id
  from public.svc_providers
 where is_test and (display_name ilike '%تجريبي%' or display_name ilike '%بروب%' or display_name ilike '%اختبار%');
