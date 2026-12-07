-- تنضيف الداتا التجريبية الظاهرة للمستخدم
create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ١) أسماء البروفايلات
update svc_profiles set full_name = case full_name
    when 'عميل تجربة 6' then 'محمود عبد الرحمن'
    when 'عميل تجربة 4' then 'سيد إبراهيم'
    when 'عميل تجربة 3' then 'أحمد فتحي'
    when 'أسطى تجربة 5' then 'أسطى رمضان السيد'
    else full_name end
 where coalesce(full_name,'') ~ '(تجرب|اختبار|تجري|بروب)';
insert into _r values (1,'profiles','أسماء اتعدلت', (select count(*)::text from svc_profiles where full_name in ('محمود عبد الرحمن','سيد إبراهيم','أحمد فتحي','أسطى رمضان السيد')));

-- ٢) أسماء ملفات المزوّدين
update svc_providers set display_name = case display_name
    when 'أسطى تجربة 5' then 'أسطى رمضان السيد'
    when 'مزوّد تجريبي' then 'أسطى عبد الله الشريف'
    else display_name end
 where coalesce(display_name,'') ~ '(تجرب|اختبار|تجري|بروب)';
insert into _r values (2,'providers','أسماء اتعدلت', (select count(*)::text from svc_providers where display_name in ('أسطى رمضان السيد','أسطى عبد الله الشريف')));

-- ٣) اسم الحساب في auth metadata (اللي بيظهر في الجلسة)
update auth.users u set raw_user_meta_data =
    coalesce(u.raw_user_meta_data,'{}'::jsonb) || jsonb_build_object('full_name', p.full_name)
  from svc_profiles p
 where p.user_id = u.id and p.full_name in ('محمود عبد الرحمن','سيد إبراهيم','أحمد فتحي','أسطى رمضان السيد');
insert into _r values (3,'auth','أسماء اتعدلت', (select count(*)::text from auth.users where raw_user_meta_data->>'full_name' in ('محمود عبد الرحمن','سيد إبراهيم','أحمد فتحي','أسطى رمضان السيد')));

-- ٤) وصف الطلب: كان وصف سباكة على خدمة كهرباء
update svc_orders set description = 'لمبة المطبخ بتقطع باستمرار، محتاج كهربائي يشوفها النهاردة'
 where code = 'TST-8E3CA8';
insert into _r values (4,'orders','وصف الطلب اتظبط', (select left(description,60) from svc_orders where code='TST-8E3CA8'));

-- ٥) فحص: أي نص تجربة لسه ظاهر؟
insert into _r values (5,'check','أسماء/وصف فيه تجربة',
  (select coalesce(string_agg(x,' | '),'PASS — مفيش') from (
     select 'profile:' || full_name as x from svc_profiles where coalesce(full_name,'') ~ '(تجرب|اختبار|تجري|بروب)'
     union all select 'provider:' || display_name from svc_providers where coalesce(display_name,'') ~ '(تجرب|اختبار|تجري|بروب)'
     union all select 'order:' || code from svc_orders where coalesce(description,'') ~ '(تجرب|اختبار|تجري|بروب)'
   ) t));

select sec, item, detail from _r order by ord;
