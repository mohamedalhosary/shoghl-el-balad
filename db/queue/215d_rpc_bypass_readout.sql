-- =====================================================================
-- 215d_rpc_bypass_readout.sql   (قراءة فقط — مفيش أي تعديل)
-- =====================================================================
-- ليه الملف ده:
--   إصلاحات 215a/b/c بتقفل مسار القراءة المباشر من الجداول عن طريق RLS.
--   لكن أي دالة SECURITY DEFINER بترجّع عروض أو رسائل أو عنوان بتقرا
--   الجداول بصلاحية المالك — يعني RLS مش بتطبّق عليها. لو الدالة مش
--   بتفحص الهوية بنفسها، التسريب لسه موجود من باب تاني.
--
--   الاستعلام بيرجّع كل دالة SECURITY DEFINER جسمها بيلمس
--   svc_quotes / svc_messages / address_text، ومعاها:
--     • بتستخدم auth.uid()؟
--     • بتستخدم svc_is_admin / svc_require_permission / svc_has_permission؟
--     • طول الجسم (عشان نعرف مين محتاج نقرا جسمه كامل)
--
--   مش محتاج أي صلاحية زيادة — بيقرا pg_proc بس.
-- =====================================================================

with fns as (
  select p.oid,
         p.proname,
         pg_get_function_identity_arguments(p.oid) as args,
         p.prosrc,
         p.prosecdef
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public'
     and p.prosecdef
)
select
  case
    when f.prosrc ilike '%svc_quotes%' and f.prosrc ilike '%address_text%' then 'عروض + عنوان'
    when f.prosrc ilike '%svc_quotes%'   then 'عروض'
    when f.prosrc ilike '%svc_messages%' then 'رسائل'
    else 'عنوان'
  end                                                        as "بيلمس",
  f.proname || '(' || f.args || ')'                          as "الدالة",
  (f.prosrc ilike '%auth.uid()%')                            as "بيفحص الهوية",
  (f.prosrc ilike '%svc_is_admin%'
   or f.prosrc ilike '%svc_require_permission%'
   or f.prosrc ilike '%svc_has_permission%'
   or f.prosrc ilike '%svc_my_provider_id%')                 as "بيفحص صلاحية",
  length(f.prosrc)                                           as "طول الجسم",
  (f.prosrc ilike '%address_text%')                          as "بيرجّع عنوان",
  (f.prosrc ilike '%svc_quotes%' and f.prosrc ilike '%jsonb%') as "بيرجّع عروض كـjsonb"
from fns f
where f.prosrc ilike '%svc_quotes%'
   or f.prosrc ilike '%svc_messages%'
   or f.prosrc ilike '%address_text%'
order by 3 desc, 1, 2;
