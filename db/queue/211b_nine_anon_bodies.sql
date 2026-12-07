-- =====================================================================
-- 211b_nine_anon_bodies.sql   (قراءة فقط)
--
--   (١) الأجسام الكاملة للدوال التسعة المفتوحة لـanon — عشان تُقرأ
--       بالكامل من الكتالوج نفسه، مش من ملخص.
--   (٢) مسار الحذف كامل (svc_account_delete_request · _cancel ·
--       _deletions_sync_ban) — عشان نعرف لو في حذف آلي.
--   (٣) فحص أسرار: لكل دالة، عدد مطابقات أنماط المفاتيح/كلمات السر.
--       الملف بيطبع العدد بس، مش القيمة — عشان مايتسرّبش سر في ناتج.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text);

insert into _r (ord, sec, item, detail)
select 100, '(١) جسم كامل', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public'
   and p.proname in ('svc_area_interest_register','svc_place_suggest','svc_local_post_get',
                     'svc_mkt_inquiry_send','svc_mkt_report','svc_mkt_seller_upsert',
                     'svc_mkt_listing_get','svc_log_error','svc_deletion_request_public')
 order by p.proname;

insert into _r (ord, sec, item, detail)
select 200, '(٢) مسار الحذف', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname like 'svc_account_delete%'
 order by p.proname;

insert into _r (ord, sec, item, detail)
select 300, '(٣) فحص أسرار', p.proname,
       'مطابقات: sk_=' || (select count(*) from regexp_matches(p.prosrc, 'sk_[A-Za-z0-9]', 'g'))::text ||
       ' · secret=' || (select count(*) from regexp_matches(p.prosrc, 'secret', 'gi'))::text ||
       ' · password=' || (select count(*) from regexp_matches(p.prosrc, 'passw(or)?d', 'gi'))::text ||
       ' · api_key=' || (select count(*) from regexp_matches(p.prosrc, 'api[_-]?key', 'gi'))::text ||
       ' · token=' || (select count(*) from regexp_matches(p.prosrc, 'token', 'gi'))::text ||
       ' · bearer=' || (select count(*) from regexp_matches(p.prosrc, 'bearer', 'gi'))::text ||
       ' · http_url=' || (select count(*) from regexp_matches(p.prosrc, 'https?://', 'gi'))::text ||
       ' · ' || case when (select count(*) from regexp_matches(p.prosrc, '(sk_[A-Za-z0-9]|api[_-]?key|bearer)', 'gi')) = 0
                     then 'PASS — مفيش نمط مفتاح'
                     else 'راجع — فيه نمط محتاج قراءة بشرية' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public'
   and p.proname in ('svc_area_interest_register','svc_place_suggest','svc_local_post_get',
                     'svc_mkt_inquiry_send','svc_mkt_report','svc_mkt_seller_upsert',
                     'svc_mkt_listing_get','svc_log_error','svc_deletion_request_public',
                     'svc_account_delete_request','svc_account_delete_cancel',
                     'svc_account_deletions_sync_ban')
 order by p.proname;

select sec, item, detail from _r order by ord, item;
