-- acceptance_094.sql — 9 بنود قبول لفلترة المناطق (094)
begin;
create temp table _t094(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  u uuid := '11111111-1111-1111-1111-111111111101';
  a uuid; b uuid; v_b uuid; prov_out uuid; r jsonb; err text;
  n_expected int; n_got int;
begin
  -- مركز فيه أكبر عدد مزوّدين، ومركز تاني مختلف
  -- بنفضّل مزوّد حقيقي؛ ولو مفيش (إحنا لسه في مرحلة تجربة) بنقبل is_test.
  select area_id into a from (
    select p.area_id, count(*) c, bool_or(not p.is_test) real_one from public.svc_providers p
     where p.verification_status = 'approved' and p.area_id is not null
     group by 1 order by real_one desc, c desc limit 1) t;
  select id into b from public.svc_areas
   where kind in ('markaz','city') and not is_test and id <> a order by name_ar limit 1;
  select id into v_b from public.svc_villages where area_id = b and is_active limit 1;
  select id into prov_out from public.svc_providers
   where verification_status = 'approved' and area_id = b
   order by is_test limit 1;

  if a is null or b is null then
    insert into _t094(name, ok, detail) values ('كل البنود', null, 'SKIP: مفيش مراكز/مزوّدين كفاية');
    return;
  end if;

  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);

  -- S1 تعيين المنطقة
  r := public.svc_profile_set_home_area(a);
  insert into _t094(name, ok, detail) values ('S1 svc_profile_set_home_area بيكتب area_id ويرجّع home_area_id',
    (r->>'ok')::boolean and (r->>'home_area_id') = a::text
    and (select area_id from public.svc_profiles where user_id = u) = a,
    r::text);

  -- S2 قراءة المنطقة
  r := public.svc_profile_me_areas();
  insert into _t094(name, ok, detail) values ('S2 svc_profile_me_areas بترجّع home_area_id والاسم',
    (r->>'home_area_id') = a::text and (r->>'needs_area')::boolean = false
    and coalesce(r->>'home_area_name','') <> '',
    r::text);

  -- S3 البحث عن المزوّدين محصور في المنطقة
  r := public.svc_search_providers();
  n_got := jsonb_array_length(r);
  select count(*) into n_expected from public.svc_public_providers pp
   where public.svc_provider_in_area(pp.id, a)
     and (not coalesce((select hide_test_data from public.svc_settings where id = 1), false) or not pp.is_test);
  insert into _t094(name, ok, detail) values ('S3 svc_search_providers كل النتائج جوه منطقتي',
    jsonb_typeof(r) = 'array'
    and not exists (select 1 from jsonb_array_elements(r) x
                     where not public.svc_provider_in_area((x->>'id')::uuid, a))
    and n_got = least(20, n_expected),
    'returned=' || n_got || ' in_area=' || n_expected);

  -- S4 p_area بياخد الأولوية
  if v_b is null then
    insert into _t094(name, ok, detail) values ('S4 p_area بياخد الأولوية', null, 'SKIP: مفيش قرية في المركز التاني');
  else
    r := public.svc_search_providers(p_village => v_b);
    insert into _t094(name, ok, detail) values ('S4 p_village بياخد الأولوية على منطقتي',
      jsonb_typeof(r) = 'array'
      and not exists (select 1 from jsonb_array_elements(r) x
                       where not public.svc_provider_in_village((x->>'id')::uuid, v_b)),
      'returned=' || jsonb_array_length(r));
  end if;

  -- S5 تفاصيل مزوّد بره منطقتي = exception
  if prov_out is null then
    insert into _t094(name, ok, detail) values ('S5 مزوّد بره المنطقة بيترفض', null, 'SKIP: مفيش مزوّد في المركز التاني');
  else
    begin
      perform public.svc_provider_detail(prov_out);
      err := 'NO_ERROR';
    exception when others then err := sqlerrm;
    end;
    insert into _t094(name, ok, detail) values ('S5 svc_provider_detail لمزوّد بره منطقتي بترمي exception',
      err <> 'NO_ERROR' and err like '%مش شغال في منطقتك%', err);
  end if;

  -- S6 المنشورات: مفيش حاجة من مركز تاني
  select count(*) into n_expected
    from public.svc_local_posts p
   where p.status = 'published'
     and (not coalesce((select hide_test_data from public.svc_settings where id = 1), false) or not p.is_test)
     and coalesce(p.publish_at, p.created_at) <= now()
     and (p.expires_at is null or p.expires_at > now())
     and (p.area_id = a
          or p.village_id in (select x.id from public.svc_villages x where x.area_id = a)
          or (p.audience_scope = 'governorate'
              and p.governorate_id = (select governorate_id from public.svc_areas where id = a))
          or p.audience_scope = 'country');
  r := public.svc_local_feed();
  insert into _t094(name, ok, detail) values ('S6 svc_local_feed مفيش منشور من مركز تاني',
    jsonb_typeof(r) = 'array' and jsonb_array_length(r) = least(20, n_expected),
    'returned=' || jsonb_array_length(r) || ' expected=' || n_expected);

  -- S7 كتالوج الخدمات بيتأثر بالمنطقة
  r := public.svc_catalog_v2(false, null);
  insert into _t094(name, ok, detail) values ('S7 svc_catalog_v2 بترجّع شجرة فيها availability',
    jsonb_typeof(r) = 'array' and not (r ? 'needs_area'),
    'mains=' || jsonb_array_length(r));

  -- S8 توفر خدمة بيرجّع state
  r := public.svc_service_availability((select id from public.svc_services where is_active limit 1), a);
  insert into _t094(name, ok, detail) values ('S8 svc_service_availability بترجّع state للخدمة في منطقتي',
    (r ? 'state') and (r->>'state') is not null, r::text);

  -- S9 من غير منطقة = needs_area (مش كل الشرقية)
  update public.svc_profiles set area_id = null, village_id = null where user_id = u;
  r := public.svc_search_providers();
  insert into _t094(name, ok, detail) values ('S9 من غير منطقة بترجّع needs_area بدل الكل',
    (r->>'needs_area')::boolean = true and (r->>'message') like '%منطقتك%',
    r::text);
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, left(detail, 160) detail
  from _t094 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t094;
rollback;
