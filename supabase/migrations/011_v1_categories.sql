-- =====================================================================
-- 011_v1_categories.sql — أقسام الإطلاق الأربعة (مواصفات V1، القسم 3.2)
-- الباقي يفضل coming_soon ومش بيتعرض كمتاح لحد ما الإدارة تفعّله.
-- البيانات القديمة (طلبات/مزوّدين) مش بتتحذف — الخدمات بتتنقل والمزوّد بيتصنّف
-- حسب أول خدمة نشطة عنده.
-- =====================================================================
begin;

-- 1) الأقسام الأربعة الأساسية
insert into public.svc_categories (slug, name_ar, icon, sort, status, is_active, requires_verification)
values
  ('plumbing-electric', 'سباكة وكهرباء', 'plumbing', 1, 'active', true, true),
  ('ac-appliances',     'صيانة تكييف وأجهزة منزلية', 'ac', 2, 'active', true, false)
on conflict (slug) do update
  set name_ar = excluded.name_ar, icon = excluded.icon, sort = excluded.sort,
      status = 'active', is_active = true;

update public.svc_categories set name_ar = 'نقل وسواقين', sort = 3, status = 'active', is_active = true where slug = 'transport';
update public.svc_categories set name_ar = 'عمالة يومية وزراعية', sort = 4, status = 'active', is_active = true where slug = 'daily-labor';
update public.svc_categories set name_ar = 'تشطيبات وصنايع تانية', sort = 11, status = 'coming_soon' where slug = 'crafts';
update public.svc_categories set sort = 12 where slug in ('cars','home','agri','tech','events','education','health');

-- 2) الخدمات تتنقل للقسم الصح
update public.svc_services set category_id = (select id from public.svc_categories where slug = 'plumbing-electric')
 where slug in ('plumbing','electric');
update public.svc_services set category_id = (select id from public.svc_categories where slug = 'ac-appliances')
 where slug = 'ac';
update public.svc_services set category_id = (select id from public.svc_categories where slug = 'daily-labor')
 where slug in ('irrigation','spraying','land-prep');

-- 3) خدمات أساسية ناقصة في الأقسام الأربعة
insert into public.svc_services (category_id, slug, name_ar, sort, is_active)
select id, v.slug, v.name_ar, v.sort, true
from public.svc_categories c
cross join (values
  ('ac-appliances','washing-machines','غسالات',1),
  ('ac-appliances','fridges','تلاجات',2),
  ('ac-appliances','stoves','بوتاجازات',3),
  ('ac-appliances','water-heaters','سخانات',4),
  ('plumbing-electric','water-leak','كشف تسريب مياه',5),
  ('plumbing-electric','appliance-install','تركيب أجهزة كهربائية',6),
  ('transport','driver','سواق خاص',5),
  ('transport','school-run','توصيل مدارس',6),
  ('daily-labor','farm-labor','عمالة زراعية',5),
  ('daily-labor','moving-help','مساعد نقل',6)
) as v(cat_slug, slug, name_ar, sort)
where c.slug = v.cat_slug
on conflict (category_id, slug) do nothing;

-- 4) المزوّد بيتصنّف حسب أول خدمة نشطة عنده
update public.svc_providers p
   set category_id = m.cat_id
  from (
    select distinct on (ps.provider_id) ps.provider_id, c.id as cat_id
      from public.svc_provider_services ps
      join public.svc_services s on s.id = ps.service_id
      join public.svc_categories c on c.slug = case
        when s.slug in ('plumbing','electric','water-leak','appliance-install') then 'plumbing-electric'
        when s.slug in ('ac','washing-machines','fridges','stoves','water-heaters') then 'ac-appliances'
        when s.slug in ('tuktuk','quarter-truck','light-orders','furniture-move','driver','school-run') then 'transport'
        when s.slug in ('irrigation','spraying','land-prep','harvest','build-labor','loading','helpers','farm-labor','moving-help') then 'daily-labor'
      end
     where ps.is_active
     order by ps.provider_id, ps.price_min nulls last
  ) m
 where p.id = m.provider_id;

commit;
