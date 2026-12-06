-- acceptance_049_provider_doc_history.sql — سجل مستندات المزوّد. كله rollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_pu uuid; v_p1 uuid; v_res uuid; v_admin uuid; v_doc uuid; r jsonb; n int; t text;
begin
  select p.user_id, p.id into v_pu, v_p1 from public.svc_providers p
   where p.user_id is not null and p.verification_status='approved' order by p.id limit 1;
  select user_id into v_res from public.svc_profiles where role='resident' order by user_id limit 1;
  select user_id into v_admin from public.svc_admins order by user_id limit 1;

  -- 01 المزوّد يضيف مستند → حدث added
  perform set_config('request.jwt.claims', json_build_object('sub',v_pu,'role','authenticated')::text, true);
  begin
    r := public.svc_provider_doc_add('id_front', v_pu::text||'/docs/id1.webp');
    select count(*) into n from public.svc_provider_doc_history where provider_id=v_p1 and event_type in ('added','requested');
    perform pg_temp.chk('01 add logged', n>=1, n::text||' / '||coalesce(r::text,'-'));
  exception when others then perform pg_temp.chk('01 add logged', false, sqlerrm); end;

  select id into v_doc from public.svc_provider_docs where provider_id=v_p1 order by created_at desc limit 1;

  -- 02 الأدمن يراجع → حدث reviewed بالحالة الجديدة
  perform set_config('request.jwt.claims', json_build_object('sub',v_admin,'role','authenticated')::text, true);
  begin
    r := public.svc_admin_doc_review(v_doc, true, 'مقبول');
    select to_status into t from public.svc_provider_doc_history
      where doc_id=v_doc and event_type='reviewed' order by created_at desc limit 1;
    perform pg_temp.chk('02 review logged', t is not null, coalesce(t,'-'));
  exception when others then perform pg_temp.chk('02 review logged', false, sqlerrm); end;

  -- 03 المزوّد يقرأ سجله
  perform set_config('request.jwt.claims', json_build_object('sub',v_pu,'role','authenticated')::text, true);
  begin
    r := public.svc_provider_doc_history_list(null, 50);
    perform pg_temp.chk('03 provider reads own history', (r->>'ok')::boolean and (r->>'count')::int>=2, (r->>'count'));
  exception when others then perform pg_temp.chk('03 provider reads own history', false, sqlerrm); end;

  -- 04 مستخدم تاني ممنوع
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  begin
    r := public.svc_provider_doc_history_list(v_doc, 50);
    perform pg_temp.chk('04 other user rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('04 other user rejected', true, sqlerrm); end;

  -- 05 الأدمن يقرأ سجل أي مزوّد
  perform set_config('request.jwt.claims', json_build_object('sub',v_admin,'role','authenticated')::text, true);
  begin
    r := public.svc_provider_doc_history_list(v_doc, 50);
    perform pg_temp.chk('05 admin reads provider history', (r->>'ok')::boolean and (r->>'count')::int>=2, (r->>'count'));
  exception when others then perform pg_temp.chk('05 admin reads provider history', false, sqlerrm); end;

  -- 06 تغيير الملف بيسجّل updated
  perform set_config('request.jwt.claims', json_build_object('sub',v_admin,'role','authenticated')::text, true);
  update public.svc_provider_docs set expires_at = now() + interval '1 year' where id = v_doc;
  select count(*) into n from public.svc_provider_doc_history where doc_id=v_doc and event_type='updated';
  perform pg_temp.chk('06 expiry change logged as updated', n=1, n::text);

  -- 07 الكتابة المباشرة ممنوعة
  begin
    set local role authenticated;
    insert into public.svc_provider_doc_history(doc_id, provider_id, event_type) values (v_doc, v_p1, 'hack');
    reset role;
    perform pg_temp.chk('07 direct insert blocked', false, 'الكتابة عدّت');
  exception when others then
    begin reset role; exception when others then null; end;
    perform pg_temp.chk('07 direct insert blocked', true, sqlerrm);
  end;
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
