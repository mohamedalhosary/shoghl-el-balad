-- acceptance_095.sql — 11 بند قبول لفاحص السعر وحقول اللوحة الناقصة
begin;
create temp table _t095(n serial, name text, ok boolean, detail text) on commit drop;

do $$
declare
  admin uuid := '6157f60b-d18c-48a3-b189-a3d737cdee5d';
  r jsonb; k text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', admin::text, 'role','authenticated')::text, true);

  -- ===== فاحص السعر: لازم يرفض =====
  insert into _t095(name, ok, detail) values ('S1 «200 ج» بيترفض',
    public.svc_chat_price_guard('خد 200 ج') is not null,
    coalesce(public.svc_chat_price_guard('خد 200 ج'), 'عدّى — غلط'));

  insert into _t095(name, ok, detail) values ('S2 «200ج» من غير مسافة بيترفض',
    public.svc_chat_price_guard('التركيب 200ج') is not null,
    coalesce(public.svc_chat_price_guard('التركيب 200ج'), 'عدّى — غلط'));

  insert into _t095(name, ok, detail) values ('S3 «200 ج.م» بيترفض',
    public.svc_chat_price_guard('يعني 200 ج.م') is not null,
    coalesce(public.svc_chat_price_guard('يعني 200 ج.م'), 'عدّى — غلط'));

  insert into _t095(name, ok, detail) values ('S4 «جنيه 200» (الوحدة قبل الرقم) بيترفض',
    public.svc_chat_price_guard('جنيه 200 وكمان') is not null,
    coalesce(public.svc_chat_price_guard('جنيه 200 وكمان'), 'عدّى — غلط'));

  insert into _t095(name, ok, detail) values ('S5 «٢٠٠ جنيه» بأرقام هندية بيترفض',
    public.svc_chat_price_guard('هاخد ٢٠٠ جنيه') is not null,
    coalesce(public.svc_chat_price_guard('هاخد ٢٠٠ جنيه'), 'عدّى — غلط'));

  insert into _t095(name, ok, detail) values ('S6 «5 ك» و«3 ألف» بيترفضوا',
    public.svc_chat_price_guard('خدها بـ 5 ك') is not null
    and public.svc_chat_price_guard('المصنعية 3 ألف') is not null,
    'ok');

  insert into _t095(name, ok, detail) values ('S7 «السعر 200» بيترفض',
    public.svc_chat_price_guard('السعر 200') is not null,
    coalesce(public.svc_chat_price_guard('السعر 200'), 'عدّى — غلط'));

  -- ===== فاحص السعر: لازم يعدّي =====
  insert into _t095(name, ok, detail) values ('S8 «هجيلك الساعة 5» بيعدّي',
    public.svc_chat_price_guard('هجيلك الساعة 5') is null,
    coalesce(public.svc_chat_price_guard('هجيلك الساعة 5'), 'null'));

  insert into _t095(name, ok, detail) values ('S9 «3 ساعات» بيعدّي',
    public.svc_chat_price_guard('الشغل هياخد 3 ساعات') is null,
    coalesce(public.svc_chat_price_guard('الشغل هياخد 3 ساعات'), 'null'));

  insert into _t095(name, ok, detail) values ('S10 «12 كيلو» بيعدّي',
    public.svc_chat_price_guard('المسافة 12 كيلو') is null,
    coalesce(public.svc_chat_price_guard('المسافة 12 كيلو'), 'null'));

  -- ===== ملخص المالية =====
  r := public.svc_admin_finance_summary();
  insert into _t095(name, ok, detail) values ('S11 ملخص المالية فيه مستحقات المزوّدين والمفاتيح القديمة',
    (r ? 'payouts_pending_amount') and (r ? 'payouts_paid_amount') and (r ? 'payouts_paid')
    and (r ? 'commission_pending') and (r ? 'collections_pending_amount') and (r ? 'monthly'),
    'payouts_pending=' || coalesce(r->>'payouts_pending_amount', '?')
      || ' paid=' || coalesce(r->>'payouts_paid_amount', '?'));

  -- ===== ملخص الأخطاء =====
  r := public.svc_admin_errors_summary();
  insert into _t095(name, ok, detail) values ('S12 ملخص الأخطاء فيه 24 ساعة + اللي قبلها + آخر 5',
    (r ? 'last_24h_count') and (r ? 'prev_24h_count') and (r ? 'recent')
    and jsonb_typeof(r->'recent') = 'array'
    and (r ? 'last_hour') and (r ? 'top_rpc_24h'),
    'last24=' || coalesce(r->>'last_24h_count', '?') || ' prev24=' || coalesce(r->>'prev_24h_count', '?')
      || ' recent=' || jsonb_array_length(coalesce(r->'recent', '[]'::jsonb)));
end $$;

select n, case when ok then 'PASS' when ok is null then 'SKIP' else 'FAIL' end result, name, left(detail,200) detail from _t095 where n > 10 order by n;
select count(*) filter (where ok) passed, count(*) filter (where ok is not null) total from _t095;
rollback;
