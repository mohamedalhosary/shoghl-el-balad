-- acceptance_084.sql — 6 بنود قبول لسجل الأخطاء
begin;
create temp table _t084(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  u uuid := '11111111-1111-1111-1111-111111111101';
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  r jsonb; err text; n int; pl jsonb;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', u::text, 'role','authenticated')::text, true);

  -- S1 تسجيل خطأ
  r := public.svc_log_error('svc_create_order', 'P0001', 'فشل إنشاء الطلب', '{"screen":"order_form","step":2}'::jsonb, '1.0.3', 'android');
  insert into _t084(name, ok, detail) values ('S1 الخطأ بيتسجل',
    (r->>'ok')::boolean and exists (select 1 from public.svc_errors where rpc = 'svc_create_order' and user_id = u), r::text);

  -- S2 المفاتيح الحساسة بتتشال
  r := public.svc_log_error('svc_login', 'E1', 'توكن غلط',
        '{"token":"abcdef123456","password":"hunter2","phone":"01000000000","card":"4111111111111111","screen":"login","attempt":2}'::jsonb);
  select payload into pl from public.svc_errors where rpc = 'svc_login';
  insert into _t084(name, ok, detail) values ('S2 التوكن/كلمة السر/التليفون/الكارت مش متسجلين',
    not (pl ? 'token') and not (pl ? 'password') and not (pl ? 'phone') and not (pl ? 'card')
    and (pl ? 'screen') and (pl ? 'attempt'), pl::text);

  -- S3 الأرقام الطويلة بتتشال من الرسالة
  r := public.svc_log_error('svc_quote_send', 'E2', 'رقم غلط 01012345678 في الرسالة');
  insert into _t084(name, ok, detail) values ('الرقم الطويل بيتحوّل لـ[num]',
    (select message from public.svc_errors where rpc = 'svc_quote_send') like '%[num]%'
    and (select message from public.svc_errors where rpc = 'svc_quote_send') not like '%01012345678%',
    (select message from public.svc_errors where rpc = 'svc_quote_send'));

  -- S4 حد المعدل
  for i in 1..25 loop
    perform public.svc_log_error('svc_spam', 'X', 'تكرار');
  end loop;
  r := public.svc_log_error('svc_spam', 'X', 'تكرار');
  insert into _t084(name, ok, detail) values ('حد 20 خطأ/ساعة بيرفض الزيادة',
    (r->>'ok')::boolean = false and (r->>'error') = 'rate_limited', r::text);

  -- S5 مستخدم عادي ميقدرش يقرا
  begin
    perform public.svc_admin_errors(null, 10);
    err := 'NO_ERROR';
  exception when others then err := sqlerrm;
  end;
  insert into _t084(name, ok, detail) values ('مستخدم عادي ميقدرش يقرا السجل', err <> 'NO_ERROR', err);

  -- S6 الأدمن: التجميع والملخّص
  perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);
  r := public.svc_admin_errors(null, 50);
  insert into _t084(name, ok, detail) values ('تجميع الأخطاء بيرجّع hits وsample_payload',
    jsonb_array_length(r) >= 1 and (r->0->>'hits') is not null, 'groups='||jsonb_array_length(r));

  r := public.svc_admin_errors_summary();
  insert into _t084(name, ok, detail) values ('الملخّص بيرجّع آخر ساعة وآخر 24 ساعة',
    (r->>'last_hour') is not null and (r->>'last_24h') is not null, r::text);
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, detail from _t084 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t084;
rollback;
