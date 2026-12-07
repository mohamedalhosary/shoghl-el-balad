-- =====================================================================
-- 153_test_alert_path.sql
-- اختبار مسار التنبيه مرة واحدة، وبعدين مسح كل أثره.
-- مش migration — سكربت تشغيل. بيشتغل كملف واحد ويرجّع جدول في الآخر.
--
-- بيحقن خطأ حقيقي في svc_errors (بإدراج مباشر، عشان is_test تفضل false —
-- لو استخدمنا svc_log_error والوضع التجريبي مفتوح ممكن الصف يتعلّم is_test
-- والتنبيه مايطلعش، فالاختبار يبان فاشل وهو سليم).
-- الكود 42703 = عمود مش موجود = تصنيف «حرج» = تنبيه فوري من غير انتظار تكرار.
--
-- البصمة بتتحفظ في جدول مؤقت قبل أي مسح، عشان تأكيد الصفر في الآخر
-- يبقى فحص حقيقي مش تحصيل حاصل.
-- =====================================================================

-- ---------------------------------------------------------------- ١) الحقن
insert into public.svc_errors (rpc, code, message, payload, app_version, platform, is_test)
values ('qa_alert_test', '42703',
        'اختبار تنبيه: عمود مش موجود رقم 12345',
        '{}'::jsonb, '0.0.0-qa', 'qa', false);

create temp table if not exists _fp153 as
select g.fingerprint from public.svc_error_groups g where g.rpc = 'qa_alert_test';

-- ---------------------------------------------------------------- ٢) التقرير قبل المسح
create temp table if not exists _t153 (item text, k text, v text) on commit drop;

insert into _t153
select 'group', 'البصمة', left(g.fingerprint, 12) from public.svc_error_groups g
 where g.fingerprint in (select fingerprint from _fp153)
union all
select 'group', 'الخطورة', g.severity from public.svc_error_groups g
 where g.fingerprint in (select fingerprint from _fp153)
union all
select 'group', 'التكرارات', g.occurrences::text from public.svc_error_groups g
 where g.fingerprint in (select fingerprint from _fp153)
union all
select 'group', 'الحالة', g.status from public.svc_error_groups g
 where g.fingerprint in (select fingerprint from _fp153)
union all
select 'group', 'عدد التنبيهات', g.alert_count::text from public.svc_error_groups g
 where g.fingerprint in (select fingerprint from _fp153)
union all
select 'alert', 'العنوان', a.title from public.svc_admin_alerts a
 where a.fingerprint in (select fingerprint from _fp153)
union all
select 'alert', 'الخطورة', a.severity from public.svc_admin_alerts a
 where a.fingerprint in (select fingerprint from _fp153)
union all
select 'alert', 'النوع', a.kind from public.svc_admin_alerts a
 where a.fingerprint in (select fingerprint from _fp153)
union all
select 'alert', 'المحتوى', left(a.body, 220) from public.svc_admin_alerts a
 where a.fingerprint in (select fingerprint from _fp153)
union all
select 'check', 'التنبيه فيه رقم موبايل أو UUID؟',
       case when exists (
         select 1 from public.svc_admin_alerts a
          where a.fingerprint in (select fingerprint from _fp153)
            and (a.body ~ '\+?[0-9]{8,}' or a.body ~* '[0-9a-f]{8}-[0-9a-f]{4}'))
       then 'أيوه — التنقية محتاجة مراجعة' else 'لأ — التنقية شغالة' end;

-- ---------------------------------------------------------------- ٣) المسح الكامل
delete from public.svc_admin_alerts a
 where a.fingerprint in (select fingerprint from _fp153);

delete from public.svc_error_group_users u
 where u.fingerprint in (select fingerprint from _fp153);

delete from public.svc_error_groups g
 where g.fingerprint in (select fingerprint from _fp153);

delete from public.svc_errors where rpc = 'qa_alert_test';

-- ---------------------------------------------------------------- ٤) تأكيد الصفر
insert into _t153
select 'cleanup', 'svc_errors (اختبار)',   count(*)::text from public.svc_errors where rpc = 'qa_alert_test'
union all
select 'cleanup', 'svc_error_groups (اختبار)',
       count(*)::text from public.svc_error_groups g where g.fingerprint in (select fingerprint from _fp153)
union all
select 'cleanup', 'svc_admin_alerts (اختبار)',
       count(*)::text from public.svc_admin_alerts a where a.fingerprint in (select fingerprint from _fp153)
union all
select 'cleanup', 'svc_error_group_users (اختبار)',
       count(*)::text from public.svc_error_group_users u where u.fingerprint in (select fingerprint from _fp153)
union all
select 'cleanup', 'svc_errors إجمالي',     count(*)::text from public.svc_errors
union all
select 'cleanup', 'svc_admin_alerts إجمالي', count(*)::text from public.svc_admin_alerts;

select item, k, v from _t153 order by item, k;
