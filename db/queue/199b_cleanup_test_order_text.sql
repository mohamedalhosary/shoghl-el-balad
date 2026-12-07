create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;
insert into _r values (1,'before','قبل',
  (select string_agg(code || ' :: ' || left(coalesce(description,'-'),50), ' || ' order by code) from svc_orders where coalesce(description,'') ~ '(تجرب|اختبار|تجري|بروب)'));
update svc_orders set description = 'محتاج صنايعي يشوف الشغل النهاردة، والتفاصيل في المحادثة.'
 where coalesce(description,'') ~ '(تجرب|اختبار|تجري|بروب)';
insert into _r values (2,'after','بعد',
  (select coalesce(string_agg(code,' | '),'PASS — مفيش وصف فيه نص تجربة') from svc_orders where coalesce(description,'') ~ '(تجرب|اختبار|تجري|بروب)'));
insert into _r values (3,'check','أسماء لسه فيها نص تجربة',
  (select coalesce(string_agg(x,' | '),'PASS — مفيش') from (
    select full_name x from svc_profiles where coalesce(full_name,'') ~ '(تجرب|اختبار|تجري|بروب)'
    union all select display_name from svc_providers where coalesce(display_name,'') ~ '(تجرب|اختبار|تجري|بروب)') t));
select sec, item, detail from _r order by ord;
