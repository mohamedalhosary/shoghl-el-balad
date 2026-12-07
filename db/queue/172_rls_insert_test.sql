-- 172 — اختبار إدراج حقيقي كـauthenticated على svc_device_tokens (بيتنضف في 173)
begin;
select set_config('request.jwt.claims',
  json_build_object('sub', (select user_id::text from public.svc_profiles where phone = '01100000106'),
                    'role', 'authenticated', 'aud', 'authenticated')::text, true);
select set_config('request.jwt.claim.sub', (select user_id::text from public.svc_profiles where phone = '01100000106'), true);
set local role authenticated;
insert into public.svc_device_tokens (user_id, token, platform)
values ((select user_id from public.svc_profiles where phone = '01100000106'), 'TEST-TOKEN-RLS-172', 'android');
select 'after_insert' as step, count(*)::text as n, coalesce(max(platform),'-') as platform
  from public.svc_device_tokens where token = 'TEST-TOKEN-RLS-172';
commit;
