-- =====================================================================
-- 155_money_schema_discovery.sql
-- قراءة فقط — بيطلّع أسماء الأعمدة الحقيقية لجداول الفلوس من الـlive،
-- عشان النسخة المصححة من acceptance_money_consistency تتبني على أسماء
-- مؤكدة مش على ذاكرة.
--
-- سبب الملف: تشغيل السكربت الأول طلّع 3 SKIPs سببها أسماء أعمدة غلط
-- (`svc_collections.is_reversed` · `svc_commission_settlements.commission_id`)
-- وI6 فشل لأن المقارنة كانت بـ10% ثابتة بدل القاعدة السارية وقت الإنشاء.
--
-- بيرجّع جدول واحد في الآخر. مفيش أي تعديل.
-- =====================================================================

create temp table if not exists _d (item text, k text, v text) on commit drop;

do $$
declare
  r record;
  v_txt text;
begin
  ---------------------------------------------------------------- ١) أعمدة جداول الفلوس
  for r in
    select t.nm
      from unnest(array[
        'svc_commissions','svc_commission_settlements','svc_commission_settlement_items',
        'svc_collections','svc_receipts','svc_jobs','svc_transactions','svc_payouts',
        'svc_commission_adjustments','svc_refunds'
      ]) as t(nm)
  loop
    if to_regclass('public.' || r.nm) is null then
      insert into _d values ('columns', r.nm, 'الجدول مش موجود بهذا الاسم');
    else
      select string_agg(column_name || ':' || data_type
                        || case when is_nullable = 'NO' then '!' else '' end
                        || case when column_default is not null then '=' else '' end,
                        ', ' order by ordinal_position)
        into v_txt
        from information_schema.columns
       where table_schema = 'public' and table_name = r.nm;
      insert into _d values ('columns', r.nm, coalesce(v_txt, '(مفيش أعمدة)'));
    end if;
  end loop;

  ---------------------------------------------------------------- ٢) العلاقات بين الجداول
  for r in
    select c.conname,
           c.conrelid::regclass::text as child,
           a.attname as child_col,
           c.confrelid::regclass::text as parent
      from pg_constraint c
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
     where c.contype = 'f'
       and (c.conrelid::regclass::text ~ 'commission|collection|receipt|transaction|payout|job'
            or c.confrelid::regclass::text ~ 'commission|collection|receipt|transaction|payout|job')
     order by 2, 3
  loop
    insert into _d values ('fk', r.child || '.' || r.child_col, '→ ' || r.parent);
  end loop;

  ---------------------------------------------------------------- ٣) جدول قواعد العمولة
  for r in
    select c.relname
      from pg_class c join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'public' and c.relkind = 'r'
       and (c.relname ~ 'commission.*(rule|rate|setting)' or c.relname ~ '(rule|rate).*commission')
     order by c.relname
  loop
    insert into _d values ('rule_table', r.relname, 'موجود');
    select string_agg(column_name || ':' || data_type, ', ' order by ordinal_position)
      into v_txt
      from information_schema.columns
     where table_schema = 'public' and table_name = r.relname;
    insert into _d values ('rule_table_columns', r.relname, coalesce(v_txt,''));
    begin
      execute format('select string_agg(to_jsonb(x)::text, E''\n'' order by 1) from (select * from public.%I order by 1 desc limit 8) x', r.relname)
        into v_txt;
      insert into _d values ('rule_rows', r.relname, coalesce(v_txt,'(فاضي)'));
    exception when others then
      insert into _d values ('rule_rows', r.relname, 'تعذّرت القراءة: ' || left(sqlerrm, 100));
    end;
  end loop;

  ---------------------------------------------------------------- ٤) قيم الحالة في العمولات
  begin
    select string_agg(status || '=' || n::text, ', ' order by status) into v_txt
      from (select status, count(*) n from public.svc_commissions group by 1) x;
    insert into _d values ('commission_status','التوزيع', coalesce(v_txt,''));
  exception when others then
    insert into _d values ('commission_status','التوزيع','تعذّرت: ' || left(sqlerrm,100));
  end;

  ---------------------------------------------------------------- ٥) شكل صفوف التسويات
  begin
    select string_agg(to_jsonb(x)::text, E'\n' ) into v_txt
      from (select * from public.svc_commission_settlements order by 1 desc limit 2) x;
    insert into _d values ('sample','svc_commission_settlements', coalesce(v_txt,'(فاضي)'));
  exception when others then
    insert into _d values ('sample','svc_commission_settlements','تعذّرت: ' || left(sqlerrm,100));
  end;

  ---------------------------------------------------------------- ٦) شكل صفوف التحصيلات
  begin
    select string_agg(to_jsonb(x)::text, E'\n') into v_txt
      from (select * from public.svc_collections order by 1 desc limit 2) x;
    insert into _d values ('sample','svc_collections', coalesce(v_txt,'(فاضي)'));
  exception when others then
    insert into _d values ('sample','svc_collections','تعذّرت: ' || left(sqlerrm,100));
  end;

  ---------------------------------------------------------------- ٧) قواعد العمولة الفعلية على العمولات
  begin
    select string_agg(to_jsonb(x)::text, E'\n') into v_txt
      from (select * from public.svc_commissions order by created_at desc limit 5) x;
    insert into _d values ('sample','svc_commissions (آخر 5)', coalesce(v_txt,'(فاضي)'));
  exception when others then
    insert into _d values ('sample','svc_commissions','تعذّرت: ' || left(sqlerrm,100));
  end;
end $$;

select item, k, v from _d order by item, k;
