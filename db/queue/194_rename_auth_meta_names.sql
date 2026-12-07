-- 194_rename_auth_meta_names.sql
-- الاسم الظاهر في «حسابي» بييجي من user_metadata.full_name (بيتكتب وقت التسجيل) مش من svc_profiles.
-- عشان كده 192 و193 نظّفوا الجدول والاسم فضل ظاهر. هنا بنظّف الميتاداتا نفسها.
with n as (
  select id,
         (array['محمد السيد','أحمد فتحي','محمود عبد الله','سيد إبراهيم',
                'كريم مصطفى','عمرو حسن','ياسر عبد العال','حسن الشافعي'])[
           ((row_number() over (order by created_at) - 1) % 8) + 1] as new_name
  from auth.users
  where coalesce(raw_user_meta_data->>'full_name', '') ~ 'تجري|اختبار|بروب'
)
update auth.users u
set raw_user_meta_data = jsonb_set(coalesce(u.raw_user_meta_data, '{}'::jsonb), '{full_name}', to_jsonb(n.new_name), true)
from n
where u.id = n.id;

select count(*) as meta_names_left
from auth.users
where coalesce(raw_user_meta_data->>'full_name', '') ~ 'تجري|اختبار|بروب';
