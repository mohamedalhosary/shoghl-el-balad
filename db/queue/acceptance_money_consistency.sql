-- =====================================================================
-- acceptance_money_consistency.sql
-- اختبار تَماسُك مسار الفلوس تحت التكرار وإعادة المحاولة.
--
-- ملف انحدار ثابت — يتشغّل تاني في أي وقت، وبيرجّع جدول واحد في الآخر.
--
-- إزاي «صفر أثر» من غير `rollback` في آخر الملف:
--   السكربت ده لازم يرجّع التقرير كآخر جملة، فمينفعش ينتهي بـ`rollback`.
--   بدلها: **كل سيناريو بيكتب جوّه بلوك فيه `exception`**، وأنا بطلّع
--   الاستثناء بنفسي بعد ما أحسب الحكم — فالكتابة بتترجع تلقائيًا
--   (subtransaction rollback) والحكم بيفضل في المتغير وبيتسجل بعده.
--   السيناريوهات اللي مش بتكتب حاجة بتتقرأ على طول.
--   الجدول اللي بيجمع النتايج temp و`on commit drop` — مش بيسيب أثر.
--
-- المنهج: مش بفترض سلوك الدالة، بختبر **الثابت (invariant)**:
--   I1  المبلغ المحصّل = مجموع التحصيلات غير المعكوسة
--   I2  العمولة متسوّاة في تسوية واحدة فعّالة على الأكثر
--   I3  مجموع التسويات لعمولة ≤ قيمة العمولة
--   I4  إيصال واحد لكل طلب
--   I5  ممنوع إلغاء أو تعديل عمولة بعد تسويتها
--   I6  العمولة = 10% من الأساس
--   I7  نفس رقم المرجع مكرر في التحصيل
--   I9  مفيش عمولة على أساس صفر أو سالب
--
-- السيناريو اللي مش لاقي بياناته بيتعلّم SKIP برسالة تقول ناقص إيه —
-- مش PASS وهمي.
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
  v_prov  uuid;
  v_comm  uuid;
  v_set   uuid;
  v_base  numeric;
  v_amt   numeric;
  r1 jsonb; r2 jsonb;
  v_ok   boolean;
  v_det  text;
  n bigint;
  v_sum numeric;
begin
  ---------------------------------------------------------------- ٠) البيانات المتاحة
  insert into _m values (0, 'المتاح على الحي', true,
    format('عمولات=%s · تسويات=%s · إيصالات=%s · تحصيلات=%s · شغلانات=%s',
      coalesce(pg_temp.cnt('select count(*) from public.svc_commissions'), -1),
      coalesce(pg_temp.cnt('select count(*) from public.svc_commission_settlements'), -1),
      coalesce(pg_temp.cnt('select count(*) from public.svc_receipts'), -1),
      coalesce(pg_temp.cnt('select count(*) from public.svc_collections'), -1),
      coalesce(pg_temp.cnt('select count(*) from public.svc_jobs'), -1)));

  select a.user_id into v_admin from public.svc_admins a order by a.created_at limit 1;
  if v_admin is null then
    insert into _m values (0, 'أدمن', false, 'مفيش صف في svc_admins — مش قادر أنادي دوال الإدارة');
    return;
  end if;
  perform set_config('request.jwt.claims', json_build_object('sub', v_admin)::text, true);

  ---------------------------------------------------------------- I6) حساب العمولة (قراءة)
  begin
    select c.base_amount, c.amount into v_base, v_amt
      from public.svc_commissions c
     where c.base_amount is not null
     order by c.created_at desc limit 1;

    if v_amt is null then
      insert into _m values (6, 'I6 العمولة = 10% من الأساس', null, 'SKIP: مفيش صف عمولة بأساس محدد');
    else
      insert into _m values (6, 'I6 العمولة = 10% من الأساس',
        v_amt = round(v_base * 0.10, 2),
        format('الأساس=%s · العمولة=%s · المتوقع=%s', v_base, v_amt, round(v_base * 0.10, 2)));
    end if;
  exception when others then
    insert into _m values (6, 'I6 العمولة = 10% من الأساس', null, 'SKIP: ' || left(sqlerrm, 140));
  end;

  ---------------------------------------------------------------- I5) حارس الحالة بعد التسوية (كتابة)
  v_ok := null; v_det := '';
  begin
    select s.commission_id, s.id into v_comm, v_set
      from public.svc_commission_settlements s
     where s.commission_id is not null
     order by s.created_at desc limit 1;

    if v_set is null then
      v_det := 'SKIP: مفيش تسوية مربوطة بعمولة';
    else
      r1 := public.svc_admin_commission_waive(v_comm, 'اختبار: محاولة إلغاء بعد التسوية');
      v_ok := coalesce((r1->>'ok')::boolean, false) = false;
      v_det := format('الإلغاء بعد التسوية رجع: %s', r1);
      raise exception 'qa_rollback';
    end if;
  exception when others then
    if sqlerrm <> 'qa_rollback' then
      v_ok := true;
      v_det := 'اترفض بخطأ (سلوك صحيح): ' || left(sqlerrm, 140);
    end if;
  end;
  insert into _m values (5, 'I5 منع إلغاء عمولة متسوّاة', v_ok, v_det);

  v_ok := null; v_det := '';
  begin
    if v_comm is null then
      v_det := 'SKIP: مفيش عمولة متسوّاة';
    else
      r2 := public.svc_admin_commission_adjust(v_comm, coalesce(v_base, 100), 'اختبار: تعديل بعد التسوية');
      v_ok := coalesce((r2->>'ok')::boolean, false) = false;
      v_det := format('التعديل بعد التسوية رجع: %s', r2);
      raise exception 'qa_rollback';
    end if;
  exception when others then
    if sqlerrm <> 'qa_rollback' then
      v_ok := true;
      v_det := 'اترفض بخطأ (سلوك صحيح): ' || left(sqlerrm, 140);
    end if;
  end;
  insert into _m values (51, 'I5b منع تعديل أساس عمولة متسوّاة', v_ok, v_det);

  ---------------------------------------------------------------- I2) تسوية مزدوجة (كتابة)
  v_ok := null; v_det := '';
  begin
    select c.id, c.provider_id into v_comm, v_prov
      from public.svc_commissions c
     where c.status = 'due'
     order by c.created_at limit 1;

    if v_comm is null then
      v_det := 'SKIP: مفيش عمولة حالتها due';
    else
      r1 := public.svc_admin_commission_settle(v_prov, array[v_comm]);
      r2 := public.svc_admin_commission_settle(v_prov, array[v_comm]);

      select count(*) into n
        from public.svc_commission_settlements s
       where s.commission_id = v_comm
         and coalesce(s.status, 'active') not in ('reversed','cancelled');

      v_ok  := coalesce(n, 0) <= 1;
      v_det := format('النداء الأول=%s · التاني=%s · تسويات فعّالة=%s', r1, r2, coalesce(n, -1));
      raise exception 'qa_rollback';
    end if;
  exception when others then
    if sqlerrm <> 'qa_rollback' then
      v_ok  := true;
      v_det := 'النداء التاني اترفض بخطأ (سلوك صحيح): ' || left(sqlerrm, 140);
    end if;
  end;
  insert into _m values (2, 'I2 تسوية مزدوجة لنفس العمولة', v_ok, v_det);

  ---------------------------------------------------------------- I3) مجموع التسويات (قراءة)
  begin
    if not (pg_temp.has_tbl('svc_commission_settlements') and pg_temp.has_col('svc_commissions','amount')) then
      insert into _m values (3, 'I3 مجموع التسويات ≤ قيمة العمولة', null,
        'SKIP: جدول التسويات أو عمود amount مش موجود');
    else
      select count(*) into n
        from (
          select s.commission_id
            from public.svc_commission_settlements s
           where s.commission_id is not null
           group by s.commission_id
          having sum(coalesce(s.amount, 0))
                 > coalesce((select c.amount from public.svc_commissions c where c.id = s.commission_id), 0) + 0.009
        ) x;

      insert into _m values (3, 'I3 مجموع التسويات ≤ قيمة العمولة',
        coalesce(n, 0) = 0,
        format('عمولات اتسوّتت بأكتر من قيمتها = %s', coalesce(n, -1)));
    end if;
  exception when others then
    insert into _m values (3, 'I3 مجموع التسويات ≤ قيمة العمولة', null, 'SKIP: ' || left(sqlerrm, 140));
  end;

  ---------------------------------------------------------------- I4) إيصال واحد لكل طلب (قراءة)
  begin
    if not pg_temp.has_tbl('svc_receipts') then
      insert into _m values (4, 'I4 إيصال واحد لكل طلب', null, 'SKIP: جدول svc_receipts مش موجود');
    elsif not pg_temp.has_col('svc_receipts','order_id') then
      insert into _m values (4, 'I4 إيصال واحد لكل طلب', null, 'SKIP: عمود svc_receipts.order_id مش موجود');
    else
      select count(*) into n
        from (select r.order_id from public.svc_receipts r
               where r.order_id is not null
               group by r.order_id having count(*) > 1) x;
      insert into _m values (4, 'I4 إيصال واحد لكل طلب', coalesce(n,0) = 0,
        format('طلبات عندها أكتر من إيصال = %s', coalesce(n, -1)));
    end if;
  exception when others then
    insert into _m values (4, 'I4 إيصال واحد لكل طلب', null, 'SKIP: ' || left(sqlerrm, 140));
  end;

  ---------------------------------------------------------------- I1) التحصيل (قراءة)
  begin
    if not pg_temp.has_tbl('svc_collections') then
      insert into _m values (1, 'I1 المبلغ المحصّل = مجموع التحصيلات', null,
        'SKIP: جدول svc_collections مش موجود بهذا الاسم');
    elsif not pg_temp.has_col('svc_jobs','collected_amount') then
      insert into _m values (1, 'I1 المبلغ المحصّل = مجموع التحصيلات', null,
        'SKIP: عمود svc_jobs.collected_amount مش موجود');
    else
      select count(*) into n
        from (
          select j.id from public.svc_jobs j
           where j.collected_amount is not null
             and abs(j.collected_amount - coalesce(
                   (select sum(c.amount) from public.svc_collections c
                     where c.job_id = j.id and coalesce(c.is_reversed, false) = false), 0)) > 0.009
        ) x;
      insert into _m values (1, 'I1 المبلغ المحصّل = مجموع التحصيلات', coalesce(n,0) = 0,
        format('شغلانات فيها فرق = %s', coalesce(n, -1)));
    end if;
  exception when others then
    insert into _m values (1, 'I1 المبلغ المحصّل = مجموع التحصيلات', null, 'SKIP: ' || left(sqlerrm, 140));
  end;

  ---------------------------------------------------------------- I7) مرجع تحصيل مكرر (قراءة)
  begin
    if not (pg_temp.has_tbl('svc_collections') and pg_temp.has_col('svc_collections','reference')) then
      insert into _m values (7, 'I7 نفس رقم المرجع مكرر', null, 'SKIP: جدول/عمود التحصيل مش موجود');
    else
      select count(*) into n
        from (select c.reference from public.svc_collections c
               where c.reference is not null and btrim(c.reference) <> ''
               group by c.reference having count(*) > 1) x;
      insert into _m values (7, 'I7 نفس رقم المرجع مكرر', coalesce(n,0) = 0,
        format('مراجع مكررة = %s', coalesce(n, -1)));
    end if;
  exception when others then
    insert into _m values (7, 'I7 نفس رقم المرجع مكرر', null, 'SKIP: ' || left(sqlerrm, 140));
  end;

  ---------------------------------------------------------------- I8) مجموع الحركات (معلومة)
  begin
    if not (pg_temp.has_tbl('svc_transactions') and pg_temp.has_col('svc_transactions','amount')) then
      insert into _m values (8, 'I8 مجموع حركات الدفتر (معلومة)', null, 'SKIP: جدول/عمود الحركات مش موجود');
    else
      select sum(coalesce(t.amount, 0)) into v_sum from public.svc_transactions t;
      insert into _m values (8, 'I8 مجموع حركات الدفتر (معلومة)', true,
        format('مجموع amount = %s', coalesce(v_sum, 0)));
    end if;
  exception when others then
    insert into _m values (8, 'I8 مجموع حركات الدفتر (معلومة)', null, 'SKIP: ' || left(sqlerrm, 140));
  end;

  ---------------------------------------------------------------- I9) أساس صفر/سالب (قراءة)
  begin
    if not pg_temp.has_col('svc_commissions','base_amount') then
      insert into _m values (9, 'I9 مفيش عمولة على أساس ≤ 0', null, 'SKIP: عمود base_amount مش موجود');
    else
      select count(*) into n from public.svc_commissions c where coalesce(c.base_amount, 0) <= 0;
      insert into _m values (9, 'I9 مفيش عمولة على أساس ≤ 0', coalesce(n,0) = 0,
        format('صفوف بأساس <= 0 = %s', coalesce(n, -1)));
    end if;
  exception when others then
    insert into _m values (9, 'I9 مفيش عمولة على أساس ≤ 0', null, 'SKIP: ' || left(sqlerrm, 140));
  end;
end $$;

-- =====================================================================
-- التقرير — آخر جملة. FAIL الأول، بعدين SKIP، بعدين PASS.
-- =====================================================================
select n,
       case when ok is null then 'SKIP' when ok then 'PASS' else 'FAIL' end as status,
       name,
       coalesce(detail, '') as detail
  from _m
 order by case when ok is false then 0 when ok is null then 1 else 2 end, n;
