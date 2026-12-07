create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;
insert into _r values (1,'providers','صف 01100000105',
  (select coalesce(string_agg('name=' || coalesce(pr.display_name,'-') || ' · status=' || coalesce(pr.verification_status::text,'-') || ' · cat=' || coalesce(pr.category_id::text,'-') || ' · avail=' || coalesce(pr.is_available::text,'-') || ' · is_test=' || coalesce(pr.is_test::text,'-') || ' · headline=' || coalesce(pr.headline,'-'), ' | '),'مفيش صف')
     from svc_providers pr where pr.user_id='20f1b663-2565-4dc7-966f-73a91e8ac0ed'));
insert into _r values (2,'providers','أسماء فيها نص تجربة',
  (select coalesce(string_agg(coalesce(pr.display_name,'-') || ' / ' || coalesce(pr.headline,'-'), ' | '),'مفيش')
     from svc_providers pr
    where coalesce(pr.display_name,'') ~ '(تجرب|اختبار|تجري|بروب|test)' or coalesce(pr.headline,'') ~ '(تجرب|اختبار|تجري|بروب|test)'));
insert into _r values (3,'profiles','أسماء فيها نص تجربة',
  (select coalesce(string_agg(coalesce(p.full_name,'-') || ' · ' || coalesce(p.role,'-'), ' | '),'مفيش')
     from svc_profiles p where coalesce(p.full_name,'') ~ '(تجرب|اختبار|تجري|بروب|test)'));
insert into _r values (4,'orders','طلبات المزود الاختباري',
  (select count(*)::text from svc_orders o where o.provider_id in (select id from svc_providers where user_id='20f1b663-2565-4dc7-966f-73a91e8ac0ed')));
insert into _r values (5,'orders','إجمالي الطلبات', (select count(*)::text from svc_orders));
select sec, item, detail from _r order by ord;
