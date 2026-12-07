-- =====================================================================
-- 186_home_seed_is_test.sql
-- داتا تجريبية للعرض فقط (is_test = true) عشان الرئيسية تبان مليانة.
-- كل صف بعلامة واضحة: اسم/عنوان فيه «تجريبي» + bio ثابت للسكربت.
-- مفيش أي طلب (svc_orders) ومفيش أي عمولة — عشان الأرقام المالية ماتتأثرش.
-- =====================================================================

create temp table if not exists _r (ord int, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (٠) قبل
-- ---------------------------------------------------------------------
insert into _r values (1,'قبل','مزوّدين=' || (select count(*)::text from public.svc_providers)
  || ' · خدمات من غير مزوّد موثّق في فاقوس=' ||
  (select count(*)::text from public.svc_services s where s.is_active and not exists (
     select 1 from public.svc_provider_services ps
       join public.svc_providers p on p.id = ps.provider_id
      where ps.service_id = s.id and ps.is_active and p.verification_status = 'approved'
        and public.svc_provider_in_area(p.id, 'a37280ec-4f92-48e5-a828-8de3f69822d7')))
  || ' · أقسام رئيسية من غير متاح=' ||
  (select count(*)::text from public.svc_categories c where c.is_active and c.parent_id is null
     and coalesce((select sum((x->>'available_count')::int) from jsonb_array_elements(public.svc_catalog_summary('a37280ec-4f92-48e5-a828-8de3f69822d7')) x where x->>'id' = c.id::text),0) = 0));

-- ---------------------------------------------------------------------
-- (١) مزوّد تجريبي لكل خدمة نشطة مفيهاش مزوّد موثّق في منطقة فاقوس
-- ---------------------------------------------------------------------
create temp table _newprov on commit drop as
select s.id as service_id,
       s.category_id,
       gen_random_uuid() as pid,
       coalesce(c.name_ar, s.name_ar, 'خدمة') as cat_name
  from public.svc_services s
  left join public.svc_categories c on c.id = s.category_id
 where s.is_active
   and not exists (
     select 1 from public.svc_provider_services ps
       join public.svc_providers p on p.id = ps.provider_id
      where ps.service_id = s.id and ps.is_active and p.verification_status = 'approved'
        and public.svc_provider_in_area(p.id, 'a37280ec-4f92-48e5-a828-8de3f69822d7'));

insert into _r values (2,'خطة','خدمات محتاجة مزوّد=' || (select count(*)::text from _newprov));

with numbered as (
  select n.*, row_number() over (order by n.service_id) as rn from _newprov n
)
insert into public.svc_providers
  (id, display_name, category_id, years_experience, verification_status, discipline_points,
   rating_avg, rating_count, completed_orders, cancelled_orders, is_featured, travel_fee,
   is_available, is_test, area_id, village_id, phone, headline, bio)
select n.pid,
       'مزوّد تجريبي — ' || n.cat_name,
       n.category_id,
       3 + (n.rn % 12),
       'approved', 80, 0, 0, 0, 0, false, 0,
       true, true,
       'a37280ec-4f92-48e5-a828-8de3f69822d7', null,
       '0119' || lpad(n.rn::text, 7, '0'),
       'خبرة في ' || n.cat_name,
       'صف تجريبي للعرض — مش مزوّد حقيقي'
  from numbered n;

insert into public.svc_provider_services (provider_id, service_id, price_min, price_max, notes, is_active)
select n.pid, n.service_id, 100, 400, null, true from _newprov n;

insert into _r values (3,'(١) مزوّدين','اتضاف=' || (select count(*)::text from public.svc_providers where bio = 'صف تجريبي للعرض — مش مزوّد حقيقي')
  || ' · روابط خدمة=' || (select count(*)::text from public.svc_provider_services ps join public.svc_providers p on p.id=ps.provider_id where p.bio = 'صف تجريبي للعرض — مش مزوّد حقيقي'));

-- ---------------------------------------------------------------------
-- (٢) تقييمات لأعلى ٨ مزوّدين تجريبيين (نجوم + عدد تقييمات)
-- ---------------------------------------------------------------------
with picked as (
  select id, row_number() over (order by display_name) as rn
    from public.svc_providers
   where bio = 'صف تجريبي للعرض — مش مزوّد حقيقي'
   order by display_name limit 8
)
update public.svc_providers p
   set rating_avg = (array[4.8,4.7,4.6,4.5,4.9,4.4,4.3,4.6])[k.rn],
       rating_count = (array[31,24,19,15,12,10,8,27])[k.rn],
       completed_orders = (array[34,26,21,17,13,11,9,29])[k.rn],
       discipline_points = 95,
       updated_at = now()
  from picked k
 where p.id = k.id;

insert into _r values (4,'(٢) تقييمات','مزوّدين بتقييم=' ||
  (select count(*)::text from public.svc_providers where bio = 'صف تجريبي للعرض — مش مزوّد حقيقي' and rating_count > 0));

-- ---------------------------------------------------------------------
-- (٣) بوستات محلية منشورة (البلد) — كلها is_test
-- ---------------------------------------------------------------------
insert into public.svc_local_posts
  (kind, title, body, media, governorate_id, area_id, village_id, audience_scope, status,
   publish_at, is_pinned, is_test, comments_enabled)
select v.kind, 'تجريبي — ' || v.title, v.body, '[]'::jsonb,
       '6f1aa50e-16e6-43ff-8a6c-fccda07d3e5e', 'a37280ec-4f92-48e5-a828-8de3f69822d7', null,
       'area', 'published', now() - (v.d || ' hours')::interval, false, true, true
  from (values
    ('announcement','تجديد شارع الجمهورية الأسبوع الجاي','أعمال الرصف بتبدأ من أول الأسبوع في شارع الجمهورية، والمرور هيتحوّل على الشارع الموازي.', 2),
    ('event','معرض صنايع البلد يوم الخميس','معرض للمهن الحرفية في ميدان فاقوس من ١٠ الصبح لـ٦ المغرب.', 5),
    ('news','مخبز جديد فتح في وسط البلد','مخبز بيبدأ الشغل من الفجر، والعيش متوفر طول اليوم.', 9),
    ('announcement','مبادرة توصيل طلبات لكبار السن','شباب القرية عملوا مبادرة توصيل مجاني لكبار السن أسبوعيًا.', 14),
    ('alert','قطع مياه في بعض الشوارع','الصيانة هتأثر على شوارع محددة من ٩ لـ٢ الظهر.', 20),
    ('initiative','حملة نظافة أمام المدارس','الحملة بتبدأ يوم السبت وتحتاج متطوعين.', 26),
    ('event','دورة صيانة موبايلات مجانية','دورة أسبوعين في مركز الشباب، التسجيل مفتوح.', 33),
    ('news','افتتاح صيدلية جديدة','الصيدلية شغالة ٢٤ ساعة وفيها توصيل.', 40)
  ) as v(kind, title, body, d);

insert into _r values (5,'(٣) بوستات','اتضاف=' ||
  (select count(*)::text from public.svc_local_posts where is_test and title like 'تجريبي — %'));

-- ---------------------------------------------------------------------
-- (٤) إعلانات سوق / وظائف منشورة — كلها is_test
-- ---------------------------------------------------------------------
insert into public.svc_job_listings
  (title, employer_name, phone, description, wage, wage_unit,
   governorate_id, area_id, village_id, seats, status, is_test, expires_at)
select 'تجريبي — ' || v.title, v.emp, '01190000000' || v.n, v.descr, v.wage, v.unit,
       '6f1aa50e-16e6-43ff-8a6c-fccda07d3e5e', 'a37280ec-4f92-48e5-a828-8de3f69822d7', null,
       v.seats, 'published', true, now() + interval '20 days'
  from (values
    ('مطلوب عامل مخزن','محل بقالة فاقوس','متابعة المخزون وتنزيل البضاعة، الشغل ٨ ساعات.', 6000, 'month', 2, 1),
    ('مطلوب سائق توك توك','مشروع توصيل','شغل يومي داخل المركز، بالتوك توك بتاعك.', 350, 'day', 1, 2),
    ('مطلوب مساعد كهربائي','ورشة الكهرباء','مساعد لأسطى كهربائي، خبرة بسيطة تكفي.', 5000, 'month', 1, 3),
    ('مطلوب بائعة في محل ملابس','محل أزياء','دوام مسائي من ٤ لـ١١.', 4500, 'month', 2, 4),
    ('مطلوب عمال تفريغ شحنة','شركة نقل','شغل يوم واحد، التحميل والتفريغ.', 400, 'day', 6, 5),
    ('مطلوب سباك مساعد','مقاولات','مساعد سباك لمشروع سكني.', 5500, 'month', 1, 6)
  ) as v(title, emp, descr, wage, unit, seats, n);

insert into _r values (6,'(٤) إعلانات','اتضاف=' ||
  (select count(*)::text from public.svc_job_listings where is_test and title like 'تجريبي — %'));

-- ---------------------------------------------------------------------
-- (٥) بعد
-- ---------------------------------------------------------------------
insert into _r values (10,'بعد · مزوّدين','إجمالي=' || (select count(*)::text from public.svc_providers)
  || ' · تجريبي=' || (select count(*)::text from public.svc_providers where is_test)
  || ' · موثّق=' || (select count(*)::text from public.svc_providers where verification_status='approved'));

insert into _r values (11,'بعد · الخدمات','خدمات من غير مزوّد موثّق في فاقوس=' ||
  (select count(*)::text from public.svc_services s where s.is_active and not exists (
     select 1 from public.svc_provider_services ps
       join public.svc_providers p on p.id = ps.provider_id
      where ps.service_id = s.id and ps.is_active and p.verification_status = 'approved'
        and public.svc_provider_in_area(p.id, 'a37280ec-4f92-48e5-a828-8de3f69822d7'))));

insert into _r values (12,'بعد · الأقسام الرئيسية','أقسام من غير متاح=' ||
  (select count(*)::text from public.svc_categories c where c.is_active and c.parent_id is null
     and coalesce((select sum((x->>'available_count')::int) from jsonb_array_elements(public.svc_catalog_summary('a37280ec-4f92-48e5-a828-8de3f69822d7')) x where x->>'id' = c.id::text),0) = 0)
  || ' · إجمالي المتاح=' ||
  (select coalesce(sum((x->>'available_count')::int),0)::text from jsonb_array_elements(public.svc_catalog_summary('a37280ec-4f92-48e5-a828-8de3f69822d7')) x));

insert into _r values (13,'بعد · الأعلى تقييمًا','مزوّدين في فاقوس بتقييم>0=' ||
  (select count(*)::text from public.svc_public_providers pp where pp.rating_count > 0
     and public.svc_provider_in_area(pp.id, 'a37280ec-4f92-48e5-a828-8de3f69822d7')));

insert into _r values (14,'بعد · البلد','بوستات منشورة=' ||
  (select count(*)::text from public.svc_local_posts where status='published')
  || ' · إعلانات منشورة=' || (select count(*)::text from public.svc_job_listings where status='published'));

insert into _r values (15,'أمان','صفوف مالية جديدة (عمولات/تسويات)=' ||
  (select count(*)::text from public.svc_commissions where created_at > now() - interval '10 minutes'));

select item, detail from _r order by ord, item;
