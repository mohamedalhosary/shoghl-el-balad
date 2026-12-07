-- =====================================================================
-- 189_rename_test_content.sql
-- إعادة تسمية كل محتوى is_test لاسم عربي واقعي — علامة الاختبار تفضل في
-- العمود is_test بس، مش في النص اللي المستخدم بيشوفه.
-- النسخة الأصلية لكل اسم محفوظة في verification_note (عمود إداري،
-- مش بيظهر في التطبيق) فبالتالي الترجيع دقيق.
-- =====================================================================

create temp table if not exists _r (ord int, item text, detail text) on commit drop;

insert into _r values (1,'قبل',
  'مزوّدين فيهم كلمة تجريبي=' ||
  (select count(*)::text from public.svc_providers
    where is_test and (display_name ilike '%تجريبي%' or display_name ilike '%بروب%' or display_name ilike '%اختبار%'))
  || ' · بوستات فيها تجريبي=' || (select count(*)::text from public.svc_local_posts where title like 'تجريبي — %')
  || ' · إعلانات فيها تجريبي/اختبار=' || (select count(*)::text from public.svc_job_listings where title like 'تجريبي — %' or title like '%(اختبار%'));

-- ---------------------------------------------------------------------
-- (٠) نحفظ الاسم الأصلي في عمود إداري قبل التغيير
-- ---------------------------------------------------------------------
update public.svc_providers
   set verification_note = 'SEED_186 · الاسم الأصلي: ' || display_name
 where is_test
   and verification_note is null
   and (display_name ilike '%تجريبي%' or display_name ilike '%بروب%' or display_name ilike '%اختبار%');

-- ---------------------------------------------------------------------
-- (١) أسماء أشخاص واقعية: أسطى + اسم + عائلة
-- ---------------------------------------------------------------------
with n as (
  select id, row_number() over (order by id) as rn
    from public.svc_providers
   where is_test and verification_note like 'SEED_186%'
),
f as (select array['محمد','أحمد','مصطفى','إبراهيم','سيد','كريم','طارق','علاء','وليد','رمضان',
                   'محمود','صابر','رجب','سامي','عمرو','حسن','حسين','عبد الله','خالد','ياسر',
                   'شريف','ناصر','فتحي','منصور','عادل','سعيد','جمال','رضا','أيمن','حمادة'] as a),
m as (select array['النجار','الحداد','الششتاوي','الزناتي','عبد الرحمن','السيد','الشرقاوي','الديب','عطية','الطحاوي',
                   'شلبي','الشيخ','الجزار','الخولي','أبو زيد','الغريب','الحلواني','الفولي','مرسي','البدري',
                   'عبد العال','السمان','الشامي','عبد الحميد','الشافعي'] as a)
update public.svc_providers p
   set display_name = 'أسطى ' || f.a[1 + ((n.rn - 1) % 30)] || ' ' || m.a[1 + (((n.rn - 1) / 30) % 25)],
       headline = 'خبرة ' || (4 + (n.rn % 14))::text || ' سنة في ' ||
                  coalesce((select c.name_ar from public.svc_categories c where c.id = p.category_id), 'الخدمات'),
       bio = 'شغل نظيف وأسعار واضحة، والاتفاق على السعر قبل ما الشغل يبدأ. متاح في فاقوس والقرى اللي حواليها.',
       updated_at = now()
  from n, f, m
 where p.id = n.id;

insert into _r values (2,'(١) مزوّدين','اتغيّر اسمهم=' ||
  (select count(*)::text from public.svc_providers where is_test and verification_note like 'SEED_186%'));

-- ---------------------------------------------------------------------
-- (٢) البوستات: نشيل «تجريبي — » من العنوان
-- ---------------------------------------------------------------------
update public.svc_local_posts
   set title = replace(title, 'تجريبي — ', ''),
       review_note = trim(coalesce(review_note, '') || ' SEED_186'),
       updated_at = now()
 where is_test and title like 'تجريبي — %';

insert into _r values (3,'(٢) بوستات','اتغيّر عنوانها=' ||
  (select count(*)::text from public.svc_local_posts where is_test and review_note like '%SEED_186%'));

-- ---------------------------------------------------------------------
-- (٣) إعلانات السوق: نشيل «تجريبي — » و«(اختبار NNN)»
-- ---------------------------------------------------------------------
update public.svc_job_listings
   set title = replace(replace(title, 'تجريبي — ', ''), ' (اختبار 063)', ''),
       review_note = trim(coalesce(review_note, '') || ' SEED_186')
 where is_test and (title like 'تجريبي — %' or title like '%(اختبار%');

insert into _r values (4,'(٣) إعلانات','اتغيّر عنوانها=' ||
  (select count(*)::text from public.svc_job_listings where is_test and review_note like '%SEED_186%'));

-- ---------------------------------------------------------------------
-- (٤) بعد — نتأكد إن مفيش كلمة تجريبي/اختبار ظاهرة
-- ---------------------------------------------------------------------
insert into _r values (10,'بعد · مزوّدين','فيهم كلمة تجريبي=' ||
  (select count(*)::text from public.svc_providers
    where is_test and (display_name ilike '%تجريبي%' or display_name ilike '%بروب%' or display_name ilike '%اختبار%'))
  || ' · إجمالي is_test=' || (select count(*)::text from public.svc_providers where is_test));

insert into _r values (11,'بعد · نصوص','بوستات فيها تجريبي=' ||
  (select count(*)::text from public.svc_local_posts where title like '%تجريبي%')
  || ' · إعلانات فيها تجريبي/اختبار=' || (select count(*)::text from public.svc_job_listings where title like '%تجريبي%' or title like '%(اختبار%'));

insert into _r values (12,'عيّنة أسماء','(' ||
  (select string_agg(display_name, ' · ') from (select display_name from public.svc_providers where is_test order by display_name limit 8) x) || ')');

insert into _r values (13,'عيّنة عناوين','(' ||
  coalesce((select string_agg(title, ' · ') from (select title from public.svc_local_posts where is_test limit 5) y), '-') || ')');

select item, detail from _r order by ord, item;
