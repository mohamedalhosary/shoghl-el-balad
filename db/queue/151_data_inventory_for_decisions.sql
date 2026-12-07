-- =====================================================================
-- 151_data_inventory_for_decisions.sql
-- جرد للقراءة فقط — عشان قرارات البيانات الخمسة تتاخد على أرقام مش على إحساس.
-- مفيش أي تعديل ومفيش أي حذف. بيرجّع جدول واحد في الآخر.
-- مفيش أسماء ولا أرقام موبايل كاملة — آخر ٤ أرقام بس.
-- =====================================================================

create temp table if not exists _inv (item text, k text, v text) on commit drop;

-- جداول وأعمدة بتشاور على svc_services (عشان نقيس أثر كل خدمة مكررة)
create temp table if not exists _fk (tbl text, col text) on commit drop;
insert into _fk
select c.conrelid::regclass::text, a.attname
  from pg_constraint c
  join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
 where c.contype = 'f' and c.confrelid = 'public.svc_services'::regclass;

do $$
declare
  r        record;
  s        record;
  f        record;
  v_det    text;
  v_n      int;
begin
  ---------------------------------------------------------------- أرقام عامة
  insert into _inv values
    ('totals','خدمات',          (select count(*)::text from public.svc_services)),
    ('totals','خدمات مفعّلة',   (select count(*)::text from public.svc_services where is_active)),
    ('totals','أقسام',          (select count(*)::text from public.svc_categories)),
    ('totals','أقسام مفعّلة',   (select count(*)::text from public.svc_categories where is_active)),
    ('totals','بروفايلات',      (select count(*)::text from public.svc_profiles)),
    ('totals','بروفايلات بلا مكان', (select count(*)::text from public.svc_profiles
                                      where governorate_id is null or area_id is null)),
    ('totals','طلبات',          (select count(*)::text from public.svc_orders));

  ---------------------------------------------------------------- ١) الخدمات المكررة
  for r in
    select sv.name_ar, count(*) as n
      from public.svc_services sv
     group by sv.name_ar
    having count(*) > 1
     order by count(*) desc, sv.name_ar
  loop
    v_det := '';
    for s in
      select sv.id, sv.is_active, coalesce(c.name_ar,'(بلا قسم)') as cat, coalesce(c.is_active,true) as cat_active
        from public.svc_services sv
        left join public.svc_categories c on c.id = sv.category_id
       where sv.name_ar = r.name_ar
       order by c.name_ar
    loop
      v_det := v_det || format('%s%s [%s] %s',
                 s.cat,
                 case when s.cat_active then '' else ' (قسم مقفول)' end,
                 left(s.id::text, 8),
                 case when s.is_active then 'مفعّلة' else 'مقفولة' end);

      -- أثر الخدمة: كام صف بيشاور عليها في كل جدول
      for f in select tbl, col from _fk loop
        begin
          execute format('select count(*) from %s where %I = $1', f.tbl, f.col) into v_n using s.id;
          if v_n > 0 then
            v_det := v_det || format(' · %s=%s', replace(f.tbl,'public.',''), v_n);
          end if;
        exception when others then null;
        end;
      end loop;

      v_det := v_det || '  ‖  ';
    end loop;

    insert into _inv values ('dup_service', r.name_ar || ' (×' || r.n || ')', v_det);
  end loop;

  ---------------------------------------------------------------- ٢) بروفايلات بلا مكان
  for r in
    select p.user_id, p.role, p.is_test, p.created_at::date as d,
           right(regexp_replace(coalesce(p.phone,''), '\D', '', 'g'), 4) as last4,
           (p.governorate_id is null) as no_gov,
           (p.area_id is null) as no_area,
           (select count(*) from public.svc_orders o where o.resident_id = p.user_id) as orders,
           (select count(*) from public.svc_providers pr where pr.user_id = p.user_id) as as_provider
      from public.svc_profiles p
     where p.governorate_id is null or p.area_id is null
     order by p.created_at
  loop
    insert into _inv values (
      'profile_no_place',
      format('…%s · %s · %s', r.last4, r.role, to_char(r.d, 'YYYY-MM-DD')),
      format('ناقص: %s%s · طلبات=%s · مزوّد=%s · %s',
             case when r.no_gov then 'محافظة' else '' end,
             case when r.no_area then case when r.no_gov then ' + منطقة' else 'منطقة' end else '' end,
             r.orders, r.as_provider,
             case when r.is_test then 'صف اختبار' else 'حساب حقيقي' end));
  end loop;

  ---------------------------------------------------------------- ٣) إعدادات التواصل
  if to_regclass('public.svc_settings') is not null then
    insert into _inv
    select 'contact', col,
           case when coalesce((select to_jsonb(s)->>col from public.svc_settings s where s.id = 1), '') = ''
                then 'فاضي' else 'متسجل' end
      from unnest(array['support_phone','contact_email','contact_whatsapp','contact_address']) col
     where exists (select 1 from information_schema.columns
                    where table_schema='public' and table_name='svc_settings' and column_name=col);
  end if;

  ---------------------------------------------------------------- ٤) مناطق/قرى بلا أب
  insert into _inv values
    ('geo','قرى بلا منطقة', (select count(*)::text from public.svc_villages where area_id is null)),
    ('geo','مناطق بلا محافظة', (select count(*)::text from public.svc_areas where governorate_id is null)),
    ('geo','مناطق مفتوحة', (select count(*)::text from public.svc_areas where coalesce(is_open,false)));
end $$;

select item, k, v from _inv order by item, k;
