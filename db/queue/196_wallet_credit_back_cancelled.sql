-- =====================================================================
-- 196_wallet_credit_back_cancelled.sql
--
--   (أ) عكس الخصم اللي اتعمل على محفظة المزوّد لما العمولة اتحصّلت على
--       شغلانة ملغية. credit بـsvc_wallet_apply.
--
--   المرجع هو نفس الطلب/العمولة، بس بمفتاح idempotency مختلف
--   ('comm_refund:<order>' بدل 'comm:<order>') — عشان svc_wallet_apply
--   بيتعامل مع تكرار المفتاح كـno-op، فلو استخدمنا نفس المفتاح الخصم
--   هيلغي الـcredit ومش هيحصل حاجة.
--
--   دليل: رصيد المحفظة قبل/بعد لكل مزوّد + الفرق الكلي.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (٠) بوابة: svc_wallet_apply لازم تقبل 'credit'
-- ---------------------------------------------------------------------
do $$
declare v_txt text;
begin
  select p.prosrc into v_txt from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname='public' and p.proname='svc_wallet_apply' limit 1;
  if v_txt is null then
    raise exception 'svc_wallet_apply مش موجودة — وقفت';
  end if;
  if v_txt not ilike '%credit%' then
    raise exception 'svc_wallet_apply مش بتتعامل مع credit — وقفت';
  end if;
  insert into _r values (5,'(٠) بوابة','svc_wallet_apply','PASS — بتقبل credit');
end $$;

-- ---------------------------------------------------------------------
-- (١) عكس الخصم لكل عمولة على شغلانة ملغية اتخصمت من المحفظة
-- ---------------------------------------------------------------------
do $$
declare
  r        record;
  v_bal    numeric;
  v_sum    numeric := 0;
  v_n      int := 0;
  v_out    text;
  v_tbl    text;
  v_col    text;
  v_before numeric;
  v_after  numeric;
  v_totb   numeric;
  v_tota   numeric;
  v_sql    text;
begin
  -- نلاقي جدول المحفظة وعمود الرصيد من الكتالوج (مش بالافتراض)
  select c.table_name, c.column_name into v_tbl, v_col
    from information_schema.columns c
   where c.table_schema='public'
     and c.table_name in ('svc_wallets','svc_wallet_accounts','svc_wallet')
     and c.column_name in ('balance','balance_egp')
   limit 1;

  if v_tbl is not null then
    v_sql := format('select coalesce(sum(%I),0) from public.%I', v_col, v_tbl);
    execute v_sql into v_totb;
    insert into _r values (10,'(١) قبل', format('رصيد %s.%s (مجموع كل المحافظ)', v_tbl, v_col), v_totb::text);
  else
    insert into _r values (10,'(١) قبل','جدول المحفظة','مش لاقي جدول محفظة بالاسم المتوقع — هعتمد على القيمة المرجّعة من svc_wallet_apply');
  end if;

  for r in
    with base as (
      select c.id as commission_id, c.amount, c.provider_id, j.id as job_id,
             coalesce(o.id, j.order_id) as order_id,
             (select p.user_id from public.svc_providers p where p.id = c.provider_id) as provider_user,
             (select coalesce(col.id::text,'—') from public.svc_collections col
               where col.commission_id = c.id order by col.id limit 1) as collection_id
        from public.svc_commissions c
        join public.svc_jobs j on j.id = c.job_id
        left join public.svc_orders o on o.id = c.order_id
       where j.status = 'cancelled' and c.status = 'refunded'
    ), tx as (
      -- اللي اتخصمت فعلاً من المحفظة (حركة خصم مرصودة)
      select b.* from base b
       where b.order_id is not null
         and exists (select 1 from public.svc_transactions t
                      where t.kind='commission' and t.direction='out'
                        and t.idempotency_key = 'comm:' || b.order_id::text)
         and not exists (select 1 from public.svc_transactions t2
                          where t2.kind='commission' and t2.direction='in'
                            and t2.idempotency_key = 'comm_refund:' || b.order_id::text)
    ), fb as (
      -- احتياطي: مفيش حركة مرصودة في svc_transactions، بس فيه تحصيل من غير تحصيل مربوط
      select b.* from base b
       where b.order_id is not null
         and b.collection_id = '—'
         and not exists (select 1 from public.svc_transactions t2
                          where t2.kind='commission' and t2.direction='in'
                            and t2.idempotency_key = 'comm_refund:' || b.order_id::text)
    )
    select * from tx
    union all
    select * from fb where not exists (select 1 from tx)
     order by 1
  loop
    v_out := '';
    if r.provider_user is null then
      v_out := 'FAIL: مفيش حساب للمزوّد ' || r.provider_id::text;
    elsif r.order_id is null then
      v_out := 'FAIL: مفيش طلب مربوط بالعمولة';
    else
      begin
        if v_tbl is not null then
          execute format('select %I from public.%I where user_id = $1', v_col, v_tbl)
            into v_before using r.provider_user;
        end if;
        v_bal := public.svc_wallet_apply(
                   r.provider_user, 'commission', 'credit', r.amount,
                   'comm_refund:' || r.order_id::text, 'order', r.order_id,
                   'عكس عمولة — شغلانة ملغية');
        v_after := v_bal;
        v_sum := v_sum + r.amount;
        v_n := v_n + 1;
        v_out := format('credited %s · المحفظة قبل=%s بعد=%s · تحصيل مربوط=%s',
                        r.amount, coalesce(v_before::text,'؟'), v_after, r.collection_id);
      exception when others then
        v_out := 'FAIL: ' || sqlstate || ' · ' || sqlerrm;
      end;
    end if;
    insert into _r values (20,'(١) عكس خصم', 'عمولة ' || r.commission_id::text || ' · ' || r.amount::text, v_out);
  end loop;

  insert into _r values (25,'(١) ملخص','عدد الـcredits · المجموع',
    format('%s عملية · %s', v_n, v_sum));

  if v_tbl is not null then
    v_sql := format('select coalesce(sum(%I),0) from public.%I', v_col, v_tbl);
    execute v_sql into v_tota;
    insert into _r values (30,'(١) بعد', format('رصيد %s.%s (مجموع كل المحافظ)', v_tbl, v_col),
      format('قبل=%s · بعد=%s · الفرق=%s · %s', v_totb, v_tota, (v_tota - v_totb),
        case when round(v_tota - v_totb, 2) = round(v_sum, 2) then 'PASS — الفرق مطابق للمبلغ المعكوس'
             else 'FAIL — الفرق مش مطابق' end));
  end if;
end $$;

-- ---------------------------------------------------------------------
-- (٢) إثبات: حركات المحفظة على الشغلانات الملغية
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 40, '(٢) الحركات', t.direction || ' · ' || t.kind || ' · ' || coalesce(t.amount,0)::text,
       t.idempotency_key
  from public.svc_transactions t
 where t.kind = 'commission'
   and (t.idempotency_key like 'comm:%' or t.idempotency_key like 'comm_refund:%')
   and exists (select 1 from public.svc_jobs j
                where j.status='cancelled'
                  and (j.id = t.job_id or j.order_id = t.order_id))
 order by t.idempotency_key;

insert into _r (ord, sec, item, detail)
select 45, '(٢) الحركات','عدد الحركات','count=' || count(*)::text
  from public.svc_transactions t
 where t.kind='commission' and t.idempotency_key like 'comm_refund:%';

select sec, item, detail from _r order by ord, item;
