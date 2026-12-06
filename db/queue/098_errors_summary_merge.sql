-- 098_errors_summary_merge.sql — إعادة تعريف `svc_admin_errors_summary` بعد ما 095 فشل
--
-- اللي حصل: 095 اتنفّذ قبل 097، والجدول `svc_errors` ما كانش موجود، فتعريف الدالة
-- جوه 095 فشل واللي فضل على القاعدة هو نسخة 084 القديمة بمفاتيحها الأربعة.
--
-- الملف ده بيعرّف الدالة تاني بـ**اتحاد المفاتيح** — القديمة زي ما هي + الجديدة:
--   القديمة: last_hour · last_24h · top_rpc_24h · repeated
--   الجديدة: last_24h_count · prev_24h_count · trend_pct · recent
-- مفيش أي مفتاح قديم اتشال (عشان أي حاجة في اللوحة أو التطبيق بتقرا منه متكسرش).
--
-- آمن يتنفّذ أكتر من مرة. الترتيب: بعد 097.

begin;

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
    'recent', coalesce((select jsonb_agg(x order by s.created_at desc) from (
        select jsonb_build_object(
                 'at', e.created_at,
                 'kind', e.rpc,
                 'code', e.code,
                 'message', left(coalesce(e.message, ''), 160)) as x,
               e.created_at
          from public.svc_errors e
         order by e.created_at desc limit 5) s), '[]'::jsonb),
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

grant execute on function public.svc_admin_errors_summary() to authenticated;

-- ---------------------------------------------------------------------------
-- تحقق جوه نفس الترانزاكشن: المفاتيح الثمانية موجودة
-- ---------------------------------------------------------------------------
do $verify$
declare
  r jsonb;
  missing text;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', '6157f60b-d18c-48a3-b189-a3d737cdee5d', 'role', 'authenticated')::text, true);

  r := public.svc_admin_errors_summary();

  select string_agg(k, '، ') into missing
    from unnest(array['last_hour','last_24h','top_rpc_24h','repeated',
                      'last_24h_count','prev_24h_count','trend_pct','recent']) k
   where not (r ? k);
  if missing is not null then
    raise exception 'مفاتيح ناقصة في svc_admin_errors_summary: %', missing;
  end if;

  if jsonb_typeof(r->'recent') <> 'array' then
    raise exception 'recent مش array';
  end if;

  raise notice 'OK: svc_admin_errors_summary فيها 8 مفاتيح، recent = % صف', jsonb_array_length(r->'recent');
exception when others then
  if sqlerrm like '%صلاحية%' then
    raise notice 'تحذير: الحساب التجريبي مالوش dashboard.read — الدالة اتعملت بس متجرّبتش (%)', sqlerrm;
  else
    raise;
  end if;
end $verify$;

commit;
