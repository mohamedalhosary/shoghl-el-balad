select v.name_ar as izba, pv.name_ar as village, a.name_ar as markaz, g.name_ar as governorate
  from public.svc_villages v
  join public.svc_villages pv on pv.id = v.parent_village_id
  join public.svc_areas a on a.id = v.area_id
  join public.svc_governorates g on g.id = a.governorate_id
 where v.kind = 'izba'
 limit 5;