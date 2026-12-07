-- =====================================================================
-- 197b_delete_manual_commission_fixed.sql
--
--   تصحيح بوابة الحذف في 197: svc_commissions مالهاش عمود is_test،
--   والشرط عليها كان بيطلع NULL فبيرفض دايمًا.
--
--   البوابة الجديدة: نتحقق من الأعمدة اللي موجودة فعلًا.
--   - job.is_test و provider.is_test: لو موجودين لازم يكونوا true.
--   - commission.is_test: بيتفحص بس لو العمود موجود.
--   - لو مفيش أي عمود is_test في الشغلانة ولا المزوّد → رفض (مش هنحذف
--     من غير أساس).
--   - أي عمود موجود وقيمته false → رفض.
--
--   الحذف: كل جدول فيه عمود commission_id، وبعده حركات العمولة،
--   وبعده العمولة نفسها. كل خطوة في exception لوحدها.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

do $$
declare
  v_id       uuid := 'aaaaaaaa-0000-4000-8000-000000000001';
  v_row      public.svc_commissions;
  v_job      uuid;
  v_prov     uuid;
  v_has_c    boolean;
  v_has_j    boolean;
  v_has_p    boolean;
  v_c_test   boolean;
  v_j_test   boolean;
  v_p_test   boolean;
  v_any      boolean := false;
  v_ok       boolean := true;
  r          record;
  v_del      int;
  v_total    int := 0;
begin
  select * into v_row from public.svc_commissions where id = v_id;
  if v_row.id is null then
    insert into _r values (10,'(٠) حالة','العمولة',
      'مش موجودة — يا إما اتشالت خلاص يا إما الـid مختلف. مفيش أي حذف اتنفّذ.');
  else
    v_job  := v_row.job_id;
    v_prov := v_row.provider_id;

    v_has_c := (to_jsonb(v_row) ? 'is_test');
    v_c_test := (to_jsonb(v_row)->>'is_test')::boolean;

    v_has_j := exists (select 1 from public.svc_jobs j where j.id = v_job and to_jsonb(j) ? 'is_test');
    if v_has_j then
      select (to_jsonb(j)->>'is_test')::boolean into v_j_test from public.svc_jobs j where j.id = v_job;
    end if;

    v_has_p := exists (select 1 from public.svc_providers p where p.id = v_prov and to_jsonb(p) ? 'is_test');
    if v_has_p then
      select (to_jsonb(p)->>'is_test')::boolean into v_p_test from public.svc_providers p where p.id = v_prov;
    end if;

    insert into _r values (11,'(٠) الأدلة','أعمدة is_test الموجودة',
      format('commission=%s (قيمة=%s) · job=%s (قيمة=%s) · provider=%s (قيمة=%s)',
             v_has_c, coalesce(v_c_test::text,'NULL'),
             v_has_j, coalesce(v_j_test::text,'NULL'),
             v_has_p, coalesce(v_p_test::text,'NULL')));

    insert into _r values (12,'(٠) الأدلة','الصف',
      'id=' || v_row.id::text || ' · status=' || coalesce(v_row.status,'—') ||
      ' · amount=' || coalesce(v_row.amount,0)::text ||
      ' · job=' || coalesce(v_job::text,'—') || ' · provider=' || coalesce(v_prov::text,'—'));

    -- البوابة
    if v_has_j then v_any := true; if v_j_test is not true then v_ok := false; end if; end if;
    if v_has_p then v_any := true; if v_p_test is not true then v_ok := false; end if; end if;
    if v_has_c then v_any := true; if v_c_test is not true then v_ok := false; end if; end if;

    if not v_any then
      insert into _r values (13,'(٠) البوابة','مترفض',
        'FAIL — مفيش أي عمود is_test في العمولة ولا الشغلانة ولا المزوّد، فمش قادر أثبت إنها داتا تجريبية. مفيش حذف.');
    elsif not v_ok then
      insert into _r values (13,'(٠) البوابة','مترفض',
        'FAIL — فيه عمود is_test موجود وقيمته مش true. مفيش أي حذف اتنفّذ. محتاج قرارك.');
    else
      insert into _r values (13,'(٠) البوابة','PASS','كل الأعمدة الموجودة قيمتها true — الحذف مسموح');

      -- (أ) التبعيات: أي جدول فيه عمود commission_id
      for r in
        select c.table_name, c.column_name
          from information_schema.columns c
         where c.table_schema = 'public' and c.column_name = 'commission_id'
           and c.table_name <> 'svc_commissions'
         order by c.table_name
      loop
        begin
          execute format('delete from public.%I where %I = $1', r.table_name, r.column_name) using v_id;
          get diagnostics v_del = row_count;
          if v_del > 0 then
            v_total := v_total + v_del;
            insert into _r values (20,'(١) حذف','تبعيات · ' || r.table_name, format('اتشال %s صف', v_del));
          end if;
        exception when others then
          insert into _r values (20,'(١) حذف','تبعيات · ' || r.table_name || ' FAIL', sqlstate || ' · ' || sqlerrm);
        end;
      end loop;

      -- (ب) حركات العمولة على نفس الشغلانة
      if v_job is not null then
        begin
          delete from public.svc_transactions t where t.kind = 'commission' and t.job_id = v_job;
          get diagnostics v_del = row_count;
          insert into _r values (21,'(١) حذف','حركات العمولة',
            case when v_del = 0 then 'مفيش حركات' else format('اتشال %s حركة', v_del) end);
        exception when others then
          insert into _r values (21,'(١) حذف','حركات العمولة FAIL', sqlstate || ' · ' || sqlerrm);
        end;
      end if;

      -- (ج) العمولة
      begin
        delete from public.svc_commissions where id = v_id;
        get diagnostics v_del = row_count;
        insert into _r values (22,'(١) حذف','العمولة',
          case when v_del = 1 then 'اتشالت' else 'FAIL — عدد المحذوف ' || v_del end);
      exception when others then
        insert into _r values (22,'(١) حذف','العمولة FAIL', sqlstate || ' · ' || sqlerrm);
      end;

      insert into _r values (23,'(١) حذف','إجمالي الصفوف التابعة', v_total::text);
    end if;
  end if;
end $$;

insert into _r (ord, sec, item, detail)
select 30, '(٢) تأكيد', 'العمولة',
       case when count(*) = 0 then 'PASS — مش موجودة' else 'FAIL — لسه موجودة' end
  from public.svc_commissions where id = 'aaaaaaaa-0000-4000-8000-000000000001';

insert into _r (ord, sec, item, detail)
select 31, '(٢) تأكيد', 'أي ids يدوية تانية', coalesce(string_agg(id::text, ' · ' order by id), 'مفيش')
  from public.svc_commissions where id::text like 'aaaaaaaa-%';

insert into _r (ord, sec, item, detail)
select 32, '(٢) تأكيد', 'عمولات الشغلانات الملغية',
       'id=' || c.id::text || ' · ' || coalesce(c.amount,0)::text || ' · ' || coalesce(c.status,'—')
  from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
 where j.status = 'cancelled'
 order by c.id;

select sec, item, detail from _r order by ord, item;
