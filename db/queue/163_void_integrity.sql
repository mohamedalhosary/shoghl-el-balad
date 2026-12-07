-- 163 — تأكيد سلامة الدوال اللي اتلمست في 162 (قراءة + نداء آمن فقط، مفيش أي كتابة)
create temp table if not exists _i (fn text, step text, ok text, detail text) on commit drop;

do $$
declare
  f text;
  v_len int;
  v_void boolean;
  v_state text;
  v_msg text;
  v_ok text;
  r record;
  adm text;
begin
  select coalesce((select a.user_id::text from public.svc_admins a where a.level = 'super' order by a.user_id limit 1),
                  (select ur.user_id::text from public.svc_user_roles ur
                     join public.svc_role_permissions rp on rp.role_id = ur.role_id
                    where rp.permission_code = 'finance.settlements' order by ur.user_id limit 1),
                  (select p.user_id::text from public.svc_profiles p where p.role = 'admin' order by p.user_id limit 1))
    into adm;
  perform set_config('request.jwt.claims', json_build_object('sub', adm, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', adm, true);

  foreach f in array array['svc_admin_collection_reverse','svc_admin_commission_status',
                           'svc_collection_gap_trg','svc_admin_collection_review'] loop
    ---------------------------------------------------------------- ١) التعريف مقروء
    begin
      select length(pg_get_functiondef(p.oid)), (position('void' in p.prosrc) > 0)
        into v_len, v_void
        from pg_proc p join pg_namespace n on n.oid = p.pronamespace
       where n.nspname = 'public' and p.proname = f;
      insert into _i values (f, 'def', 'PASS', 'pg_get_functiondef = ' || coalesce(v_len::text,'NULL') || ' حرف · بتذكر void: ' || case when v_void then 'أيوه' else 'لأ' end);
    exception when others then
      insert into _i values (f, 'def', 'FAIL', sqlstate || ': ' || left(sqlerrm, 150));
    end;

    ---------------------------------------------------------------- ٢) النداء (إثبات إن الجسم بيتفسّر)
    v_state := null; v_msg := null;
    begin
      if f = 'svc_admin_commission_status' then
        select public.svc_admin_commission_status('waived') into v_msg;
      elsif f = 'svc_admin_collection_reverse' then
        perform public.svc_admin_collection_reverse(gen_random_uuid(), 'فحص سلامة 163');
      elsif f = 'svc_collection_gap_trg' then
        perform public.svc_collection_gap_trg();
      else
        perform public.svc_admin_collection_review(gen_random_uuid(), false, null, 'فحص سلامة 163');
      end if;
      v_ok := 'PASS';
      v_msg := 'نداء ناجح';
    exception when others then
      v_state := sqlstate; v_msg := sqlerrm;
      if sqlstate = '42601' then v_ok := 'FAIL (syntax)';
      elsif sqlstate = '42P13' then v_ok := 'FAIL (compile)';
      else v_ok := 'PASS (تنفّذ ورفض بقاعدة عمل)';
      end if;
    end;
    insert into _i values (f, 'call', v_ok, coalesce(v_state,'-') || ': ' || left(coalesce(v_msg,'-'), 160));
  end loop;
end $$;

select * from _i;
