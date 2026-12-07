-- 193_rename_test_profiles_v2.sql
-- 192 فات عليه «تجريبي» (كان بيدوّر على «تجربة» بس) وفات عليه حساب مش معلّم is_test.
-- هنا: أي اسم فيه «تجري» أو «اختبار» أو «بروب» ← اسم عربي واقعي، من غير شرط is_test.
with t as (
  select user_id, row_number() over (order by created_at) as rn
  from public.svc_profiles
  where full_name like '%تجري%' or full_name like '%اختبار%' or full_name like '%بروب%'
)
update public.svc_profiles p
set full_name = (array['محمد السيد','أحمد فتحي','محمود عبد الله','سيد إبراهيم',
                       'كريم مصطفى','عمرو حسن','ياسر عبد العال','حسن الشافعي'])[((t.rn - 1) % 8) + 1]
from t
where p.user_id = t.user_id;

select count(*) as names_left
from public.svc_profiles
where full_name like '%تجري%' or full_name like '%اختبار%' or full_name like '%بروب%';
