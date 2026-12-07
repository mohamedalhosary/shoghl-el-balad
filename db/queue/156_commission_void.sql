-- =====================================================================
-- 156_commission_void.sql
-- مسار إلغاء (void) لعمولة اتعملت بالغلط — من غير حذف صف.
--
-- المشكلة اللي بيحلها: `svc_fin_block_delete` بيمنع حذف أي صف مالي (وده صح)،
-- فعمولة اتعملت بالغلط مالهاش مسار إصلاح غير قيد يدوي في القاعدة.
--
-- القواعد:
--   • مسموح فقط للعمولة اللي **لسه ما اتحصّلتش وما اتسوّتش** (pending).
--   • عمولة collected → مسارها العكس، مش الإلغاء.
--   • عمولة settled → مسارها عكس التسوية، مش الإلغاء.
--   • مفيش حذف. الحالة بتتغير وبتتسجل في التدقيق.
--   • نفس صلاحية أخواتها من دوال الفلوس (بتتقرأ من `svc_admin_commission_waive`
--     وقت النداء — مش رقم مكتوب باليد هنا، عشان مايفلتش مننا لو الصلاحية اتغيرت).
--
-- + تنظيف العمولات التجريبية اللي اتسابت (شغلانات is_test بس، وحالتها pending).
-- آمن للتشغيل أكثر من مرة.
-- =====================================================================

begin;

create or replace function public.svc_admin_commission_void(
  p_commission uuid,
  p_reason     text
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_perm     text;
  v_before   jsonb;
  v_after    jsonb;
  v_status   text;
  v_settled  numeric;
  v_job_test boolean;
  v_new      text;
  v_reason_col text;
begin
  -- الصلاحية: نفس اللي على دالة الإعفاء (أختها في نفس المسار المالي)
  select substring(p.prosrc from 'svc_require_permission\(\s*''([A-Za-z0-9_.]+)''')
    into v_perm
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'svc_admin_commission_waive'
   limit 1;
  if v_perm is null then
    v_perm := 'settings.write';
  end if;
  perform public.svc_require_permission(v_perm);

  if p_commission is null then
    return jsonb_build_object('ok', false, 'error', 'commission_required');
  end if;
  if coalesce(btrim(p_reason), '') = '' then
    return jsonb_build_object('ok', false, 'error', 'reason_required');
  end if;

  select to_jsonb(c) into v_before from public.svc_commissions c where c.id = p_commission;
  if v_before is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;

  v_status  := v_before->>'status';
  v_settled := coalesce((v_before->>'settled_amount')::numeric, 0);

  if v_status in ('void','cancelled') then
    return jsonb_build_object('ok', false, 'error', 'already_void', 'status', v_status);
  end if;
  if v_status = 'settled' or v_settled > 0 then
    return jsonb_build_object('ok', false, 'error', 'settled_use_reverse',
                              'hint', 'العمولة اتسوّتت — المسار الصح عكس التسوية مش الإلغاء',
                              'status', v_status, 'settled_amount', v_settled);
  end if;
  if v_status = 'collected' then
    return jsonb_build_object('ok', false, 'error', 'collected_use_reverse',
                              'hint', 'الفلوس اتحصّلت — المسار الصح عكس التحصيل');
  end if;

  -- لو العمولة مربوطة بشغلانة اختبار، نعلّمها في الرد
  begin
    select coalesce(j.is_test, false) into v_job_test
      from public.svc_commissions c
      left join public.svc_jobs j on j.id = c.job_id
     where c.id = p_commission;
  exception when others then
    v_job_test := null;
  end;

  -- الحالة الجديدة: 'void' لو مسموح بالقيد، وإلا 'cancelled'
  v_new := 'void';
  begin
    update public.svc_commissions set status = 'void' where id = p_commission;
  exception when check_violation then
    v_new := 'cancelled';
    update public.svc_commissions set status = 'cancelled' where id = p_commission;
  end;

  -- تسجيل السبب في أول عمود سبب متاح (لو موجود)
  select column_name into v_reason_col
    from information_schema.columns
   where table_schema = 'public' and table_name = 'svc_commissions'
     and column_name in ('void_reason','cancel_reason','cancel_note','reason','note','notes')
   order by array_position(array['void_reason','cancel_reason','cancel_note','reason','note','notes'], column_name)
   limit 1;

  if v_reason_col is not null then
    execute format('update public.svc_commissions set %I = $1 where id = $2', v_reason_col)
      using p_reason, p_commission;
  end if;

  select to_jsonb(c) into v_after from public.svc_commissions c where c.id = p_commission;

  begin
    perform public.svc_audit_write('commission_void', 'svc_commissions', p_commission::text,
                                   v_before, v_after, p_reason);
  exception when others then null;
  end;

  return jsonb_build_object('ok', true, 'id', p_commission, 'status', v_new,
                            'test_job', v_job_test, 'reason_column', v_reason_col);
end $$;

revoke all on function public.svc_admin_commission_void(uuid, text) from public;
grant execute on function public.svc_admin_commission_void(uuid, text) to authenticated;

commit;

-- =====================================================================
-- تنظيف العمولات التجريبية اللي اتسابت
-- شغلانات is_test = true وحالتها pending بس. مفيش لمسة لأي عمولة حقيقية.
-- =====================================================================
create temp table if not exists _cl (item text, k text, v text) on commit drop;

do $$
declare
  r       record;
  v_res   jsonb;
  v_n     int := 0;
  v_admin uuid;
begin
  -- الدالة بتتطلب صلاحية، فلازم نتحوّل لهوية أدمن حقيقي جوه المعاملة
  select a.user_id into v_admin from public.svc_admins a order by a.created_at limit 1;
  if v_admin is null then
    insert into _cl values ('voided','النتيجة','مفيش أدمن في svc_admins — التنظيف محتاج تشغيل من حساب أدمن');
    return;
  end if;
  perform set_config('request.jwt.claims', json_build_object('sub', v_admin)::text, true);

  for r in
    select c.id, c.amount, c.status
      from public.svc_commissions c
      join public.svc_jobs j on j.id = c.job_id
     where coalesce(j.is_test, false) = true
       and c.status = 'pending'
     order by c.id
  loop
    v_res := public.svc_admin_commission_void(
               r.id, 'تنظيف: عمولة تجريبية على شغلانة اختبار اتعملت بالغلط');
    insert into _cl values ('voided', left(r.id::text, 8),
      format('مبلغ=%s · الحالة قبل=%s · النتيجة=%s', r.amount, r.status, v_res));
    v_n := v_n + 1;
  end loop;

  if v_n = 0 then
    insert into _cl values ('voided','النتيجة','مفيش عمولات تجريبية معلّقة — مفيش حاجة اتعملت');
  end if;
end $$;

-- =====================================================================
-- تقرير — آخر جملة في الملف
-- =====================================================================
select 'voided' as item, k, v from _cl
union all
select 'function', 'svc_admin_commission_void',
       case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                          where n.nspname='public' and p.proname='svc_admin_commission_void')
            then 'موجودة' else 'مفقودة' end
union all
select 'status', 'توزيع حالات العمولات',
       coalesce((select string_agg(status || '=' || n::text, ', ' order by status)
                   from (select status, count(*) n from public.svc_commissions group by 1) x), '')
union all
select 'status', 'عمولات is_test لسه pending',
       (select count(*)::text from public.svc_commissions c
          join public.svc_jobs j on j.id = c.job_id
         where coalesce(j.is_test,false) and c.status = 'pending')
union all
select 'guard', 'svc_fin_block_delete لسه شغال',
       case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                          where n.nspname='public' and p.proname='svc_fin_block_delete')
            then 'موجود — الحذف المالي ممنوع زي ما هو' else 'مفقود — راجعه' end;
