select 'مركز/مدينة موجود مش في الملف' as note, a.kind, a.name_ar, a.slug
  from public.svc_areas a
  join public.svc_governorates g on g.id = a.governorate_id
 where public.svc_norm_ar(g.name_ar) = 'الشرقيه'
   and a.parent_area_id is null
   and a.kind in ('markaz','city','district','neighborhood')
   and coalesce(a.name_norm, public.svc_norm_ar(a.name_ar)) not in (
     ('الزقازيق'),
     ('منيا القمح'),
     ('الحسينيه'),
     ('فاقوس'),
     ('ابو حماد'),
     ('بلبيس'),
     ('الابراهيميه'),
     ('ههيا'),
     ('مشتول السوق'),
     ('اولاد صقر'),
     ('كفر صقر'),
     ('ابو كبير'),
     ('ديرب نجم'),
     ('صان الحجر'),
     ('القنايات'),
     ('القرين'),
     ('منشاه ابو عمر'),
     ('العاشر من رمضان'),
     ('الصالحيه الجديده')
   );