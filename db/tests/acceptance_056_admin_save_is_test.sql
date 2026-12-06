-- acceptance_056_admin_save_is_test.sql — is_test في حفظ القسم والخدمة. كله rollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_admin uuid; v_cat uuid; v_svc uuid; r jsonb; b boolean; n int;
begin
  select coalesce((select user_id from public.svc_admins where user_id='6157f60b-d18c-48a3-b189-a3d737cdee5d'),
                  (select user_id from public.svc_admins order by user_id limit 1)) into v_admin;
  perform set_config('request.jwt.claims', json_build_object('sub',v_admin,'role','authenticated')::text, true);

  begin
    r := public.svc_admin_category_save(jsonb_build_object('name','قسم اختبار 056','slug','zz-056-cat','status','coming_soon','is_test',true));
    v_cat := (r->>'id')::uuid;
    select is_test into b from public.svc_categories where id = v_cat;
    perform pg_temp.chk('01 category is_test=true saved', b, b::text);
  exception when others then perform pg_temp.chk('01 category is_test=true saved', false, sqlerrm); end;

  begin
    r := public.svc_admin_category_save(jsonb_build_object('name','قسم عادي 056','slug','zz-056-cat2','status','coming_soon'));
    select is_test into b from public.svc_categories where id = (r->>'id')::uuid;
    perform pg_temp.chk('02 default is_test=false', b = false, b::text);
  exception when others then perform pg_temp.chk('02 default is_test=false', false, sqlerrm); end;

  begin
    r := public.svc_admin_category_save(jsonb_build_object('id', v_cat, 'is_test', false));
    select is_test into b from public.svc_categories where id = v_cat;
    perform pg_temp.chk('03 category is_test toggled to false', b = false, b::text);
  exception when others then perform pg_temp.chk('03 category is_test toggled to false', false, sqlerrm); end;

  begin
    update public.svc_categories set is_test = true where id = v_cat;
    r := public.svc_admin_category_save(jsonb_build_object('id', v_cat, 'name','قسم اختبار 056 معدّل'));
    select is_test into b from public.svc_categories where id = v_cat;
    perform pg_temp.chk('04 update without is_test keeps value', b, b::text);
  exception when others then perform pg_temp.chk('04 update without is_test keeps value', false, sqlerrm); end;

  begin
    r := public.svc_admin_service_save(jsonb_build_object('category_id', v_cat, 'name','خدمة اختبار 056',
            'slug','zz-056-svc','is_test',true));
    v_svc := (r->>'id')::uuid;
    select is_test into b from public.svc_services where id = v_svc;
    perform pg_temp.chk('05 service is_test=true saved', b, b::text);
  exception when others then perform pg_temp.chk('05 service is_test=true saved', false, sqlerrm); end;

  begin
    r := public.svc_admin_service_save(jsonb_build_object('category_id', v_cat, 'name','خدمة عادية 056','slug','zz-056-svc2'));
    select is_test into b from public.svc_services where id = (r->>'id')::uuid;
    perform pg_temp.chk('06 service default false', b = false, b::text);
  exception when others then perform pg_temp.chk('06 service default false', false, sqlerrm); end;

  begin
    r := public.svc_admin_service_save(jsonb_build_object('id', v_svc, 'is_test', false));
    select is_test into b from public.svc_services where id = v_svc;
    perform pg_temp.chk('07 service is_test toggled to false', b = false, b::text);
  exception when others then perform pg_temp.chk('07 service is_test toggled to false', false, sqlerrm); end;

  select count(*) into n from public.svc_audit where action in ('category_save','service_save')
   and created_at > now() - interval '2 minutes';
  perform pg_temp.chk('08 audit rows written', n >= 4, n::text);

  r := public.svc_admin_category_save(jsonb_build_object('id', v_cat, 'is_test', true));
  perform pg_temp.chk('09 returns full row', (r ? 'id') and (r ? 'is_test') and (r ? 'slug'), 'ok');
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
