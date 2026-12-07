-- =====================================================================
-- 197_cancelled_commission_fix2.sql
--
--   (١) تصحيح القاعدة: أي عمولة على شغلانة cancelled لازم تكون refunded —
--       مش الـcollected بس. عكس التحصيل بيرجّع العمولة pending، والملف ده
--       بيغطي كل الحالات (pending · collected · invoiced · partially_settled ·
--       settled) ما عدا waived (يعني مفيش عمولة أصلًا) و refunded (خلاص).
--   (٢) العمولة ذات الـid المولّد يدويًا aaaaaaaa-0000-4000-8000-000000000001:
--       إثبات إنها داتا تجريبية وحذفها هي وكل اللي بيتعلّق بيها، مع بوابة
--       is_test بتمنع أي حذف لو طلع فيها حاجة حقيقية.
--   (٣) دليل قبل/بعد.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- (١) قبل — كل العمولات على الشغلانات الملغية
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 10, '(١) قبل', c.id::text || ' · ' || coalesce(c.amount,0)::text,
       'status=' || coalesce(c.status,'(null)') ||
       ' · job=' || c.job_id::text ||
       ' · provider=' || coalesce(c.provider_id::text,'—')
  from public.svc_commissions c
  join public.svc_jobs j on j.id = c.job_id
 where j.status = 'cancelled'
 order by c.status, c.id;

insert into _r (ord, sec, item, detail)
select 11, '(١) قبل', 'توزيع الحالات',
       coalesce((select string_agg(coalesce(st,'(null)') || '=' || n, ' · ' order by n desc)
                   from (select c.status st, count(*) n
                           from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
                          where j.status='cancelled' group by c.status) z), '—');

-- ---------------------------------------------------------------------
-- (٢) تصحيح: كل حالة على شغلانة ملغية → refunded
-- ---------------------------------------------------------------------
do $$
declare
  v_admin  uuid;
  v_settbl text;
  r        record;
  v_sett   uuid;
  v_out    text;
  v_old    text;
  v_new    text;
  v_n      int := 0;
  v_fail   int := 0;
begin
  select a.user_id into v_admin from public.svc_admins a order by a.created_at limit 1;
  if v_admin is not null then
    perform set_config('request.jwt.claims', json_build_object('sub', v_admin::text)::text, true);
  end if;

  -- اسم جدول التسويات من الكتالوج، مش بالافتراض
  select c.table_name into v_settbl
    from information_schema.columns c
   where c.table_schema = 'public' and c.column_name = 'commission_id'
     and c.table_name ilike '%settlement%'
   order by c.table_name limit 1;

  for r in
    select c.id, c.status, c.amount, c.job_id
      from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
     where j.status = 'cancelled'
       and coalesce(c.status,'') not in ('waived','refunded')
     order by c.id
  loop
    v_old := coalesce(r.status,'(null)');
    v_out := '';
    v_sett := null;
    begin
      -- العمولة المتسوّية: نعكس التسوية بالمسار المعتمد الأول
      if v_old = 'settled' and v_settbl is not null then
        execute format('select s.id from public.%I s where s.commission_id = $1 order by 1 desc limit 1', v_settbl)
          into v_sett using r.id;
        if v_sett is not null then
          perform public.svc_admin_commission_settlement_reverse(v_sett, 'عمولة على شغلانة ملغية');
        end if;
      end if;

      update public.svc_commissions set status = 'refunded' where id = r.id;
      select c.status into v_new from public.svc_commissions c where c.id = r.id;
      v_n := v_n + 1;
      v_out := format('%s → %s%s', v_old, coalesce(v_new,'?'),
                      case when v_sett is not null then ' · تسوية ' || v_sett::text || ' اتعكست' else '' end);
    exception when others then
      v_fail := v_fail + 1;
      v_out := format('FAIL من %s: %s · %s', v_old, sqlstate, sqlerrm);
    end;
    insert into _r values (20,'(٢) تصحيح','عمولة ' || r.id::text || ' · ' || coalesce(r.amount,0)::text, v_out);
  end loop;

  insert into _r values (25,'(٢) تصحيح','ملخص',
    format('اتصلّح %s · فشل %s · جدول التسويات=%s', v_n, v_fail, coalesce(v_settbl,'مش لاقيه')));
end $$;

-- ---------------------------------------------------------------------
-- (٣) العمولة ذات الـid المولّد يدويًا — إثبات ثم حذف
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 30, '(٣) الـid اليدوي', 'العمولة نفسها',
       'id=' || c.id::text ||
       ' · status=' || coalesce(c.status,'(null)') ||
       ' · amount=' || coalesce(c.amount,0)::text ||
       ' · job=' || c.job_id::text ||
       ' · provider=' || coalesce(c.provider_id::text,'—') ||
       ' · is_test=' || coalesce(to_jsonb(c)->>'is_test','(مفيش عمود)')
  from public.svc_commissions c
 where c.id = 'aaaaaaaa-0000-4000-8000-000000000001';

insert into _r (ord, sec, item, detail)
select 31, '(٣) الـid اليدوي', 'الشغلانة والمزوّد',
       'job_is_test=' || coalesce(to_jsonb(j)->>'is_test','(مفيش)') ||
       ' · job_status=' || coalesce(j.status,'—') ||
       ' · order=' || coalesce(j.order_id::text,'—') ||
       ' · provider_is_test=' || coalesce((select to_jsonb(p)->>'is_test' from public.svc_providers p where p.id = j.provider_id),'—')
  from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
 where c.id = 'aaaaaaaa-0000-4000-8000-000000000001';

insert into _r (ord, sec, item, detail)
select 32, '(٣) الـid اليدوي', 'أي ids مولّدة يدويًا تانية',
       coalesce((select string_agg(c.id::text, ' · ' order by c.id)
                   from public.svc_commissions c
                  where c.id::text like 'aaaaaaaa-%'), 'مفيش');

do $$
declare
  v_id    uuid := 'aaaaaaaa-0000-4000-8000-000000000001';
  v_test  boolean;
  v_job   uuid;
  r       record;
  v_del   int;
  v_total int := 0;
begin
  select (to_jsonb(c)->>'is_test')::boolean, c.job_id into v_test, v_job
    from public.svc_commissions c where c.id = v_id;
  if v_job is null then
    insert into _r values (40,'(٣) حذف','النتيجة','العمولة مش موجودة أصلًا — مفيش حاجة تتحذف');
  else

  -- البوابة: لازم العمولة والشغلانة والمزوّد كلهم is_test
  if v_test is not true
     or coalesce((select (to_jsonb(j)->>'is_test')::boolean from public.svc_jobs j where j.id = v_job), false) is not true
     or coalesce((select (to_jsonb(p)->>'is_test')::boolean from public.svc_providers p
                   where p.id = (select c.provider_id from public.svc_commissions c where c.id = v_id)), false) is not true
  then
    insert into _r values (40,'(٣) حذف','مترفض',
      'FAIL — فيه حاجة منها is_test=false، مفيش أي حذف اتنفّذ. محتاج قرارك.');
  else

  -- (أ) كل جدول فيه عمود commission_id — نشيل اللي بيشاور على العمولة
  for r in
    select c.table_name, c.column_name
      from information_schema.columns c
     where c.table_schema = 'public'
       and c.column_name = 'commission_id'
       and c.table_name <> 'svc_commissions'
     order by c.table_name
  loop
    begin
      execute format('delete from public.%I where %I = $1', r.table_name, r.column_name) using v_id;
      get diagnostics v_del = row_count;
      if v_del > 0 then
        v_total := v_total + v_del;
        insert into _r values (41,'(٣) حذف','تبعيات · ' || r.table_name, format('اتشال %s صف', v_del));
      end if;
    exception when others then
      insert into _r values (41,'(٣) حذف','تبعيات · ' || r.table_name || ' FAIL', sqlstate || ' · ' || sqlerrm);
    end;
  end loop;

  -- (ب) حركات العمولة على نفس الشغلانة
  begin
    delete from public.svc_transactions t
     where t.kind = 'commission' and t.job_id = v_job;
    get diagnostics v_del = row_count;
    insert into _r values (42,'(٣) حذف','حركات العمولة',
      case when v_del = 0 then 'مفيش حركات' else format('اتشال %s حركة', v_del) end);
  exception when others then
    insert into _r values (42,'(٣) حذف','حركات العمولة FAIL', sqlstate || ' · ' || sqlerrm);
  end;

  -- (ج) العمولة نفسها
  begin
    delete from public.svc_commissions where id = v_id;
    get diagnostics v_del = row_count;
    insert into _r values (43,'(٣) حذف','العمولة',
      case when v_del = 1 then 'اتشالت' else 'FAIL — عدد المحذوف ' || v_del end);
  exception when others then
    insert into _r values (43,'(٣) حذف','العمولة FAIL', sqlstate || ' · ' || sqlerrm);
  end;

  insert into _r values (44,'(٣) حذف','إجمالي الصفوف التابعة اللي اتشالت', v_total::text);
  end if;
  end if;
end $$;

insert into _r (ord, sec, item, detail)
select 45, '(٣) حذف', 'تأكيد',
       case when count(*) = 0 then 'PASS — العمولة مش موجودة'
            else 'FAIL — لسه موجودة' end
  from public.svc_commissions where id = 'aaaaaaaa-0000-4000-8000-000000000001';

-- ---------------------------------------------------------------------
-- (٤) بعد
-- ---------------------------------------------------------------------
insert into _r (ord, sec, item, detail)
select 50, '(٤) بعد', 'توزيع الحالات على الشغلانات الملغية',
       coalesce((select string_agg(coalesce(st,'(null)') || '=' || n, ' · ' order by n desc)
                   from (select c.status st, count(*) n
                           from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
                          where j.status='cancelled' group by c.status) z), '—');

insert into _r (ord, sec, item, detail)
select 51, '(٤) بعد', 'الحكم',
       case when exists (select 1 from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
                          where j.status='cancelled' and coalesce(c.status,'') not in ('refunded','waived'))
            then 'FAIL — لسه فيه عمولة على شغلانة ملغية بحالة مش refunded/waived'
            else 'PASS — كل العمولات على الشغلانات الملغية refunded أو waived' end;

insert into _r (ord, sec, item, detail)
select 52, '(٤) بعد', 'كل عمولة على شغلانة ملغية',
       'id=' || c.id::text || ' · ' || coalesce(c.amount,0)::text || ' · ' || coalesce(c.status,'(null)') ||
       ' · is_test=' || coalesce(to_jsonb(c)->>'is_test','—')
  from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
 where j.status = 'cancelled'
 order by c.id;

select sec, item, detail from _r order by ord, item;
