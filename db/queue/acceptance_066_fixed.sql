begin;
create temp table _t066(n serial, name text, ok boolean, detail text) on commit drop;
grant all on _t066 to authenticated;
grant all on sequence _t066_n_seq to authenticated;  -- إصلاح: الملف الأصلي مكان بياخد صلاحية الـsequence فالـinsert بيفشل
select set_config('request.jwt.claims', json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);
do $$
declare r jsonb; v text;
begin
  -- J1: view بترجّع أعمدة التواصل
  perform set_config('role','authenticated',true);
  perform public.svc_admin_settings_patch(jsonb_build_object('contact_email','a@b.c','contact_whatsapp','+201000000001','contact_address','القاهرة'),'اختبار 066');
  select contact_email||'|'||contact_whatsapp||'|'||contact_address into v from public.svc_public_settings;
  insert into _t066(name, ok, detail) values ('J1 svc_public_settings بترجّع بيانات التواصل', v = 'a@b.c|+201000000001|القاهرة', v);
  -- J2: null بيمسح
  r := public.svc_admin_settings_patch(jsonb_build_object('contact_whatsapp', null),'اختبار 066');
  insert into _t066(name, ok, detail) values ('J2 null بيمسح القيمة', (r->>'contact_whatsapp') is null and (r->>'contact_email') = 'a@b.c', coalesce(r->>'contact_whatsapp','null')||' / '||coalesce(r->>'contact_email','null'));
  -- J3: النص الفاضي بيمسح كمان
  r := public.svc_admin_settings_patch(jsonb_build_object('contact_address',''),'اختبار 066');
  insert into _t066(name, ok, detail) values ('J3 النص الفاضي بيمسح', (r->>'contact_address') is null, coalesce(r->>'contact_address','null'));
  -- J4: المفتاح الغايب بيسيب القيمة
  r := public.svc_admin_settings_patch(jsonb_build_object('support_phone','+201000000009'),'اختبار 066');
  insert into _t066(name, ok, detail) values ('J4 المفتاح الغايب مش بيمسح الباقي', (r->>'contact_email')='a@b.c' and (r->>'support_phone')='+201000000009', coalesce(r->>'contact_email','null'));
  -- J5: المفتاح المجهول لسه بيترفض
  begin
    perform public.svc_admin_settings_patch(jsonb_build_object('nope', 1),'اختبار 066');
    v := 'NO_ERROR';
  exception when others then v := sqlerrm;
  end;
  insert into _t066(name, ok, detail) values ('J5 المفتاح المجهول بيترفض', v like '%غير معروفة%', v);
  reset role;
end $$;
select n, case when ok then 'PASS' else 'FAIL' end result, name, detail from _t066 order by n;
select count(*) filter (where ok) passed, count(*) total from _t066;
rollback;
