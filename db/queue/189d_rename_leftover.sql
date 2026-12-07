update public.svc_providers
   set display_name = 'أسطى عبد الحميد الشافعي',
       headline = 'خبرة 9 سنة في السباكة المنزلية',
       bio = 'شغل نظيف وأسعار واضحة، والاتفاق على السعر قبل ما الشغل يبدأ.',
       updated_at = now()
 where id = 'f1617e68-ff20-4355-8f08-9a8adf9546bc';
select count(*) as still_test_word from public.svc_providers
 where is_test and (display_name ilike '%تجريبي%' or display_name ilike '%بروب%' or display_name ilike '%اختبار%');
