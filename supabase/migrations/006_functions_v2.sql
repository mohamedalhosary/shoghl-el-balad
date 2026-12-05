-- =====================================================================
-- 006_functions_v2.sql — النسخ المعدلة من الدوال بعد تعديلات المحفظة
-- =====================================================================

create or replace function public.svc_notify(p_user uuid, p_kind text, p_title text, p_body text default null, p_order uuid default null)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if p_user is null then return; end if;
  insert into public.svc_notifications(user_id, kind, title, body, order_id)
  values (p_user, p_kind, p_title, p_body, p_order);
end $$;

-- ---------- التسوية: العمولة على صافي المزوّد ----------
create or replace function public.svc_settle(p_order uuid, p_reason text default 'confirm')
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  o public.svc_orders; h public.svc_escrow_holds; s public.svc_settings; pr public.svc_providers;
  final numeric; v_held numeric; net numeric; commission numeric; refund numeric; res jsonb;
begin
  s := public.svc_setting();
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  select * into h from public.svc_escrow_holds where order_id = o.id for update;
  if h.id is null then raise exception 'مفيش مبلغ محجوز للطلب ده' using errcode = 'P0001'; end if;
  final := coalesce(o.final_price, o.agreed_price, h.amount);
  v_held := h.amount;
  if final > v_held then
    raise exception 'السعر النهائي أعلى من المحجوز' using errcode = 'P0001';
  end if;

  -- العمولة على المبلغ اللي المزوّد بيستلمه: net = final / (1 + rate)
  net := round(final / (1 + s.commission_rate), 2);
  commission := final - net;
  refund := v_held - final;
  select * into pr from public.svc_providers where id = o.provider_id;

  -- الساكن: فك الحجز كله، والفرق يرجع للمتاح
  update public.svc_wallets set held = greatest(held - v_held, 0), available = available + greatest(refund,0), updated_at = now()
   where user_id = o.resident_id;
  if refund > 0 then
    perform public.svc_ledger_add(o.resident_id, 'refund', refund, o.id, null, 'فرق رجع لمحفظتك بعد إنهاء الطلب');
  end if;

  -- المزوّد: صافي بعد العمولة
  if pr.user_id is not null then
    perform public.svc_wallet_ensure(pr.user_id);
    update public.svc_wallets set available = available + net, updated_at = now() where user_id = pr.user_id;
    perform public.svc_ledger_add(pr.user_id, 'provider_credit', net, o.id, null,
      'استلمت ' || net || ' ج من أصل ' || final || ' ج (عمولة التطبيق ' || commission || ' ج)');
    perform public.svc_ledger_add(pr.user_id, 'commission', 0, o.id, null,
      'عمولة التطبيق ' || commission || ' ج على صافي ' || net || ' ج');
    perform public.svc_notify(pr.user_id, 'money', 'تحويل من الضمان',
      'اتحول لك ' || net || ' ج على محفظتك (العمولة ' || commission || ' ج).', o.id);
  end if;

  insert into public.svc_commission_ledger(order_id, provider_id, final_price, rate, commission, net_to_provider)
  values (o.id, o.provider_id, final, s.commission_rate, commission, net)
  on conflict (order_id) do update set final_price = final, commission = commission, net_to_provider = net;

  update public.svc_escrow_holds
     set status = case when refund > 0 then 'partial' else 'released' end,
         released_at = now(), release_amount = final, refund_amount = greatest(refund, 0)
   where id = h.id;

  update public.svc_orders
     set status = 'completed', release_kind = p_reason,
         auto_released = (p_reason = 'auto'),
         resident_confirmed_at = coalesce(resident_confirmed_at, now()),
         updated_at = now()
   where id = o.id;

  update public.svc_providers set completed_orders = completed_orders + 1, updated_at = now()
   where id = o.provider_id;

  if not exists (select 1 from public.svc_discipline_events d where d.order_id = o.id and d.event = 'late') then
    perform public.svc_discipline(o.provider_id, 'on_time', 1, o.id, 'وصول في الميعاد');
  end if;

  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, o.resident_id, 'resident',
    case when p_reason = 'auto'
      then 'الضمان اتحرر تلقائيًا للمزوّد بعد انتهاء مدة التأكيد (' || final || ' ج).'
      else 'تم تأكيد إتمام الخدمة. المبلغ اتحول للمزوّد بعد خصم العمولة.' end, 'system');
  perform public.svc_notify(o.resident_id, 'order', 'الطلب خلص', 'تم إنهاء الطلب ' || o.code || ' وتحرير الضمان.', o.id);

  return jsonb_build_object('ok', true, 'final_price', final, 'net_to_provider', net,
                            'commission', commission, 'refund', greatest(refund,0), 'reason', p_reason);
end $$;

-- ---------- تأكيد الإتمام من الساكن ----------
create or replace function public.svc_confirm_completion(p_order uuid, p_accept_increase boolean default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); o public.svc_orders; h public.svc_escrow_holds; final numeric;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status not in ('provider_done','agreed','on_way','arrived','started') then
    raise exception 'الطلب مش جاهز للتأكيد (الحالة: %)', o.status using errcode = 'P0001';
  end if;
  select * into h from public.svc_escrow_holds where order_id = o.id for update;
  if h.id is null then raise exception 'مفيش مبلغ محجوز للطلب ده' using errcode = 'P0001'; end if;
  final := coalesce(o.final_price, o.agreed_price, h.amount);
  if final > h.amount then
    if p_accept_increase is true then
      perform public.svc_hold_funds(uid, final - h.amount, o.id);
      update public.svc_escrow_holds set amount = final where id = h.id;
      update public.svc_orders set increase_approved = true where id = o.id;
    else
      raise exception 'السعر النهائي أعلى من المبلغ المحجوز. وافق على الزيادة الأول.' using errcode = 'P0001';
    end if;
  end if;
  return public.svc_settle(o.id, 'confirm');
end $$;

-- ---------- حالات المزوّد + التحرير الفوري للعمالة اليومية ----------
create or replace function public.svc_provider_status(p_order uuid, p_status text, p_final numeric default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare pid uuid := public.svc_my_provider_id(); o public.svc_orders; s public.svc_settings;
        instant boolean; res jsonb;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  s := public.svc_setting();
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.provider_id <> pid then raise exception 'الطلب ده مش بتاعك' using errcode = 'P0001'; end if;

  if p_status = 'provider_done' then
    if o.status not in ('agreed','on_way','arrived','started') then
      raise exception 'الطلب مش في مرحلة التنفيذ' using errcode = 'P0001';
    end if;
    if p_final is null or p_final <= 0 then raise exception 'اكتب السعر النهائي' using errcode = 'P0001'; end if;
    select (release_mode = 'instant') into instant from public.svc_categories where id = o.category_id;
    update public.svc_orders
       set status = 'provider_done', final_price = p_final, provider_confirmed_at = now(),
           increase_requested = case when p_final > coalesce(agreed_price,0) then p_final else null end,
           release_deadline = now() + make_interval(hours => s.auto_release_hours),
           release_kind = case when coalesce(instant,false) then 'instant' else 'confirm' end,
           updated_at = now()
     where id = o.id;
    insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
    values (o.id, auth.uid(), 'provider', 'المزّود أكد إن الشغل خلص. السعر النهائي ' || p_final || ' ج.', 'system');
    if coalesce(instant, false) and p_final <= (select amount from public.svc_escrow_holds where order_id = o.id) then
      -- عمالة يومية: تحرير فوري
      res := public.svc_settle(o.id, 'instant');
      return jsonb_build_object('ok', true, 'status', 'completed', 'settled', true, 'detail', res);
    end if;
    perform public.svc_notify(o.resident_id, 'order', 'المزوّد خلص الشغل',
      'أكد إتمام الطلب ' || o.code || ' بسعر ' || p_final || ' ج. عندك ' || s.auto_release_hours || ' ساعة للتأكيد.', o.id);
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
      case p_status when 'on_way' then 'المزّود في الطريق' when 'arrived' then 'المزّود وصل' else 'المزّود بدأ الشغل' end, o.id);
  else
    raise exception 'حالة غير مسموحة' using errcode = 'P0001';
  end if;
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $$;

-- ---------- التحرير التلقائي بعد انتهاء المدة ----------
create or replace function public.svc_auto_release_sweep()
returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0;
begin
  for r in select o.id from public.svc_orders o
            where o.status = 'provider_done'
              and o.release_deadline is not null
              and o.release_deadline < now()
              and not exists (select 1 from public.svc_disputes d where d.order_id = o.id and d.status = 'open')
  loop
    begin
      perform public.svc_settle(r.id, 'auto');
      n := n + 1;
    exception when others then null;
    end;
  end loop;
  return n;
end $$;

-- ---------- الشحن المعلّق: انتهاء بعد 24 ساعة ----------
create or replace function public.svc_topup_sweep()
returns int language plpgsql security definer set search_path = public, pg_temp as $$
declare r record; n int := 0;
begin
  for r in select * from public.svc_topup_requests
            where status = 'pending' and expires_at is not null and expires_at < now()
  loop
    update public.svc_topup_requests
       set status = 'expired', reviewed_at = now(),
           cancel_reason = 'مفيش مطابقة للتحويل خلال 24 ساعة'
     where id = r.id;
    perform public.svc_notify(r.user_id, 'money', 'الشحن اتلغى',
      'طلب شحن ' || r.amount || ' ج اتلغى لأن التحويل ماتطابقش خلال 24 ساعة. راجع رقم العملية وحاول تاني.', null);
    n := n + 1;
  end loop;
  return n;
end $$;

-- ---------- أرقام المحوّل المسجلة ----------
create or replace function public.svc_payers()
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'phone',p.phone,'label',p.label,'is_active',p.is_active)
                     order by p.created_at) from public.svc_payer_numbers p where p.user_id = uid), '[]'::jsonb);
end $$;

create or replace function public.svc_payer_add(p_phone text, p_label text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); p public.svc_payer_numbers;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  if coalesce(trim(p_phone),'') !~ '^01[0-9]{9}$' then
    raise exception 'اكتب رقم موبايل مصري صحيح (11 رقم يبدأ بـ 01)' using errcode = 'P0001';
  end if;
  insert into public.svc_payer_numbers(user_id, phone, label) values (uid, trim(p_phone), p_label)
  on conflict (user_id, phone) do update set is_active = true, label = coalesce(p_label, public.svc_payer_numbers.label)
  returning * into p;
  return to_jsonb(p);
end $$;

create or replace function public.svc_payer_remove(p_id uuid)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid();
begin
  update public.svc_payer_numbers set is_active = false where id = p_id and user_id = uid;
  return jsonb_build_object('ok', true);
end $$;

-- ---------- الشحن (المطابقة على أرقام المحوّل) ----------
create or replace function public.svc_request_topup(p_amount numeric, p_method text, p_ref text, p_sender text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); s public.svc_settings; today numeric; t public.svc_topup_requests;
        payer public.svc_payer_numbers; w public.svc_wallets;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  s := public.svc_setting();
  if p_amount is null or p_amount < s.min_topup then
    raise exception 'أقل مبلغ شحن % ج', s.min_topup using errcode = 'P0001';
  end if;
  if p_method not in ('vodafone_cash','instapay') then raise exception 'طريقة الشحن غير معروفة' using errcode = 'P0001'; end if;
  if coalesce(trim(p_ref),'') = '' then raise exception 'اكتب رقم العملية' using errcode = 'P0001'; end if;
  if coalesce(trim(p_sender),'') = '' then raise exception 'اكتب الرقم اللي حوّلت منه' using errcode = 'P0001'; end if;
  select * into payer from public.svc_payer_numbers
   where user_id = uid and phone = trim(p_sender) and is_active limit 1;
  if payer.id is null then
    raise exception 'الرقم اللي حوّلت منه مش مسجل عندك. سجّله الأول من «أرقام المحوّل».' using errcode = 'P0001';
  end if;
  w := public.svc_wallet_ensure(uid);
  if w.available + w.held + p_amount > s.max_balance then
    raise exception 'الشحن هيتعدى الحد الأقصى للرصيد (%)', s.max_balance using errcode = 'P0001';
  end if;
  select coalesce(sum(amount),0) into today from public.svc_topup_requests
   where user_id = uid and status in ('pending','approved') and created_at > now() - interval '1 day';
  if today + p_amount > s.daily_topup_limit then
    raise exception 'وصلت للحد اليومي للشحن (%)', s.daily_topup_limit using errcode = 'P0001';
  end if;
  if exists (select 1 from public.svc_topup_requests where txn_ref = trim(p_ref)) then
    raise exception 'رقم العملية ده مستخدم قبل كده' using errcode = 'P0001';
  end if;
  insert into public.svc_topup_requests(user_id, amount, method, txn_ref, sender_phone, payer_id, expires_at)
  values (uid, p_amount, p_method, trim(p_ref), trim(p_sender), payer.id, now() + make_interval(hours => s.topup_expiry_hours))
  returning * into t;
  perform public.svc_notify(uid, 'money', 'طلب شحن تحت المراجعة',
    'استلمنا طلب شحن ' || p_amount || ' ج. المطابقة بتاخد لحد 15 دقيقة.', null);
  return to_jsonb(t);
end $$;

-- ---------- السحب/الاسترجاع (للمزّود والساكن) ----------
create or replace function public.svc_request_withdrawal(p_amount numeric, p_number text, p_kind text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); s public.svc_settings;
        w public.svc_wallets; p public.svc_payouts; k text;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  s := public.svc_setting();
  k := coalesce(p_kind, case when pid is not null then 'provider_earning' else 'resident_refund' end);
  if k not in ('provider_earning','resident_refund') then raise exception 'نوع السحب غير معروف' using errcode = 'P0001'; end if;
  if k = 'provider_earning' and pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'اكتب مبلغ صحيح' using errcode = 'P0001'; end if;
  if k = 'provider_earning' and p_amount < s.min_payout then
    raise exception 'أقل مبلغ سحب % ج', s.min_payout using errcode = 'P0001';
  end if;
  if coalesce(trim(p_number),'') !~ '^01[0-9]{9}$' then
    raise exception 'اكتب رقم موبايل مصري صحيح (11 رقم يبدأ بـ 01)' using errcode = 'P0001';
  end if;
  w := public.svc_wallet_ensure(uid);
  if w.available < p_amount then raise exception 'الرصيد المتاح مش كافي' using errcode = 'P0001'; end if;
  update public.svc_wallets set available = available - p_amount, updated_at = now() where user_id = uid;
  insert into public.svc_payouts(provider_id, user_id, amount, wallet_number, kind)
  values (pid, uid, p_amount, trim(p_number), k) returning * into p;
  perform public.svc_ledger_add(uid, 'payout', -p_amount, null, p.id,
    case when k = 'provider_earning' then 'طلب سحب أرباح' else 'طلب استرجاع رصيد' end);
  perform public.svc_notify(uid, 'money', 'طلب سحب تحت المراجعة',
    'طلب ' || p_amount || ' ج على ' || trim(p_number) || '. بيتحول خلال 24 ساعة.', null);
  return to_jsonb(p);
end $$;

-- ---------- المحفظة ----------
create or replace function public.svc_wallet()
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid(); w public.svc_wallets; s public.svc_settings;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  s := public.svc_setting();
  w := public.svc_wallet_ensure(uid);
  return jsonb_build_object(
    'available', w.available, 'held', w.held,
    'fees', jsonb_build_object('topup', s.fee_note_topup, 'withdraw', s.fee_note_withdraw, 'commission', s.commission_note),
    'min_topup', s.min_topup, 'min_payout', s.min_payout,
    'app_wallet_number', s.app_wallet_number, 'app_instapay', s.app_instapay,
    'ledger', coalesce((select jsonb_agg(jsonb_build_object('id',l.id,'kind',l.kind,'amount',l.amount,
        'available_after',l.available_after,'held_after',l.held_after,'note',l.note,'order_id',l.order_id,
        'created_at',l.created_at) order by l.created_at desc)
      from (select * from public.svc_wallet_ledger where user_id = uid order by created_at desc limit 60) l), '[]'::jsonb),
    'topups', coalesce((select jsonb_agg(jsonb_build_object('id',t.id,'amount',t.amount,'method',t.method,
        'status',t.status,'txn_ref',t.txn_ref,'sender_phone',t.sender_phone,'cancel_reason',t.cancel_reason,
        'created_at',t.created_at) order by t.created_at desc)
      from (select * from public.svc_topup_requests where user_id = uid order by created_at desc limit 20) t), '[]'::jsonb),
    'withdrawals', coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'amount',p.amount,'status',p.status,
        'wallet_number',p.wallet_number,'kind',p.kind,'reject_reason',p.reject_reason,
        'requested_at',p.requested_at) order by p.requested_at desc)
      from public.svc_payouts p where p.user_id = uid), '[]'::jsonb),
    'payers', public.svc_payers()
  );
end $$;

-- ---------- الإشعارات ----------
create or replace function public.svc_notifications_list(p_limit int default 50)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id',n.id,'kind',n.kind,'title',n.title,'body',n.body,
      'order_id',n.order_id,'read_at',n.read_at,'created_at',n.created_at) order by n.created_at desc)
    from (select * from public.svc_notifications where user_id = uid order by created_at desc limit greatest(1,least(200,p_limit))) n), '[]'::jsonb);
end $$;

create or replace function public.svc_notifications_read(p_id uuid default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  if p_id is null then
    update public.svc_notifications set read_at = now() where user_id = uid and read_at is null;
  else
    update public.svc_notifications set read_at = now() where id = p_id and user_id = uid;
  end if;
  return jsonb_build_object('ok', true);
end $$;
