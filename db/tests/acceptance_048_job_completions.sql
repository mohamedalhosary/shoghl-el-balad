-- acceptance_048_job_completions.sql — سجل إتمام الشغل. كله rollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_res uuid; v_other uuid; v_pu uuid; v_p1 uuid; v_svc uuid; v_village uuid; v_order uuid; v_job uuid;
        r jsonb; t text; n int; b boolean;
begin
  select user_id into v_res from public.svc_profiles where role='resident' order by user_id limit 1;
  select user_id into v_other from public.svc_profiles where role='resident' and user_id <> v_res order by user_id limit 1;
  select p.user_id, p.id into v_pu, v_p1 from public.svc_providers p where p.user_id is not null and p.verification_status='approved' limit 1;
  select s.id into v_svc from public.svc_services s join public.svc_categories c on c.id=s.category_id where s.is_active and c.status='active' limit 1;
  select id into v_village from public.svc_villages where is_active limit 1;

  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v_order := (public.svc_create_order_draft(v_svc,'طلب اختبار إتمام الشغل',v_village,'عنوان',30.1,31.2,
              now()+interval '2 days', array[v_p1], 500, 'quotes', null))->>'id';

  insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status)
  values ('TEST-'||substr(gen_random_uuid()::text,1,8), v_order::uuid, v_res, v_p1, v_svc, v_village, 500, 'in_progress')
  returning id into v_job;

  select count(*) into n from public.svc_job_completions where job_id = v_job;
  perform pg_temp.chk('01 no completion while in_progress', n=0, n::text);

  update public.svc_jobs set status='provider_done', provider_done_at=now() where id=v_job;
  select count(*), (max(declared_at) is not null) into n, b from public.svc_job_completions where job_id=v_job;
  perform pg_temp.chk('02 completion on provider_done', n=1 and b, n::text||' / declared='||b::text);

  update public.svc_jobs set status='completed', completed_at=now(), final_price=520,
         collected_amount=520, collection_method='cash' where id=v_job;
  select (confirmed_at is not null) into b from public.svc_job_completions where job_id=v_job;
  perform pg_temp.chk('03 confirmed_at set', b, b::text);

  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  r := public.svc_job_completion_get(v_job);
  perform pg_temp.chk('04 resident can read', (r->>'ok')::boolean and (r->>'found')::boolean, (r->>'found'));

  if v_other is not null then
    perform set_config('request.jwt.claims', json_build_object('sub',v_other,'role','authenticated')::text, true);
    begin
      r := public.svc_job_completion_get(v_job);
      perform pg_temp.chk('05 other user rejected', false, 'المتوقع خطأ لكن نجح');
    exception when others then perform pg_temp.chk('05 other user rejected', true, sqlerrm); end;
  else
    perform pg_temp.chk('05 other user rejected', true, 'مفيش مستخدم تاني في البيانات');
  end if;

  perform set_config('request.jwt.claims', json_build_object('sub',v_pu,'role','authenticated')::text, true);
  begin
    r := public.svc_job_completion_note(v_job, 'اتسلّم كامل');
    select provider_note into t from public.svc_job_completions where job_id=v_job;
    perform pg_temp.chk('06 provider note saved', (r->>'ok')::boolean and t='اتسلّم كامل', t);
  exception when others then perform pg_temp.chk('06 provider note saved', false, sqlerrm); end;

  insert into storage.objects (id,bucket_id,name,owner,metadata)
  values (gen_random_uuid(),'svc-proofs', v_pu::text||'/jobs/'||v_job::text||'/1.webp', v_pu,
          '{"size":220000,"mimetype":"image/webp"}'::jsonb);
  begin
    r := public.svc_job_completion_proofs(v_job, array[v_pu::text||'/jobs/'||v_job::text||'/1.webp']);
    perform pg_temp.chk('07 proof accepted', (r->>'ok')::boolean and (r->>'count')::int=1, (r->>'count'));
  exception when others then perform pg_temp.chk('07 proof accepted', false, sqlerrm); end;

  begin
    r := public.svc_job_completion_proofs(v_job, array['someone/jobs/x/1.webp']);
    perform pg_temp.chk('08 foreign proof path rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('08 foreign proof path rejected', true, sqlerrm); end;

  begin
    r := public.svc_job_completion_proofs(v_job, array[v_pu::text||'/jobs/'||v_job::text||'/missing.webp']);
    perform pg_temp.chk('09 missing proof file rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('09 missing proof file rejected', true, sqlerrm); end;

  declare v_job2 uuid; v_order2 uuid;
  begin
    perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
    v_order2 := (public.svc_create_order_draft(v_svc,'طلب تاني للاختبار',v_village,'عنوان',30.1,31.2,
                 now()+interval '2 days', array[v_p1], 500, 'quotes', null))->>'id';
    insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status)
    values ('TEST-'||substr(gen_random_uuid()::text,1,8), v_order2::uuid, v_res, v_p1, v_svc, v_village, 500, 'in_progress')
    returning id into v_job2;
    begin
      r := public.svc_job_completion_note(v_job2, 'لسه');
      perform pg_temp.chk('10 note before declared rejected', false, 'المتوقع خطأ لكن نجح');
    exception when others then perform pg_temp.chk('10 note before declared rejected', true, sqlerrm); end;
  end;

  begin
    set local role authenticated;
    insert into public.svc_job_completions(job_id, order_id) values (v_job, v_order::uuid);
    reset role;
    perform pg_temp.chk('11 direct insert blocked', false, 'الكتابة عدّت');
  exception when others then
    begin reset role; exception when others then null; end;
    perform pg_temp.chk('11 direct insert blocked', true, sqlerrm);
  end;
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
