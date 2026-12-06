-- 012: مبلغ التحصيل الفعلي + طريقة الدفع + عمولة على المبلغ المحصّل المؤكد
alter table public.svc_orders add column if not exists collected_amount numeric;
alter table public.svc_orders add column if not exists collection_method text;
alter table public.svc_orders add column if not exists collected_at timestamptz;
alter table public.svc_orders add column if not exists collected_by uuid;
alter table public.svc_jobs   add column if not exists collected_amount numeric;
alter table public.svc_jobs   add column if not exists collection_method text;

create or replace function public.svc_collection_method_ok(p text) returns text
language sql immutable as $$
  select case when p in ('cash','instapay','wallet','vodafone_cash','bank') then p else 'cash' end
$$;

create or replace function public.svc_provider_status(p_order uuid, p_status text, p_final numeric default null,
                                                     p_collected numeric default null, p_method text default null)
returns jsonb
language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare pid uuid := public.svc_my_provider_id(); o public.svc_orders; coll numeric; meth text;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.provider_id <> pid then raise exception 'الطلب ده مش بتاعك' using errcode = 'P0001'; end if;
  if p_status = 'provider_done' then
    if o.status not in ('agreed','on_way','arrived','started') then
      raise exception 'الطلب مش في مرحلة التنفيذ' using errcode = 'P0001';
    end if;
    if p_final is null or p_final <= 0 then raise exception 'اكتب السعر النهائي' using errcode = 'P0001'; end if;
    coll := coalesce(p_collected, p_final);
    if coll <= 0 then raise exception 'اكتب المبلغ اللي حصّلته' using errcode = 'P0001'; end if;
    meth := public.svc_collection_method_ok(coalesce(p_method, 'cash'));
    update public.svc_orders set status = 'provider_done', final_price = p_final,
           collected_amount = coll, collection_method = meth,
           collected_at = now(), collected_by = auth.uid(),
           provider_confirmed_at = now(),
           increase_requested = case when p_final > coalesce(agreed_price,0) then p_final else null end,
           updated_at = now() where id = o.id;
    insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
    values (o.id, auth.uid(), 'provider',
      'المزّود أكد إن الشغل خلص. السعر النهائي ' || p_final || ' ج. والمبلغ اللي حصّله ' || coll || ' ج.', 'system');
    perform public.svc_notify(o.resident_id, 'order', 'المزوّد خلص الشغل',
      'أكد إتمام الطلب ' || o.code || '. المبلغ المحصّل ' || coll || ' ج — راجعه وأكد أو اعترض.', o.id);
  elsif p_status in ('on_way','arrived','started') then
    if o.status not in ('agreed','on_way','arrived','started') then
      raise exception 'الطلب مش في مرحلة التنفيذ' using errcode = 'P0001';
    end if;
    update public.svc_orders set status = p_status, updated_at = now() where id = o.id;
    insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
    values (o.id, auth.uid(), 'provider',
      case p_status when 'on_way' then 'المزّود في الطريق إليك'
                    when 'arrived' then 'المزّود وصل'
                    else 'المزّود بدأ الشغل' end, 'system');
    perform public.svc_notify(o.resident_id, 'order', 'تحديث على طلبك',
      case p_status when 'on_way' then 'المزّود في الطريق' when 'arrived' then 'المزّود وصل'
                    else 'المزّود بدأ الشغل' end, o.id);
  else
    raise exception 'حالة غير مسموحة' using errcode = 'P0001';
  end if;
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $$;

create or replace function public.svc_issue_receipt(p_order uuid)
returns public.svc_receipts
language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare o public.svc_orders; r public.svc_receipts; rate numeric; amt numeric; jid uuid; meth text;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.status <> 'completed' then raise exception 'الإيصال بيتصدر بعد إتمام الطلب' using errcode = 'P0001'; end if;
  select * into r from public.svc_receipts where order_id = o.id;
  if r.id is not null then return r; end if;
  select id into jid from public.svc_jobs where order_id = o.id;
  amt := coalesce(o.collected_amount, o.final_price, o.agreed_price, 0);
  meth := public.svc_collection_method_ok(coalesce(o.collection_method, 'cash'));
  rate := public.svc_commission_rate();
  insert into public.svc_receipts(receipt_no, order_id, job_id, resident_id, provider_id, amount,
         commission_rate, commission_amount, payment_method, note, is_test)
  values (public.svc_receipt_no(), o.id, jid, o.resident_id, o.provider_id, amt, rate, round(amt * rate, 2),
          meth, 'المبلغ المحصّل المؤكد — العمولة على المبلغ المحصّل فقط', o.is_test)
  returning * into r;
  return r;
end $$;

create or replace function public.svc_confirm_completion(p_order uuid)
returns jsonb
language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare uid uuid := auth.uid(); o public.svc_orders; final numeric; coll numeric;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status not in ('provider_done','agreed','on_way','arrived','started') then
    raise exception 'الطلب مش جاهز للتأكيد (الحالة: %)', o.status using errcode = 'P0001';
  end if;
  final := coalesce(o.final_price, o.agreed_price);
  coll := coalesce(o.collected_amount, final);
  update public.svc_orders set status = 'completed', resident_confirmed_at = now(),
         final_price = final, collected_amount = coll, updated_at = now() where id = o.id;
  update public.svc_providers set completed_orders = completed_orders + 1, updated_at = now()
   where id = o.provider_id;
  if not exists (select 1 from public.svc_discipline_events d where d.order_id = o.id and d.event = 'late') then
    perform public.svc_discipline(o.provider_id, 'on_time', 1, o.id, 'وصول في الميعاد');
  end if;
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, uid, 'resident', 'تم تأكيد إتمام الخدمة بمبلغ محصّل ' || coll || ' ج.', 'system');
  perform public.svc_issue_receipt(o.id);
  perform public.svc_notify((select user_id from public.svc_providers where id = o.provider_id), 'order',
    'العميل أكد الإتمام', 'الطلب ' || o.code || ' خلص بمبلغ ' || coll || ' ج.', o.id);
  return jsonb_build_object('ok', true, 'final_price', final, 'collected_amount', coll,
    'receipt', (select to_jsonb(r) from public.svc_receipts r where r.order_id = o.id));
end $$;

create or replace function public.svc_orders_flow_sync()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare jid uuid;
begin
  if new.status = 'agreed' then
    jid := svc_job_open(new.id);
    update svc_jobs set agreed_price = coalesce(new.agreed_price, agreed_price), status = 'scheduled', updated_at = now()
     where order_id = new.id;
  elsif new.status in ('on_way','arrived','started') then
    update svc_jobs set status = 'in_progress', started_at = coalesce(started_at, now()), updated_at = now()
     where order_id = new.id;
  elsif new.status = 'provider_done' then
    update svc_jobs set status = 'provider_done', provider_done_at = now(),
           final_price = coalesce(new.final_price, final_price),
           collected_amount = coalesce(new.collected_amount, collected_amount),
           collection_method = coalesce(new.collection_method, collection_method), updated_at = now()
     where order_id = new.id;
  elsif new.status = 'completed' then
    jid := svc_job_open(new.id);
    update svc_jobs set status = 'completed', completed_at = now(),
           final_price = coalesce(new.final_price, new.agreed_price, final_price),
           collected_amount = coalesce(new.collected_amount, new.final_price, new.agreed_price, collected_amount),
           collection_method = coalesce(new.collection_method, collection_method), updated_at = now()
     where order_id = new.id;
    perform svc_job_settle(jid);
  elsif new.status = 'cancelled' then
    update svc_jobs set status = 'cancelled', cancelled_at = now(),
           cancel_reason = new.cancel_reason, cancelled_by = coalesce(new.cancelled_by, 'system'), updated_at = now()
     where order_id = new.id;
  elsif new.status = 'disputed' then
    update svc_jobs set status = 'disputed', updated_at = now() where order_id = new.id;
  end if;
  if jid is not null then
    insert into svc_job_events(job_id, status, actor, actor_id, note)
    values (jid, new.status, case when auth.uid() is null then 'system' else 'resident' end, auth.uid(), 'تحديث حالة من الطلب');
  end if;
  return new;
end $$;

create or replace function public.svc_job_settle(p_job uuid)
returns uuid language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare j svc_jobs; base numeric; rate numeric; amt numeric;
begin
  select * into j from svc_jobs where id = p_job;
  if j.id is null then return null; end if;
  base := coalesce(j.collected_amount, j.final_price, j.agreed_price, 0);
  rate := svc_commission_rate();
  amt := round(base * rate, 2);
  insert into svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status, due_at)
  values (j.id, j.order_id, j.provider_id, base, rate, amt, 'pending', now() + interval '14 days')
  on conflict (job_id) do update set base_amount = excluded.base_amount, rate = excluded.rate, amount = excluded.amount
    where svc_commissions.status = 'pending' and svc_commissions.amount <> excluded.amount;
  insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
  values ('job_value', j.id, j.order_id, j.provider_id, j.resident_id, base, 'in', 'direct', 'job:' || j.id || ':value', auth.uid())
  on conflict (idempotency_key) do nothing;
  insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
  values ('commission', j.id, j.order_id, j.provider_id, j.provider_id, amt, 'out', 'accrual', 'job:' || j.id || ':commission', auth.uid())
  on conflict (idempotency_key) do nothing;
  return (select id from svc_commissions where job_id = j.id);
end $$;
