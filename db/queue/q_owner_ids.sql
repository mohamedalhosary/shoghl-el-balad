-- قراءة بس: مين صاحب التوكنز، وأعمدة svc_profiles.
select 'أ: أعمدة svc_profiles'::text as s,
  (select string_agg(column_name, ', ' order by ordinal_position)
     from information_schema.columns where table_schema='public' and table_name='svc_profiles') as d
union all
select 'ب: أصحاب التوكنز',
  (select string_agg(coalesce(p.full_name, p.name, '?') || ' · ' || left(p.user_id::text, 8) || ' · ' || coalesce(p.phone,'—'), ' | ')
     from public.svc_profiles p
    where p.user_id in ('6ea891b3-9f02-4266-bbc3-0c09caa6ef24'::uuid, '641b62bb-0d11-4940-88e4-f84eb1fc5238'::uuid));
