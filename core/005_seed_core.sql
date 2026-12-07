-- =====================================================================
-- 005_seed_core.sql — داتا الأساس: المكان، الأقسام العشرة، الخدمات، مزوّدين تجريبيين، عروض
-- كل حاجة متعلّمة «تجريبي» (is_test = true) وتتقفل من سويتش الإدارة
-- =====================================================================
set client_min_messages = warning;

-- ---------- الإعدادات ----------
update public.svc_settings set support_phone = coalesce(support_phone, '01212556642'),
  min_order_amount = 150, commission_rate = 0.10, commission_rate_after = 0.10,
  commission_promo_until = coalesce(commission_promo_until, now() + interval '3 months')
where id = 1;

-- ---------- المكان ----------
insert into public.svc_governorates (slug, name_ar, sort) values ('sharqia', 'الشرقية', 1)
on conflict (slug) do update set name_ar = excluded.name_ar;

insert into public.svc_areas (governorate_id, kind, slug, name_ar, is_open, sort)
select g.id, v.kind, v.slug, v.name_ar, v.is_open, v.sort
from public.svc_governorates g,
(values ('markaz','faqous-markaz','مركز فاقوس', true, 1),
        ('city','faqous-city','مدينة فاقوس', true, 2),
        ('markaz','abu-hammad-markaz','مركز أبو حماد', false, 3),
        ('city','zagazig-city','مدينة الزقازيق', false, 4)) as v(kind, slug, name_ar, is_open, sort)
where g.slug = 'sharqia'
on conflict (governorate_id, slug) do update set name_ar = excluded.name_ar, is_open = excluded.is_open;

insert into public.svc_villages (area_id, slug, name_ar, is_open, sort)
select a.id, v.slug, v.name_ar, true, v.sort
from public.svc_areas a,
(values ('arab-darwish','عرب درويش', 1),
        ('umm-ajram','أم عجرم', 2)) as v(slug, name_ar, sort)
where a.slug = 'faqous-markaz'
on conflict (area_id, slug) do update set name_ar = excluded.name_ar;

-- ---------- الأقسام العشرة ----------
-- أول 3 أقسام متاحة في النسخة الأولى، والباقي «قريبًا» مقفول
insert into public.svc_categories (slug, name_ar, icon, sort, status) values
 ('crafts','صنايع','handyman',1,'active'),
 ('transport','نقل وتوصيل','truck',2,'active'),
 ('daily-labor','عمالة يومية','workers',3,'active'),
 ('cars','سيارات','car',4,'coming_soon'),
 ('home','خدمات منزل','home',5,'coming_soon'),
 ('agri','زراعة ومواشي','agri',6,'coming_soon'),
 ('tech','تقنية','device',7,'coming_soon'),
 ('events','مناسبات','event',8,'coming_soon'),
 ('education','تعليم','book',9,'coming_soon'),
 ('health','صحة','health',10,'coming_soon')
on conflict (slug) do update set name_ar = excluded.name_ar, icon = excluded.icon,
  sort = excluded.sort, status = excluded.status;

-- ---------- الخدمات ----------
insert into public.svc_services (category_id, slug, name_ar, sort, needs_license)
select c.id, s.slug, s.name_ar, s.sort, s.needs_license
from public.svc_categories c
join (values
 ('crafts','plumbing','سباكة',1,false), ('crafts','electric','كهرباء',2,false),
 ('crafts','carpentry','نجارة',3,false), ('crafts','blacksmith','حدادة',4,false),
 ('crafts','painting','نقاشة',5,false), ('crafts','tiles','بالط ورخام',6,false),
 ('crafts','alumetal','ألوميتال',7,false), ('crafts','ac','تكييف',8,false),
 ('crafts','building','بناء',9,false),
 ('transport','tuktuk','توك توك',1,false), ('transport','quarter-truck','ربع نقل',2,false),
 ('transport','light-orders','طلبات خفيفة',3,false), ('transport','furniture-move','نقل أثاث',4,false),
 ('daily-labor','harvest','حصاد',1,false), ('daily-labor','build-labor','بناء',2,false),
 ('daily-labor','loading','تحميل',3,false), ('daily-labor','helpers','مساعدين',4,false),
 ('cars','mechanic','ميكانيكا',1,false), ('cars','car-electric','كهرباء سيارات',2,false),
 ('cars','bodywork','سمكرة',3,false), ('cars','car-wash','غسيل',4,false),
 ('cars','tires','إطارات',5,false),
 ('home','cleaning','تنظيف',1,false), ('home','pest','مكافحة حشرات',2,false),
 ('home','carpet','غسيل سجاد',3,false),
 ('agri','irrigation','ري',1,false), ('agri','spraying','رش',2,false),
 ('agri','vet','بيطري',3,true), ('agri','land-prep','تجهيز أرض',4,false),
 ('tech','mobile-repair','تصليح موبايل',1,false), ('tech','networks','شبكات',2,false),
 ('tech','cameras','كاميرات',3,false),
 ('events','furniture-rent','فرش وكراسي',1,false), ('events','photo','تصوير',2,false),
 ('events','wedding-setup','تجهيز أفراح',3,false),
 ('education','tutoring','دروس خصوصية',1,true), ('education','revision','مراجعات',2,true),
 ('health','home-nursing','تمريض منزلي',1,true), ('health','physio','علاج طبيعي',2,true),
 ('health','vitals','قياس ضغط وسكر',3,true)
) as s(cat_slug, slug, name_ar, sort, needs_license) on s.cat_slug = c.slug
on conflict (category_id, slug) do update set name_ar = excluded.name_ar,
  sort = excluded.sort, needs_license = excluded.needs_license;

-- ---------- مزوّدين تجريبيين ----------
do $$
declare
  v_arab uuid; v_umm uuid; a_faqous uuid; g_sharqia uuid;
  d record; pid uuid;
begin
  select id into g_sharqia from public.svc_governorates where slug = 'sharqia';
  select id into a_faqous from public.svc_areas where slug = 'faqous-markaz';
  select id into v_arab from public.svc_villages where slug = 'arab-darwish';
  select id into v_umm from public.svc_villages where slug = 'umm-ajram';

  for d in select * from (values
    ('أسطى محمود السباك','crafts','plumbing','سباكة وتركيب سخانات',12,94,4.7,31,true,'01000000101','arab'),
    ('أسطى سيد الكهربائي','crafts','electric','كهرباء منازل ولوحات',8,88,4.5,22,false,'01000000102','arab'),
    ('أسطى رمضان النجار','crafts','carpentry','نجارة موبيليا وأبواب',15,72,4.2,9,false,'01000000103','umm'),
    ('أسطى علاء النقاش','crafts','painting','نقاشة وديكورات',6,91,4.6,17,false,'01000000104','arab'),
    ('أسطى طارق التكييف','crafts','ac','تكييف وتبريد',9,86,4.4,14,false,'01000000105','umm'),
    ('عم رجب ربع نقل','transport','quarter-truck','نقل وتوصيل داخل المركز',7,80,4.1,26,false,'01000000106','arab'),
    ('عم صابر التوك توك','transport','tuktuk','توصيل سريع داخل القرية',4,68,3.9,12,false,'01000000107','umm'),
    ('أسطى كريم البلاط','crafts','tiles','بلاط ورخام وسيراميك',10,85,4.4,16,false,'01000000108','arab'),
    ('عم مصطفى الحمّال','daily-labor','loading','تحميل وتنزيل وشغل يومية',3,76,4.0,8,false,'01000000109','arab'),
    ('عم إبراهيم نقل الأثاث','transport','furniture-move','نقل أثاث وعفش',9,81,4.2,13,false,'01000000110','umm'),
    ('عم سامي الحصاد','daily-labor','harvest','حصاد وزرع باليومية',6,78,4.1,9,false,'01000000111','arab'),
    ('أسطى وليد المساعدين','daily-labor','helpers','مساعدين وشغل يومية',5,84,4.3,11,true,'01000000112','umm')
  ) as t(name, cat, svc, headline, years, points, rating, reviews, featured, phone, vill) loop
    select id into pid from public.svc_providers where phone = d.phone and is_test;
    if pid is null then
      insert into public.svc_providers (display_name, category_id, headline, bio, years_experience,
        phone, village_id, area_id, governorate_id, verification_status, discipline_points,
        rating_avg, rating_count, completed_orders, is_featured, featured_until, is_test, travel_fee)
      select d.name, c.id, d.headline, 'مزوّد تجريبي لمرحلة الاختبار. البيانات توضيحية.',
        d.years, d.phone, case when d.vill = 'arab' then v_arab else v_umm end,
        a_faqous, g_sharqia, 'approved', d.points, d.rating, d.reviews,
        greatest(d.reviews - 3, 0), d.featured, case when d.featured then now() + interval '30 days' end,
        true, 15
      from public.svc_categories c where c.slug = d.cat
      returning id into pid;
    end if;
    update public.svc_providers set display_name = d.name, headline = d.headline,
      category_id = (select id from public.svc_categories where slug = d.cat), updated_at = now()
     where id = pid;
    insert into public.svc_provider_services (provider_id, service_id, price_min, price_max)
    select pid, s.id, 80 + (d.years * 5), 250 + (d.years * 10)
    from public.svc_services s where s.slug = d.svc
    on conflict (provider_id, service_id) do nothing;
    insert into public.svc_provider_areas (provider_id, village_id)
    values (pid, case when d.vill = 'arab' then v_arab else v_umm end)
    on conflict do nothing;
    for i in 0..6 loop
      insert into public.svc_provider_hours (provider_id, weekday, from_time, to_time, is_off)
      values (pid, i, '09:00', '21:00', i = 5)
      on conflict (provider_id, weekday) do update set from_time = '09:00', to_time = '21:00', is_off = excluded.is_off;
    end loop;
  end loop;
end $$;

-- ---------- عروض وخصومات تجريبية ----------
insert into public.svc_offers (provider_id, title, body, discount_type, value, ends_at, is_test)
select p.id, o.title, o.body, o.dtype, o.val, now() + interval '20 days', true
from public.svc_providers p
join (values
  ('أسطى محمود السباك','خصم على تركيب السخان','خصم 10% على تركيب سخانات لحد آخر الشهر','percent',10),
  ('أسطى سيد الكهربائي','فحص كهرباء مجاني','فحص لوحة الكهرباء مجاني مع أي شغل','amount',50),
  ('م. أحمد الموبايل','خصم على شاشة الموبايل','خصم 30 جنيه على تغيير الشاشة','amount',30)
) as o(pname, title, body, dtype, val) on o.pname = p.display_name
where not exists (select 1 from public.svc_offers x where x.provider_id = p.id and x.title = o.title);
