-- 035_collection_record_message.sql
-- Admin records a collected commission amount. Two fixes over the pre-035 version:
--   * the rejection message says literally that the number must be the COMMISSION value,
--     not the customer's amount (p_amount = commission amount, per owner decision 6 Dec 11:11).
--   * the jsonb response carries commission_amount next to the collection row.
-- Function signature is unchanged: svc_admin_collection_record(p_job uuid, p_amount numeric,
-- p_method text, p_reference text, p_collected_at timestamptz, p_note text) returns jsonb.
begin;
CREATE OR REPLACE FUNCTION public.svc_admin_collection_record(p_job uuid, p_amount numeric, p_method text, p_reference text DEFAULT NULL::text, p_collected_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j public.svc_jobs; c public.svc_commissions; cid uuid; amt numeric; at timestamptz; m text;
begin
  perform public.svc_require_permission('finance.collect_review');
  perform set_config('app.reason', coalesce(p_note, ''), true);

  select * into j from public.svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة' using errcode = 'P0001'; end if;
  select * into c from public.svc_commissions where job_id = j.id for update;
  if c.id is null then raise exception 'مفيش عمولة مسجلة على الشغلانة دي' using errcode = 'P0001'; end if;
  if j.status <> 'completed' then raise exception 'تسجيل التحصيل بعد إتمام الشغلانة' using errcode = 'P0001'; end if;
  if public.svc_dispute_open_for(j.id, j.order_id) then
    raise exception 'فيه نزاع مفتوح على الشغلانة — التحصيل موقوف لحد قرار الإدارة' using errcode = 'P0001';
  end if;
  if c.status in ('collected','settled','partially_settled') then
    raise exception 'العمولة مسجلة كمحصّلة بالفعل (%)', c.status using errcode = 'P0001';
  end if;
  if c.status in ('waived','refunded') then
    raise exception 'العمولة حالتها % — رجّعها لمستحقة الأول', c.status using errcode = 'P0001';
  end if;

  m := case when p_method in ('cash','instapay','vodafone_cash','bank_transfer','wallet','other')
            then p_method else null end;
  if m is null then raise exception 'طريقة دفع غير معروفة: %', coalesce(p_method,'-') using errcode = 'P0001'; end if;

  amt := coalesce(p_amount, c.amount);
  if amt <= 0 then raise exception 'المبلغ لازم يكون أكبر من صفر' using errcode = 'P0001'; end if;
  if amt > c.amount then
    raise exception 'الرقم لازم يكون قيمة العمولة المستحقة (%) مش المبلغ المحصّل من العميل. مبلغ العميل بيتسجل في تحصيل المزوّد.',
      c.amount using errcode = 'P0001';
  end if;
  at := coalesce(p_collected_at, now());
  if at > now() then raise exception 'تاريخ التحصيل مش ممكن يكون في المستقبل' using errcode = 'P0001'; end if;

  insert into public.svc_collections(job_id, order_id, provider_id, commission_id, amount, method, reference,
      proof_note, submitted_by, status, reviewed_by, reviewed_at, review_note, is_test, collected_at, source, recorded_by)
  values (j.id, j.order_id, j.provider_id, c.id, amt, m, p_reference, p_note, auth.uid(), 'approved',
          auth.uid(), now(), p_note, j.is_test, at, 'admin', auth.uid())
  returning id into cid;

  update public.svc_commissions set status = 'collected', collected_at = at where id = c.id;

  insert into public.svc_transactions(kind, job_id, order_id, provider_id, amount, direction, method, reference,
      idempotency_key, created_by)
  values ('commission', j.id, j.order_id, j.provider_id, amt, 'in', m, p_reference,
          'collection:' || cid, auth.uid())
  on conflict (idempotency_key) do nothing;

  perform public.svc_audit_write('collection_record', 'commission', c.id::text,
    jsonb_build_object('status', c.status, 'collected_at', c.collected_at),
    jsonb_build_object('status', 'collected', 'collected_at', at, 'amount', amt, 'method', m,
                       'reference', p_reference, 'collection_id', cid), p_note);

  perform public.svc_notify((select p.user_id from public.svc_providers p where p.id = j.provider_id),
    'finance', 'تم تسجيل تحصيل العمولة',
    'الإدارة سجّلت تحصيل عمولة ' || amt || ' جنيه على الشغلانة ' || j.code || '.', j.order_id);

  return jsonb_build_object('ok', true, 'collection_id', cid, 'commission_id', c.id,
    'status', 'collected', 'amount', amt, 'commission_amount', c.amount,
    'collected_at', at, 'job_code', j.code);
end $function$
;
commit;
