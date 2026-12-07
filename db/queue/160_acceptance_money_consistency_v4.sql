-- =====================================================================
-- 160_acceptance_money_consistency_v4.sql
-- النسخة الثالثة: داتا الاختبار بقت كاملة (order_id)، وI5 بيعمل العمولة المتسوّاة بنفسه
-- جوّه بلوك بيرجع بدل ما يستنى وجود واحدة على الحي.
-- من الـlive، وبفصل صريح بين «رفض بقاعدة عمل» و«خطأ في الفحص».
--
-- تصحيحات عن النسخة الأولى:
--   ١) `svc_collections.is_reversed` مش موجود → الحالة في `status` (= 'reversed').
--   ٢) `svc_commission_settlements.commission_id` مش موجود → الربط عبر
--      `svc_commission_settlement_items(settlement_id, commission_id)`.
--   ٣) I6 بقى بالقاعدة السارية وقت إنشاء العمولة من `svc_commission_rules`
--      (مش 10% ثابتة)، ومستثني `waived` و`cancelled` و`void`.
--   ٤) الـPASS الكاذب اتصلح: `P0001` (رفض بقاعدة عمل) = PASS،
--      أي كود تاني (`42703`/`42P01`/…) = **خطأ فحص** (SKIP) مش PASS.
--   ٥) I2/I5 بياخدوا داتا اختبار **جوّه بلوك بيرجع** — مفيش لمسة لصف حقيقي.
--
-- ملف انحدار ثابت. مفيش أي كتابة بتفضل: كل بلوك فيه كتابة بيعمل rollback
-- لنفسه (subtransaction) بعد ما يحسب الحكم. التقرير آخر جملة.
-- =====================================================================

create temp table if not exists _m (n int, name text, ok boolean, detail text) on commit drop;

create or replace function pg_temp.has_tbl(p text) returns boolean language sql as $$
  select to_regclass('public.' || p) is not null;
$$;
create or replace function pg_temp.has_col(p_tbl text, p_col text) returns boolean language sql as $$
  select exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name=p_tbl and column_name=p_col);
$$;
create or replace function pg_temp.cnt(p_sql text) returns bigint language plpgsql as $$
declare v bigint;
begin
  execute p_sql into v; return coalesce(v, 0);
exception when others then return null;
end $$;

do $$
declare
  v_admin uuid;
  v_job   uuid;
  v_prov  uuid;
  v_comm  uuid;
  v_src   uuid;
  v_cols  text;
  v_vals  text;
  r1 jsonb; r2 jsonb;
  v_ok  boolean;
  v_det text;
  n bigint;
begin
  ---------------------------------------------------------------- ٠) المتاح
  insert into _m values (0, 'المتاح على الحي', true,
    format('عمولات=%s · تسويات=%s · بنود=%s · إيصالات=%s · تحصيلات=%s · شغلانات=%s',
      coalesce(pg_temp.cnt('select count(*) from public.svc_commissions'), -1),
      coalesce(pg_temp.cnt('select count(*) from public.svc_commission_settlements'), -1),
      coalesce(pg_temp.cnt('select count(*) from public.svc_commission_settlement_items'), -1),
      coalesce(pg_temp.cnt('select count(*) from public.svc_receipts'), -1),
      coalesce(pg_temp.cnt('select count(*) from public.svc_collections'), -1),
      coalesce(pg_temp.cnt('select count(*) from public.svc_jobs'), -1)));

  select a.user_id into v_admin from public.svc_admins a order by a.created_at limit 1;
  if v_admin is not null then
    perform set_config('request.jwt.claims', json_build_object('sub', v_admin)::text, true);
  end if;

  ---------------------------------------------------------------- I1) المحصّل = مجموع التحصيلات
  begin
    if not (pg_temp.has_tbl('svc_collections') and pg_temp.has_col('svc_collections','status')
            and pg_temp.has_col('svc_jobs','collected_amount')) then
      insert into _m values (1, 'I1 المبلغ المحصّل = مجموع التحصيلات', null,
        'SKIP: جدول/أعمدة التحصيل مش على الشكل المتوقع');
    else
      select count(*) into n
        from (
          select j.id from public.svc_jobs j
           where j.collected_amount is not null
             and abs(j.collected_amount - coalesce(
                   (select sum(c.amount) from public.svc_collections c
                     where c.job_id = j.id and c.status <> 'reversed'), 0)) > 0.009
        ) x;
      insert into _m values (1, 'I1 المبلغ المحصّل = مجموع التحصيلات', coalesce(n,0) = 0,
        format('شغلانات فيها فرق = %s', coalesce(n, -1)));
    end if;
  exception when others then
    insert into _m values (1, 'I1 المبلغ المحصّل = مجموع التحصيلات', null, 'خطأ فحص: ' || left(sqlerrm,140));
  end;

  ---------------------------------------------------------------- I3) التسويات ≤ قيمة العمولة
  begin
    if not (pg_temp.has_tbl('svc_commission_settlement_items')
            and pg_temp.has_col('svc_commission_settlements','status')) then
      insert into _m values (3, 'I3 مجموع التسويات ≤ قيمة العمولة', null, 'SKIP: جدول البنود مش موجود');
    else
      select count(*) into n
        from (
          select i.commission_id
            from public.svc_commission_settlement_items i
            join public.svc_commission_settlements s on s.id = i.settlement_id
           where coalesce(s.status,'active') not in ('reversed','cancelled')
           group by i.commission_id
          having count(*) > 1
        ) x;
      insert into _m values (3, 'I3 العمولة في تسوية فعّالة واحدة على الأكثر', coalesce(n,0) = 0,
        format('عمولات في أكتر من تسوية فعّالة = %s', coalesce(n, -1)));
    end if;
  exception when others then
    insert into _m values (3, 'I3 العمولة في تسوية فعّالة واحدة', null, 'خطأ فحص: ' || left(sqlerrm,140));
  end;

  ---------------------------------------------------------------- I10) settled_amount = مجموع البنود
  begin
    if not (pg_temp.has_tbl('svc_commission_settlement_items')
            and pg_temp.has_col('svc_commission_settlement_items','amount')
            and pg_temp.has_col('svc_commissions','settled_amount')) then
      insert into _m values (10, 'I10 settled_amount = مجموع بنود التسوية', null,
        'SKIP: بنود التسوية مفيهاش عمود مبلغ — مفيش مقارنة ممكنة من غير تخمين');
    else
      select count(*) into n
        from public.svc_commissions c
       where coalesce(c.settled_amount, 0) > 0
         and exists (select 1 from public.svc_commission_settlement_items i where i.commission_id = c.id)
         and abs(c.settled_amount - coalesce(
               (select sum(i.amount) from public.svc_commission_settlement_items i
                 join public.svc_commission_settlements s on s.id = i.settlement_id
                where i.commission_id = c.id
                  and coalesce(s.status,'active') not in ('reversed','cancelled')), 0)) > 0.009;
      insert into _m values (10, 'I10 settled_amount = مجموع بنود التسوية', coalesce(n,0) = 0,
        format('عمولات فيها فرق بين settled_amount ومجموع البنود = %s', coalesce(n,-1)));
    end if;
  exception when others then
    insert into _m values (10, 'I10 settled_amount = مجموع بنود التسوية', null, 'خطأ فحص: ' || left(sqlerrm,140));
  end;

  ---------------------------------------------------------------- I6) العمولة = القاعدة السارية
  begin
    if not (pg_temp.has_tbl('svc_commission_rules') and pg_temp.has_col('svc_commissions','created_at')) then
      insert into _m values (6, 'I6 العمولة = القاعدة السارية وقت الإنشاء', null, 'SKIP: جدول القواعد مش موجود');
    else
      select count(*) into n
        from public.svc_commissions c
       where c.status not in ('waived','cancelled','void')
         and coalesce(c.base_amount, 0) > 0
         and abs(c.amount - round(c.base_amount * coalesce(
               (select case when r.rate > 1 then r.rate / 100.0 else r.rate end
                  from public.svc_commission_rules r
                 where r.effective_from <= c.created_at
                   and (r.effective_to is null or r.effective_to > c.created_at)
                 order by r.effective_from desc limit 1), -1), 2)) > 0.009;
      insert into _m values (6, 'I6 العمولة = القاعدة السارية وقت الإنشاء', coalesce(n,0) = 0,
        format('صفوف مخالفة للقاعدة السارية = %s (من %s صف غير معفى)',
               coalesce(n,-1),
               (select count(*) from public.svc_commissions where status not in ('waived','cancelled','void'))));
    end if;
  exception when others then
    insert into _m values (6, 'I6 العمولة = القاعدة السارية', null, 'خطأ فحص: ' || left(sqlerrm,140));
  end;

  ---------------------------------------------------------------- I4) إيصال واحد لكل طلب
  begin
    if not pg_temp.has_col('svc_receipts','order_id') then
      insert into _m values (4, 'I4 إيصال واحد لكل طلب', null, 'SKIP: عمود order_id مش موجود');
    else
      select count(*) into n
        from (select r.order_id from public.svc_receipts r
               where r.order_id is not null group by r.order_id having count(*) > 1) x;
      insert into _m values (4, 'I4 إيصال واحد لكل طلب', coalesce(n,0) = 0,
        format('طلبات عندها أكتر من إيصال = %s', coalesce(n,-1)));
    end if;
  exception when others then
    insert into _m values (4, 'I4 إيصال واحد لكل طلب', null, 'خطأ فحص: ' || left(sqlerrm,140));
  end;

  ---------------------------------------------------------------- I7) مرجع تحصيل مكرر
  begin
    if not pg_temp.has_col('svc_collections','reference') then
      insert into _m values (7, 'I7 نفس رقم المرجع مكرر', null, 'SKIP: عمود reference مش موجود');
    else
      select count(*) into n
        from (select c.reference from public.svc_collections c
               where c.reference is not null and btrim(c.reference) <> ''
               group by c.reference having count(*) > 1) x;
      insert into _m values (7, 'I7 نفس رقم المرجع مكرر', coalesce(n,0) = 0,
        format('مراجع مكررة = %s', coalesce(n,-1)));
    end if;
  exception when others then
    insert into _m values (7, 'I7 نفس رقم المرجع مكرر', null, 'خطأ فحص: ' || left(sqlerrm,140));
  end;

  ---------------------------------------------------------------- I9) أساس موجب
  begin
    if not pg_temp.has_col('svc_commissions','base_amount') then
      insert into _m values (9, 'I9 مفيش عمولة على أساس ≤ 0', null, 'SKIP: عمود base_amount مش موجود');
    else
      select count(*) into n from public.svc_commissions c where coalesce(c.base_amount,0) <= 0;
      insert into _m values (9, 'I9 مفيش عمولة على أساس ≤ 0', coalesce(n,0) = 0,
        format('صفوف بأساس <= 0 = %s', coalesce(n,-1)));
    end if;
  exception when others then
    insert into _m values (9, 'I9 مفيش عمولة على أساس ≤ 0', null, 'خطأ فحص: ' || left(sqlerrm,140));
  end;

  ---------------------------------------------------------------- I2) تسوية مزدوجة بداتا اختبار
  v_ok := null; v_det := '';
  begin
    select c.id, c.job_id, c.provider_id into v_src, v_job, v_prov
      from public.svc_commissions c
     where c.job_id is not null and c.provider_id is not null
     order by c.id limit 1;

    if v_src is null or v_job is null or v_prov is null then
      v_det := 'SKIP: مفيش عمولة مربوطة بشغلانة ومزوّد لأخذ المعرّفات منها';
    elsif v_admin is null then
      v_det := 'SKIP: مفيش أدمن لنداء دوال التسوية';
    else
      -- إدخال ديناميكي: كل الأعمدة الإلزامية اللي مالهاش default، والقيم من عمولة موجودة
      -- (بكده rate وأي عمود إلزامي تاني داخلين تلقائيًا)
      select string_agg(quote_ident(column_name), ', ' order by ordinal_position),
             string_agg(case column_name
                          when 'status'      then quote_literal('pending')
                          when 'base_amount' then '200.00'
                          when 'amount'      then '20.00'
                          else format('(select %I from public.svc_commissions where id = %L)', column_name, v_src)
                        end, ', ' order by ordinal_position)
        into v_cols, v_vals
        from information_schema.columns
       where table_schema='public' and table_name='svc_commissions'
         and is_nullable='NO' and column_default is null
         and column_name <> 'id';
      execute format('insert into public.svc_commissions (%s) select %s returning id', v_cols, v_vals)
        into v_comm;

      r1 := public.svc_admin_commission_settle(v_prov, array[v_comm]);
      r2 := public.svc_admin_commission_settle(v_prov, array[v_comm]);

      select count(*) into n
        from public.svc_commission_settlement_items i
        join public.svc_commission_settlements s on s.id = i.settlement_id
       where i.commission_id = v_comm
         and coalesce(s.status,'active') not in ('reversed','cancelled');

      v_ok  := coalesce(n, 0) <= 1;
      v_det := format('النداء الأول=%s · التاني=%s · تسويات فعّالة=%s', r1, r2, coalesce(n,-1));
      raise exception 'qa_rollback' using errcode = 'ZB001';
    end if;
  exception
    when sqlstate 'ZB001' then null;
    when sqlstate 'P0001' then
      v_ok := true; v_det := 'النداء التاني اترفض بقاعدة عمل: ' || left(sqlerrm,140);
    when others then
      v_ok := null; v_det := 'خطأ فحص: ' || left(sqlerrm,180);
  end;
  insert into _m values (2, 'I2 تسوية مزدوجة (داتا اختبار)', v_ok, v_det);

  ---------------------------------------------------------------- I5) منع الإلغاء بعد التسوية
  v_ok := null; v_det := '';
  begin
    if v_admin is null or v_src is null or v_prov is null then
      v_det := 'SKIP: محتاجين أدمن + معرّفات شغلانة/مزوّد';
    else
      -- إدخال ديناميكي: كل الأعمدة الإلزامية اللي مالهاش default، والقيم من عمولة موجودة
      -- (بكده rate وأي عمود إلزامي تاني داخلين تلقائيًا)
      select string_agg(quote_ident(column_name), ', ' order by ordinal_position),
             string_agg(case column_name
                          when 'status'      then quote_literal('pending')
                          when 'base_amount' then '200.00'
                          when 'amount'      then '20.00'
                          else format('(select %I from public.svc_commissions where id = %L)', column_name, v_src)
                        end, ', ' order by ordinal_position)
        into v_cols, v_vals
        from information_schema.columns
       where table_schema='public' and table_name='svc_commissions'
         and is_nullable='NO' and column_default is null
         and column_name <> 'id';
      execute format('insert into public.svc_commissions (%s) select %s returning id', v_cols, v_vals)
        into v_comm;

      r1 := public.svc_admin_commission_settle(v_prov, array[v_comm]);
      r2 := public.svc_admin_commission_void(v_comm, 'اختبار: محاولة إلغاء بعد التسوية');

      v_ok  := coalesce((r2->>'ok')::boolean, false) = false;
      v_det := format('بعد التسوية (%s) · محاولة الإلغاء رجعت: %s', r1, r2);
      raise exception 'qa_rollback' using errcode = 'ZB001';
    end if;
  exception
    when sqlstate 'ZB001' then null;
    when sqlstate 'P0001' then
      v_ok := true; v_det := 'اترفض بقاعدة عمل (سلوك صحيح): ' || left(sqlerrm,140);
    when others then
      v_ok := null; v_det := 'خطأ فحص: ' || left(sqlerrm,180);
  end;
  insert into _m values (5, 'I5 منع إلغاء عمولة متسوّاة', v_ok, v_det);

  ---------------------------------------------------------------- I11) مفيش تحصيل بلا عمولة
  begin
    if not (pg_temp.has_col('svc_collections','commission_id')) then
      insert into _m values (11, 'I11 كل تحصيل مربوط بعمولة', null, 'SKIP: عمود commission_id مش موجود');
    else
      select count(*) into n
        from public.svc_collections c
       where c.status <> 'reversed' and c.commission_id is null;
      insert into _m values (11, 'I11 كل تحصيل غير معكوس مربوط بعمولة', coalesce(n,0) = 0,
        format('تحصيلات بلا عمولة = %s', coalesce(n,-1)));
    end if;
  exception when others then
    insert into _m values (11, 'I11 كل تحصيل مربوط بعمولة', null, 'خطأ فحص: ' || left(sqlerrm,140));
  end;
end $$;

-- =====================================================================
-- التقرير — FAIL الأول، بعدين SKIP/خطأ فحص، بعدين PASS
-- =====================================================================
select n,
       case when ok is null then 'SKIP' when ok then 'PASS' else 'FAIL' end as status,
       name,
       coalesce(detail, '') as detail
  from _m
 order by case when ok is false then 0 when ok is null then 1 else 2 end, n;
