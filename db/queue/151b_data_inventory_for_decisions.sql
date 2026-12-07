-- =====================================================================
-- 151b_data_inventory_for_decisions.sql   (بديل 151 — بعد خطأ 42702)
-- جرد للقراءة فقط. مفيش أي تعديل ومفيش أي حذف. بيرجّع جدول واحد.
-- مفيش أسماء ولا أرقام موبايل كاملة — آخر ٤ أرقام بس.
--
-- تصحيحين عن 151:
--   ١) كل متغيرات PL/pgSQL بادئتها v_ — الـalias اللي اسمه `s` كان بيتعارض
--      مع متغير بنفس الاسم (42702).
--   ٢) **كل قسم ملفوف بـexception لوحده**: لو قسم وقع، الباقي بيوصل.
--      في 151 قسم واحد وقع فألغى الجرد كله — وده كان غلط.
-- =====================================================================

create temp table if not exists _inv (item text, k text, v text) on commit drop;

do $$
declare
  v_dup   record;
  v_svc   record;
  v_fk    record;
  v_det   text;
  v_n     int;
  v_big   bigint;
begin
  ---------------------------------------------------------------- أرقام عامة
  begin
    insert into _inv values
      ('totals','خدمات',            (select count(*)::text from public.svc_services)),
      ('totals','خدمات مفعّلة',     (select count(*)::text from public.svc_services where is_active)),
      ('totals','أقسام',            (select count(*)::text from public.svc_categories)),
      ('totals','بروفايلات',        (select count(*)::text from public.svc_profiles)),
      ('totals','بروفايلات بلا مكان',(select count(*)::text from public.svc_profiles
                                       where governorate_id is null or area_id is null)),
      ('totals','طلبات',            (select count(*)::text from public.svc_orders));
  exception when others then
    insert into _inv values ('error','أرقام عامة', sqlerrm);
  end;

  ---------------------------------------------------------------- ١) الخدمات المكررة
  begin
    -- الأعمدة اللي بتشاور على svc_services (عشان نقيس أثر كل نسخة)
    create temp table if not exists _fk (tbl text, col text) on commit drop;
    insert into _fk
    select c.conrelid::regclass::text, a.attname
      from pg_constraint c
      join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
     where c.contype = 'f' and c.confrelid = 'public.svc_services'::regclass;

    insert into _inv values ('fk_tables','جداول بتشاور على الخدمات',
      (select coalesce(string_agg(tbl || '.' || col, ', '), 'مفيش') from _fk));

    for v_dup in
      select sv.name_ar as nm, count(*) as n
        from public.svc_services sv
       group by sv.name_ar
      having count(*) > 1
       order by count(*) desc, sv.name_ar
    loop
      v_det := '';
      for v_svc in
        select sv.id as sid, sv.is_active as act,
               coalesce(c.name_ar,'(بلا قسم)') as cat,
               coalesce(c.is_active, true) as cat_active
          from public.svc_services sv
          left join public.svc_categories c on c.id = sv.category_id
         where sv.name_ar = v_dup.nm
         order by c.name_ar
      loop
        v_det := v_det || format('%s%s [%s] %s',
                   v_svc.cat,
                   case when v_svc.cat_active then '' else ' (قسم مقفول)' end,
                   left(v_svc.sid::text, 8),
                   case when v_svc.act then 'مفعّلة' else 'مقفولة' end);

        for v_fk in select tbl, col from _fk loop
          begin
            execute format('select count(*) from %s where %I = $1', v_fk.tbl, v_fk.col)
              into v_n using v_svc.sid;
            if coalesce(v_n,0) > 0 then
              v_det := v_det || format(' · %s=%s', replace(v_fk.tbl, 'public.', ''), v_n);
            end if;
          exception when others then
            v_det := v_det || format(' · %s=(تعذّر العد)', replace(v_fk.tbl, 'public.', ''));
          end;
        end loop;

        v_det := v_det || '  ‖  ';
      end loop;

      insert into _inv values ('dup_service', v_dup.nm || ' (×' || v_dup.n || ')', v_det);
    end loop;

    if not exists (select 1 from _inv where item = 'dup_service') then
      insert into _inv values ('dup_service','النتيجة','مفيش أسماء خدمات مكررة');
    end if;
  exception when others then
    insert into _inv values ('error','الخدمات المكررة', sqlerrm);
  end;

  ---------------------------------------------------------------- ٢) بروفايلات بلا مكان
  begin
    for v_dup in
      select p.user_id as uid, p.role as rl, p.is_test as tst, p.created_at::date as d,
             right(regexp_replace(coalesce(p.phone,''), '\D', '', 'g'), 4) as l4,
             (p.governorate_id is null) as no_gov,
             (p.area_id is null) as no_area,
             (select count(*) from public.svc_orders o where o.resident_id = p.user_id) as ord,
             (select count(*) from public.svc_providers pr where pr.user_id = p.user_id) as prov
        from public.svc_profiles p
       where p.governorate_id is null or p.area_id is null
       order by p.created_at
    loop
      insert into _inv values (
        'profile_no_place',
        format('…%s · %s · %s', v_dup.l4, v_dup.rl, to_char(v_dup.d, 'YYYY-MM-DD')),
        format('ناقص: %s · طلبات=%s · مزوّد=%s · %s',
               case when v_dup.no_gov and v_dup.no_area then 'محافظة ومنطقة'
                    when v_dup.no_gov then 'محافظة'
                    else 'منطقة' end,
               v_dup.ord, v_dup.prov,
               case when v_dup.tst then 'صف اختبار' else 'حساب حقيقي' end));
    end loop;

    if not exists (select 1 from _inv where item = 'profile_no_place') then
      insert into _inv values ('profile_no_place','النتيجة','مفيش بروفايلات ناقصة مكان');
    end if;
  exception when others then
    insert into _inv values ('error','بروفايلات بلا مكان', sqlerrm);
  end;

  ---------------------------------------------------------------- ٣) إعدادات التواصل
  begin
    insert into _inv
    select 'contact', 'support_phone',
           case when coalesce(btrim(sv.support_phone), '') = '' then 'فاضي' else 'متسجل' end
      from public.svc_settings sv where sv.id = 1;
  exception when others then
    insert into _inv values ('error','support_phone', sqlerrm);
  end;

  begin
    insert into _inv
    select 'contact', 'contact_email',
           case when coalesce(btrim(sv.contact_email), '') = '' then 'فاضي' else 'متسجل' end
      from public.svc_settings sv where sv.id = 1;
  exception when others then
    insert into _inv values ('error','contact_email', sqlerrm);
  end;

  begin
    insert into _inv
    select 'contact', 'contact_whatsapp',
           case when coalesce(btrim(sv.contact_whatsapp), '') = '' then 'فاضي' else 'متسجل' end
      from public.svc_settings sv where sv.id = 1;
  exception when others then
    insert into _inv values ('error','contact_whatsapp', sqlerrm);
  end;

  begin
    insert into _inv
    select 'contact', 'contact_address',
           case when coalesce(btrim(sv.contact_address), '') = '' then 'فاضي' else 'متسجل' end
      from public.svc_settings sv where sv.id = 1;
  exception when others then
    insert into _inv values ('error','contact_address', sqlerrm);
  end;

  ---------------------------------------------------------------- ٤) الجغرافيا
  begin
    insert into _inv values
      ('geo','قرى بلا منطقة',   (select count(*)::text from public.svc_villages where area_id is null)),
      ('geo','مناطق بلا محافظة',(select count(*)::text from public.svc_areas where governorate_id is null));
  exception when others then
    insert into _inv values ('error','الجغرافيا', sqlerrm);
  end;

  ---------------------------------------------------------------- ٥) حجم جداول المراقبة
  begin
    select count(*) into v_big from public.svc_errors;
    insert into _inv values ('monitoring','صفوف svc_errors', v_big::text);
  exception when others then null;
  end;
end $$;

select item, k, v from _inv order by item, k;
