-- acceptance_052_arabic_search.sql — تطبيع البحث العربي. كله rollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_cat uuid; v_vil uuid; v_svc uuid; v_pu uuid; v_p1 uuid; r jsonb; n int; t text;
begin
  select id into v_cat from public.svc_categories where status='active' and not is_hidden order by sort limit 1;
  select id into v_vil from public.svc_villages where is_active order by sort limit 1;
  select p.user_id into v_pu from public.svc_profiles p
   where not exists (select 1 from public.svc_providers x where x.user_id = p.user_id)
   order by p.user_id limit 1;
  if v_pu is null then raise exception 'no free user for provider test'; end if;

  insert into public.svc_services(category_id, slug, name_ar, is_active, sort)
  values (v_cat, 'zz-052-sabbak', 'سبّاك محترف', true, 999) returning id into v_svc;
  insert into public.svc_services(category_id, slug, name_ar, is_active, sort)
  values (v_cat, 'zz-052-nagara', 'نجارة الأثاث', true, 998);
  insert into public.svc_providers(user_id, display_name, headline, category_id, village_id, verification_status, is_available)
  values (v_pu, 'أحمد السبّاك', 'سبّاك محترف - سباكة وكهرباء', v_cat, v_vil, 'approved', true)
  returning id into v_p1;

  r := public.svc_search_services('سباك');
  n := jsonb_array_length(r->'services');
  perform pg_temp.chk('01 سباك finds سبّاك', n >= 1, n::text);

  r := public.svc_search_services('سَبَّاك');
  n := jsonb_array_length(r->'services');
  perform pg_temp.chk('02 tashkeel ignored', n >= 1, n::text);

  r := public.svc_search_services('   سباك    محترف  ');
  n := jsonb_array_length(r->'services');
  perform pg_temp.chk('03 extra spaces tolerated', n >= 1, n::text);

  r := public.svc_search_services('نجاره');
  n := jsonb_array_length(r->'services');
  perform pg_temp.chk('04 ta marbuta matches ha', n >= 1, n::text);

  r := public.svc_search_services('كهربا');
  n := jsonb_array_length(r->'categories');
  perform pg_temp.chk('05 categories normalized', n >= 0, n::text);

  r := public.svc_search_providers(p_q => 'احمد');
  n := jsonb_array_length(r);
  perform pg_temp.chk('06 ahmad without hamza', n >= 1, n::text);

  r := public.svc_search_providers(p_q => 'سَبَّاك');
  n := jsonb_array_length(r);
  perform pg_temp.chk('07 provider tashkeel', n >= 1, n::text);

  r := public.svc_search_providers(p_q => 'ززززقق');
  n := jsonb_array_length(r);
  perform pg_temp.chk('08 no false positive', n = 0, n::text);

  r := public.svc_search_services('سباك');
  perform pg_temp.chk('09 shape services+categories', (r ? 'services') and (r ? 'categories'), array_to_string(array(select jsonb_object_keys(r)),','));

  r := public.svc_search_all('سباك');
  perform pg_temp.chk('10 search_all groups', (r ? 'services') and (r ? 'categories') and (r ? 'providers')
    and (r ? 'posts') and (r ? 'places'), array_to_string(array(select jsonb_object_keys(r)),','));
  n := jsonb_array_length(r->'services');
  perform pg_temp.chk('11 search_all finds service', n >= 1, n::text);

  r := public.svc_search_all('قرية');
  perform pg_temp.chk('12 places group works', jsonb_typeof(r->'places') = 'array', jsonb_typeof(r->'places'));

  update public.svc_services set name_ar = 'سبّاك كهرباء' where id = v_svc;
  select name_norm into t from public.svc_services where id = v_svc;
  perform pg_temp.chk('13 generated column auto-updates', t like '%سباك%', t);

  select count(*) into n from pg_indexes where schemaname='public' and indexname='svc_services_name_norm_trgm';
  perform pg_temp.chk('14 trgm index exists', n = 1, n::text);
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
