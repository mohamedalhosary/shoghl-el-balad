select 'محافظات' as level, count(*) as n from public.svc_governorates
union all select 'مراكز', count(*) from public.svc_areas where kind = 'markaz'
union all select 'مدن', count(*) from public.svc_areas where kind = 'city'
union all select 'قرى', count(*) from public.svc_villages where kind = 'village'
union all select 'عزب في svc_areas (أبوها مركز)', count(*) from public.svc_areas where kind in ('izba','ezba')
union all select 'عزب في svc_villages (تحت قرية)', count(*) from public.svc_villages where kind in ('izba','ezba');