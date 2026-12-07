-- 202: read-only — any provider not approved (needed for the direct-order guard behavioral test)
select p.id, p.display_name, p.verification_status, p.category_id,
       (select v.name_ar from public.svc_villages v where v.id = p.village_id) as village,
       (select u.phone from auth.users u where u.id = p.user_id) as phone
from public.svc_providers p
where p.verification_status <> 'approved'
order by p.created_at desc;
