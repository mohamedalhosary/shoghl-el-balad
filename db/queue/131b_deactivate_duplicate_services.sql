-- 131b_deactivate_duplicate_services.sql
-- قرار محمد: في كل زوج خدمات بنفس الاسم، نسيب الأول بالـid نشط ونعطّل الباقي (is_active=false).
-- مفيش تسمية ولا دمج، ومفيش حذف. كل تعطيل بيتسجل في svc_audit.
-- كله في ترانزاكشن واحد، والجدول في الآخر.

begin;

create temp table if not exists _r131b (ord int, item text, decision text, result text, detail text);
delete from _r131b;

-- ٠) فحص الأعمدة
do $$
begin
  if not exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_services' and column_name='is_active') then
    raise exception '131b: svc_services.is_active مش موجود — التنفيذ متوقف';
  end if;
  if not exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_services' and column_name='name_ar') then
    raise exception '131b: svc_services.name_ar مش موجود — التنفيذ متوقف';
  end if;
  insert into _r131b values (10,'٠) فحص','—','PASS','svc_services فيها name_ar و is_active');
end $$;

-- ١) التعطيل
do $$
declare r record; v_keep uuid; v_off uuid; i int; n_off int := 0; n_names int := 0;
        v_orders int; v_prov int; v_keep_cat text; v_off_cat text; v_detail text;
begin
  for r in
    select s.name_ar as nm, array_agg(s.id order by s.id) as ids
      from public.svc_services s
     where s.is_active
     group by s.name_ar
    having count(*) > 1
     order by s.name_ar
  loop
    v_keep := r.ids[1];
    select c.name_ar into v_keep_cat from public.svc_services s join public.svc_categories c on c.id = s.category_id where s.id = v_keep;
    n_names := n_names + 1;
    v_detail := 'سايب ' || v_keep::text || ' [' || coalesce(v_keep_cat,'?') || ']';
    for i in 2 .. array_length(r.ids, 1) loop
      v_off := r.ids[i];
      select c.name_ar into v_off_cat from public.svc_services s join public.svc_categories c on c.id = s.category_id where s.id = v_off;
      select count(*) into v_orders from public.svc_orders o where o.service_id = v_off;
      select count(*) into v_prov from public.svc_provider_services ps where ps.service_id = v_off;
      if v_orders > 0 then
        raise exception '131b: الخدمة % عليها % طلب — مش هتتعطّل، محتاج قرار', v_off, v_orders;
      end if;
      update public.svc_services set is_active = false where id = v_off and is_active;
      perform public.svc_audit_write('service_dedupe_deactivate','service', v_off::text,
        jsonb_build_object('is_active', true, 'name_ar', r.nm, 'category', v_off_cat),
        jsonb_build_object('is_active', false, 'kept_service', v_keep),
        'تعطيل تكرار اسم «' || r.nm || '» — النسخة النشطة ' || v_keep::text);
      v_detail := v_detail || ' · عطّلت ' || v_off::text || ' [' || coalesce(v_off_cat,'?')
                  || ' · طلبات ' || v_orders || ' · مزوّدين ' || v_prov || ']';
      n_off := n_off + 1;
    end loop;
    insert into _r131b values (20 + n_names, 'زوج: «' || r.nm || '»', 'عطّل التاني', 'PASS', v_detail);
  end loop;
  insert into _r131b values (60,'أ) النتيجة','—','PASS',
    'أسماء مكرّرة اتلمست: ' || n_names || ' · خدمات اتعطّلت: ' || n_off);
end $$;

-- ٢) التحقق: مفيش اسم مكرّر نشط
do $$
declare n int;
begin
  select count(*) into n from (
    select name_ar from public.svc_services where is_active group by name_ar having count(*) > 1
  ) z;
  if n <> 0 then
    insert into _r131b values (70,'ب) تحقق: مفيش تكرار نشط','—','FAIL','لسه فيه ' || n || ' اسم مكرّر نشط');
  else
    insert into _r131b values (70,'ب) تحقق: مفيش تكرار نشط','—','PASS','مفيش أي اسم خدمة مكرّر بين الخدمات النشطة');
  end if;
end $$;

-- ٣) التحقق: عدد الخدمات النشطة قبل/بعد + مفيش طلب اتأثر
do $$
declare n_active int; n_off_total int; n_bad int;
begin
  select count(*) into n_active from public.svc_services where is_active;
  select count(*) into n_off_total from public.svc_services where not is_active;
  select count(*) into n_bad from public.svc_orders o
    join public.svc_services s on s.id = o.service_id where not s.is_active;
  insert into _r131b values (80,'ج) الخدمات','—',
    case when n_bad = 0 then 'PASS' else 'FAIL' end,
    'نشط ' || n_active || ' · معطّل ' || n_off_total || ' · طلبات على خدمة معطّلة ' || n_bad);
end $$;

commit;

select item as "البند", decision as "القرار", result as "النتيجة", detail as "التفصيل"
  from _r131b order by ord;
