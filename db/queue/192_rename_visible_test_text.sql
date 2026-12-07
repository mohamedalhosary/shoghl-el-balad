-- 192_rename_visible_test_text.sql
-- كلمة «تجربة/اختبار» ممنوعة في أي نص ظاهر للمستخدم. العلامة تفضل في is_test بس.
-- ١) أسماء الحسابات التجريبية ← أسماء عربية واقعية.
with t as (
  select user_id, row_number() over (order by created_at) as rn
  from public.svc_profiles
  where is_test
    and (full_name like '%تجربة%' or full_name like '%اختبار%' or full_name like '%بروب%')
)
update public.svc_profiles p
set full_name = (array['محمد السيد','أحمد فتحي','محمود عبد الله','سيد إبراهيم',
                       'كريم مصطفى','عمرو حسن','ياسر عبد العال','حسن الشافعي'])[((t.rn - 1) % 8) + 1]
from t
where p.user_id = t.user_id;

-- ٢) وصف الطلبات التجريبية اللي فيه كلمة اختبار ← وصف واقعي.
update public.svc_orders
set description = 'تسريب بسيط في حنفية المطبخ، محتاج سباك يبص عليه النهاردة'
where description like '%اختبار%';

-- ٣) تأكيد: لازم الصفرين دول يطلعوا 0.
select (select count(*) from public.svc_profiles
        where is_test and (full_name like '%تجربة%' or full_name like '%اختبار%')) as profiles_left,
       (select count(*) from public.svc_orders
        where description like '%اختبار%') as orders_left;
