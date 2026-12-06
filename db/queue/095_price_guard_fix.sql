-- 095_price_guard_fix.sql — إصلاح فاحص السعر + حقول ناقصة في اللوحة
--
-- ١) `svc_chat_price_guard` — «200 ج» كان بيعدي. النمط القديم كان بيعتمد على
--    `\b` بعد الحرف العربي، ودي مش مضمونة في كل locale. النمط الجديد صريح:
--    الرقم + الوحدة + (آخر النص أو أي حاجة مش حرف عربي/لاتيني).
--    وبيغطي: ج · ج.م · جم · جنيه · جنية · جنيهات · ألف · الف · ك · ريال · دولار ·
--    درهم · يورو · دينار — بأرقام عربية وهندية.
--    ومش بيفشل في: «هجيلك الساعة 5» · «3 ساعات» · «12 كيلو» · «النهاردة 5».
--
-- ٢) `svc_admin_finance_summary` — إضافة `payouts_pending_amount` و`payouts_paid_amount`
--    (مستحقات المزوّدين اللي لسه ما اتدفعتش). نفس المفاتيح القديمة زي ما هي.
--
-- ٣) `svc_admin_errors_summary` — إضافة `last_24h_count` و`prev_24h_count` و`recent`
--    (آخر ٥ أخطاء: وقت، نوع، رسالة مختصرة). نفس المفاتيح القديمة زي ما هي.
--
-- مفيش دالة موجودة اتغيّر توقيعها. مفيش عمود اتغيّر.

begin;

-- ---------------------------------------------------------------------------
-- ١) فاحص السعر — نسخة موسّعة
-- ---------------------------------------------------------------------------
create or replace function public.svc_chat_price_guard(p_text text)
returns text
language plpgsql
immutable
as $function$
declare
  t text;
  -- وحدات العملة/المبلغ. الطويلة الأول عشان alternation بياخد أول مطابقة.
  cur text := '(جنيهات|جنيه|جنية|ريال|دولار|درهم|يورو|دينار|ج\.م|جم|ألف|الف|ج|ك)';
  -- أي حاجة مش حرف: آخر النص، مسافة، ترقيم، رقم… المهم مش حرف عربي/لاتيني
  stop text := '($|[^[:alpha:]])';
begin
  if p_text is null or btrim(p_text) = '' then
    return null;
  end if;

  -- أرقام عربية/فارسية → لاتينية، وشيل التشكيل، واضغط المسافات
  t := translate(p_text, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789');
  t := regexp_replace(t, '[ًٌٍَُِّْـ]', '', 'g');
  t := regexp_replace(t, '\s+', ' ', 'g');

  -- (أ) رقم + وحدة على بعد ٣ حروف بحد أقصى: «200 ج»، «200ج»، «200 ج.م»، «5 ك»
  --     الوحدة لازم تكون آخر الكلمة — عشان «12 كيلو» و«3 ساعات» يعدّوا.
  if t ~ ('[0-9][^0-9]{0,3}' || cur || stop) then
    return 'الأسعار بتتبعت في عرض سعر رسمي، مش في المحادثة';
  end if;

  -- (ب) وحدة + رقم: «جنيه 200»، «ج 200»
  if t ~ (cur || '[ ]{0,2}[0-9]') then
    return 'الأسعار بتتبعت في عرض سعر رسمي، مش في المحادثة';
  end if;

  -- (ج) كلمة سعر/تكلفة + رقم
  if t ~ '[0-9]' and t ~* '(سعر|سعره|بسعر|سعار|تكلفة|التكلفة|تكلفته|هيعمل|هتكلف|تتكلف|بكام|كام)' then
    return 'الأسعار بتتبعت في عرض سعر رسمي، مش في المحادثة';
  end if;

  -- (د) رقم كبير ملزوق بعملة مكتوبة بالإنجليزي: 200egp / 200 le / 200 l.e
  if t ~* '[0-9]\s*(egp|le\b|l\.e|usd|sar|aed)' then
    return 'الأسعار بتتبعت في عرض سعر رسمي، مش في المحادثة';
  end if;

  return null;
end $function$;

-- ---------------------------------------------------------------------------
-- ٢) ملخص المالية — إضافة مستحقات المزوّدين
--    الأساس: نسخة `000_baseline.sql` (السطر 1865) + مفتاحين جداد.
--    فيه حرس: لو النسخة الحية مختلفة عن الأساس، الملف بيعدّيها ويكتب NOTICE
--    بدل ما يمسح حقول موجودة.
-- ---------------------------------------------------------------------------
do $do$
declare
  v_src text;
begin
  select p.prosrc into v_src
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'svc_admin_finance_summary' and p.pronargs = 0;

  if v_src is not null and v_src not like '%collections_pending_amount%' then
    raise notice 'تحذير: svc_admin_finance_summary على القاعدة مختلفة عن الأساس — متغيّرتش. ابعتها عشان تتعدّل.';
    return;
  end if;

  execute $ddl$
create or replace function public.svc_admin_finance_summary()
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $fn$
begin
  perform svc_require_permission('finance.read');
  return jsonb_build_object(
    'gmv', (select coalesce(sum(amount),0) from svc_transactions where kind = 'job_value' and status = 'posted'),
    'commission_total', (select coalesce(sum(amount),0) from svc_commissions where status <> 'waived'),
    'commission_collected', (select coalesce(sum(amount),0) from svc_commissions where status = 'collected'),
    'commission_pending', (select coalesce(sum(amount),0) from svc_commissions where status in ('pending','invoiced')),
    'commission_waived', (select coalesce(sum(amount),0) from svc_commissions where status = 'waived'),
    'refunds_paid', (select coalesce(sum(amount),0) from svc_refunds where status = 'paid'),
    'payouts_paid', (select coalesce(sum(net),0) from svc_payouts where status = 'paid'),
    'payouts_paid_amount', (select coalesce(sum(net),0) from svc_payouts where status = 'paid'),
    'payouts_pending_amount', (select coalesce(sum(net),0) from svc_payouts where status in ('draft','approved')),
    'payouts_pending_count', (select count(*) from svc_payouts where status in ('draft','approved')),
    'collections_pending_count', (select count(*) from svc_collections where status = 'pending'),
    'collections_pending_amount', (select coalesce(sum(amount),0) from svc_collections where status = 'pending'),
    'commission_rate_now', svc_commission_rate(),
    'by_method', coalesce((select jsonb_agg(t) from (
        select method, count(*) as cnt, coalesce(sum(amount),0) as amount
          from svc_collections where status = 'approved' group by method order by 3 desc) t), '[]'::jsonb),
    'monthly', coalesce((select jsonb_agg(t) from (
        select to_char(date_trunc('month', created_at), 'YYYY-MM') as month,
               coalesce(sum(amount) filter (where kind = 'job_value'),0) as gmv,
               coalesce(sum(amount) filter (where kind = 'commission'),0) as commission
          from svc_transactions where status = 'posted' group by 1 order by 1 desc limit 12) t), '[]'::jsonb));
end $fn$;
$ddl$;
end $do$;

-- ---------------------------------------------------------------------------
-- ٣) ملخص الأخطاء — أعداد ٢٤ ساعة + اللي قبلها + آخر ٥ أخطاء
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_errors_summary()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_24 bigint;
  v_prev bigint;
begin
  perform public.svc_require_permission('dashboard.read');

  select count(*) into v_24 from public.svc_errors e where e.created_at > now() - interval '24 hours';
  select count(*) into v_prev from public.svc_errors e
   where e.created_at > now() - interval '48 hours' and e.created_at <= now() - interval '24 hours';

  return jsonb_build_object(
    'last_hour', (select count(*) from public.svc_errors e where e.created_at > now() - interval '1 hour'),
    'last_24h', v_24,
    'last_24h_count', v_24,
    'prev_24h_count', v_prev,
    'trend_pct', case when v_prev = 0 then null
                      else round(((v_24 - v_prev)::numeric * 100) / v_prev, 1) end,
    'recent', coalesce((select jsonb_agg(t order by t.at desc) from (
        select e.created_at as at,
               e.rpc as kind,
               e.code,
               left(coalesce(e.message, ''), 160) as message
          from public.svc_errors e
         order by e.created_at desc limit 5) t), '[]'::jsonb),
    'top_rpc_24h', coalesce((select jsonb_agg(t order by t.hits desc) from (
        select e.rpc, count(*) as hits
          from public.svc_errors e
         where e.created_at > now() - interval '24 hours'
         group by e.rpc order by count(*) desc limit 5) t), '[]'::jsonb),
    'repeated', coalesce((select jsonb_agg(t order by t.hits desc) from (
        select e.rpc, e.code, count(*) as hits
          from public.svc_errors e
         where e.created_at > now() - interval '1 hour'
         group by e.rpc, e.code having count(*) >= 5
         order by count(*) desc limit 10) t), '[]'::jsonb));
end $function$;

grant execute on function public.svc_chat_price_guard(text) to authenticated;
grant execute on function public.svc_admin_finance_summary() to authenticated;
grant execute on function public.svc_admin_errors_summary() to authenticated;

commit;
