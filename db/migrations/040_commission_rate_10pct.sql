-- 040_commission_rate_10pct.sql
-- قرار المالك (6 ديسمبر 2026، 11:45): العمولة 10% على المبلغ المحصّل من دلوقتي، بدون فترة تمهيدية.
-- الطريقة: إلغاء فترة الـ7% بجعل commission_promo_until في الماضي + تثبيت commission_rate على 0.10
-- عشان أي واجهة بتقرأ القيمة الحالية تشوف 10% مش 7%.
-- السجلات القديمة متلمسش: كل صف عمولة محفوظ فيه نسبته ومبلغه، والتريجر svc_commission_immutable بيمنع تعديلها.
begin;

update public.svc_settings
   set commission_rate = 0.10,
       commission_rate_after = 0.10,
       commission_promo_until = '2026-12-06T09:45:00Z'::timestamptz,
       updated_at = now()
 where id = 1;

-- تحقّق داخلي: النسبة السارية لازم تكون 0.10 بعد التحديث
do $$
declare r numeric;
begin
  select public.svc_commission_rate() into r;
  if r is distinct from 0.10 then
    raise exception 'النسبة السارية بعد التحديث = % والمفروض 0.10', r using errcode = 'P0001';
  end if;
end $$;

commit;
