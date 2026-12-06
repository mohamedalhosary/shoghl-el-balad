select 'نوع مختلف' as conflict, a.name_ar, a.kind as existing_kind, v.kind as csv_kind
  from public.svc_areas a
  join public.svc_governorates g on g.id = a.governorate_id
  join (values
    ('الزقازيق'::text, 'markaz'::text),
    ('منيا القمح'::text, 'markaz'::text),
    ('الحسينيه'::text, 'markaz'::text),
    ('فاقوس'::text, 'markaz'::text),
    ('ابو حماد'::text, 'markaz'::text),
    ('بلبيس'::text, 'markaz'::text),
    ('الابراهيميه'::text, 'markaz'::text),
    ('ههيا'::text, 'markaz'::text),
    ('مشتول السوق'::text, 'markaz'::text),
    ('اولاد صقر'::text, 'markaz'::text),
    ('كفر صقر'::text, 'markaz'::text),
    ('ابو كبير'::text, 'markaz'::text),
    ('ديرب نجم'::text, 'markaz'::text),
    ('صان الحجر'::text, 'city'::text),
    ('القنايات'::text, 'city'::text),
    ('القرين'::text, 'city'::text),
    ('منشاه ابو عمر'::text, 'city'::text),
    ('العاشر من رمضان'::text, 'city'::text),
    ('الصالحيه الجديده'::text, 'city'::text)
  ) as v(norm, kind) on coalesce(a.name_norm, public.svc_norm_ar(a.name_ar)) = v.norm
 where public.svc_norm_ar(g.name_ar) = 'الشرقيه' and a.kind <> v.kind;