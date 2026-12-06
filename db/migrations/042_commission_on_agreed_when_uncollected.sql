-- 042_commission_on_agreed_when_uncollected.sql
-- قرار المالك (6 ديسمبر 2026، 12:37): لو العميل أكّد الإتمام من غير ما يتسجل مبلغ محصّل،
-- النظام بياخد المبلغ المتفق عليه (أو النهائي لو المزوّد سجّله) كمبلغ محصّل،
-- والعمولة بتتحسب عليه. القرار: السلوك ده يفضل زي ما هو، ويتوثّق.
-- الملف ده توثيق فقط (COMMENT ON) — مفيش أي تغيير في منطق أي دالة.
begin;

comment on function public.svc_confirm_completion(uuid) is
'تأكيد العميل لإتمام الخدمة. المبلغ المحصّل = coalesce(orders.collected_amount, final_price, agreed_price): '
'لو العميل ما سجّلش مبلغ محصّل، بيتحسب المبلغ المتفق عليه (أو النهائي) كمحصّل — قرار المالك 6 ديسمبر 2026. '
'بعدها بتتصدر فاتورة/إيصال، وبتتحسب العمولة على المبلغ المحصّل عن طريق svc_job_settle.';

comment on function public.svc_job_settle(uuid) is
'الجهة الوحيدة اللي بتنشئ عمولة. المبلغ الأساسي = coalesce(jobs.collected_amount, final_price, agreed_price) '
'والنسبة = svc_commission_rate() (10% من 6 ديسمبر 2026). '
'بتتنادى عند الانتقال لـcompleted بس — مفيش عمولة عند قبول العرض ولا عند بدء الشغل ولا عند الإلغاء. '
'التأكيد المكرر ما بيعملش صف تاني (on conflict على job_id)، والصفوف القديمة محمية بـsvc_commission_immutable.';

comment on column public.svc_jobs.collected_amount is
'المبلغ اللي اتحصّل فعليًا من العميل. لو فاضي وقت تأكيد الإتمام، بيتحسب المبلغ المتفق/النهائي — قرار المالك 6 ديسمبر 2026.';

comment on column public.svc_orders.collected_amount is
'المبلغ المحصّل على مستوى الطلب. بيتظبط في svc_confirm_completion على coalesce(collected_amount, final_price, agreed_price).';

comment on function public.svc_commission_rate() is
'النسبة السارية للعمولة. 10% من 6 ديسمبر 2026 (قرار المالك). العمولات القديمة اتحسبت على 7% وبتفضل زي ما هي — مش بتتصحح.';

commit;
