-- =====================================================================
-- 194_provider_detail_and_commission_dump.sql   —  قراءة فقط
--
-- بيجمّع اللي محتاجه عشان أكتب 195 بتعريفات كاملة:
--   (١) svc_provider_detail: التعريف الكامل + مفاتيح الرد + عينة استدعاء حقيقية
--   (٢) svc_job_settle + svc_wallet_charge_commission: التعريف الكامل
--   (٣) قيد svc_commissions.status الحقيقي (عشان أستخدم قيمة موجودة مش مخترعة)
--   (٤) كل دوال العمولة/التحصيل/العكس/الاسترجاع بتوقيعها
--   (٥) الشغلانات الملغية وعمولاتها بالـid والمبالغ
--
-- صفر كتابة · صفر DDL · التقرير آخر جملة.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- =====================================================================
-- (١) svc_provider_detail
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 10, '(١) provider_detail', 'التعريف الكامل', pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_provider_detail';

insert into _r (ord, sec, item, detail)
select 11, '(١) provider_detail', 'التوقيع',
       format('(%s) → %s · security definer=%s · volatile=%s',
              pg_get_function_identity_arguments(p.oid), pg_get_function_result(p.oid),
              p.prosecdef, p.provolatile)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname='svc_provider_detail';

do $$
declare
  v_p uuid;
  v_j jsonb;
  v_k text;
begin
  select p.id into v_p from public.svc_providers p order by p.id limit 1;
  if v_p is null then
    insert into _r values (12,'(١) provider_detail','عينة','مفيش مزوّدين');
    return;
  end if;

  begin
    v_j := public.svc_provider_detail(v_p);
    insert into _r values (12,'(١) provider_detail','عينة استدعاء · المزوّد ' || v_p::text,
      left(v_j::text, 3000));
    for v_k in select jsonb_object_keys(v_j) loop
      insert into _r values (13,'(١) provider_detail','مفتاح: ' || v_k,
        format('نوع=%s · قيمة=%s', jsonb_typeof(v_j->v_k), left(coalesce(v_j->>v_k,'null'), 120)));
    end loop;
  exception when others then
    insert into _r values (14,'(١) provider_detail','عينة استدعاء','تعذر: ' || sqlstate || ' · ' || sqlerrm);
  end;
end $$;

-- =====================================================================
-- (٢) دوال الفلوس
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 20, '(٢) دوال الفلوس', 'نص ' || p.proname,
       pg_get_functiondef(p.oid)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public'
   and p.proname in ('svc_job_settle','svc_wallet_charge_commission')
 order by p.proname;

insert into _r (ord, sec, item, detail)
select 21, '(٢) دوال الفلوس', 'التوقيع ' || p.proname,
       format('(%s) → %s · security definer=%s',
              pg_get_function_identity_arguments(p.oid), pg_get_function_result(p.oid), p.prosecdef)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname in ('svc_job_settle','svc_wallet_charge_commission');

-- =====================================================================
-- (٣) قيد الحالة الحقيقي
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 30, '(٣) القيد', 'svc_commissions.status',
       coalesce((select pg_get_constraintdef(con.oid) from pg_constraint con
                  where con.conrelid='public.svc_commissions'::regclass and con.contype='c'
                    and pg_get_constraintdef(con.oid) ilike '%status%' limit 1), 'مفيش قيد');

-- =====================================================================
-- (٤) كل دوال العمولة/التحصيل/العكس
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 40, '(٤) دوال العمولة', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
       format('→ %s · definer=%s · %s', pg_get_function_result(p.oid), p.prosecdef,
              case when p.prosrc ~* 'reverse' then 'بتذكر reverse'
                   when p.prosrc ~* 'refund' then 'بتذكر refund'
                   when p.prosrc ~* 'cancel' then 'بتذكر cancel'
                   else '' end)
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public'
   and (p.proname ilike '%commission%' or p.proname ilike '%collection%'
        or p.proname ilike '%reverse%' or p.proname ilike '%refund%'
        or p.proname ilike '%wallet%')
 order by p.proname;

-- =====================================================================
-- (٥) الشغلانات الملغية وعمولاتها
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 50, '(٥) الملغي', 'شغلانة ' || j.id::text,
       format('حالة=%s · is_test=%s · مزوّد=%s · محصّل=%s · عمولة=%s · حالة العمولة=%s · مبلغ=%s · مسوّى=%s · محصّل=%s',
              j.status, j.is_test, j.provider_id, j.collected_amount,
              coalesce(c.id::text,'(مفيش)'), coalesce(c.status,'—'),
              coalesce(c.amount::text,'—'), coalesce(c.settled_amount::text,'—'),
              coalesce(c.settled_at::text,'—'))
  from public.svc_jobs j
  left join public.svc_commissions c on c.job_id = j.id
 where j.status ilike '%cancel%'
 order by j.id;

insert into _r (ord, sec, item, detail)
select 51, '(٥) الملغي', 'تحصيلات مرتبطة بالعمولات دي',
       format('عمولة %s · تحصيل %s · حالة=%s · مبلغ=%s',
              c.id, col.id, col.status, col.amount)
  from public.svc_commissions c
  join public.svc_collections col on col.commission_id = c.id
  join public.svc_jobs j on j.id = c.job_id
 where j.status ilike '%cancel%'
 order by c.id, col.id;

insert into _r (ord, sec, item, detail)
select 52, '(٥) الملغي', 'إجمالي',
       format('شغلانات ملغية=%s · عمولات عليها=%s · مجموع المبالغ=%s',
              (select count(*) from public.svc_jobs where status ilike '%cancel%'),
              (select count(*) from public.svc_commissions c join public.svc_jobs j on j.id=c.job_id
                where j.status ilike '%cancel%'),
              (select coalesce(sum(c.amount),0) from public.svc_commissions c join public.svc_jobs j on j.id=c.job_id
                where j.status ilike '%cancel%'));

select sec, item, detail from _r order by ord, item;
