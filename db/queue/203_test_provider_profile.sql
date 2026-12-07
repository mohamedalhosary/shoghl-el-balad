-- 203: read-only — what the test provider account actually has stored
select p.id as provider_id, p.verification_status,
       coalesce(p.headline,'(فاضي)') as headline,
       coalesce(left(p.bio,40),'(فاضي)') as bio,
       p.years_experience, p.travel_fee,
       (select v.name_ar from public.svc_villages v where v.id = p.village_id) as primary_village,
       (select count(*) from public.svc_provider_services ps where ps.provider_id = p.id and ps.is_active) as active_services,
       (select count(*) from public.svc_provider_areas pa where pa.provider_id = p.id) as area_villages
from public.svc_providers p
join auth.users u on u.id = p.user_id
where u.phone = '01100000105';
