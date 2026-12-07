-- 192b_check_profile_names.sql — تأكيد أسماء الحسابات التجريبية بعد 192.
select phone, full_name, is_test, created_at
from public.svc_profiles
where is_test
order by created_at
limit 10;
