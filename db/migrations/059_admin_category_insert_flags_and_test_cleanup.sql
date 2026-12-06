-- 059_admin_category_insert_flags_and_test_cleanup.sql
-- الغرض:
--   1) إصلاح مسار الإنشاء (insert) في svc_admin_category_save: بقى يحترم is_hidden و is_active
--      اللي جايين من الداشبورد، زي مسار التعديل (update) بالظبط.
--   2) دالة إدارية جديدة svc_admin_delete_test_row لحذف صفوف الاختبار (is_test = true) بس،
--      مع تسجيل في svc_audit، عشان الداشبورد ينضّف نفسه من غير SQL يدوي.
--
-- التوقيع والـoutput shape بتاع svc_admin_category_save زي ما هو (jsonb).
-- مفيش تغيير في أي توقيع موجود. الدالة الجديدة دالة جديدة بالكامل.
--
-- ملاحظات:
--   - الحذف محصور في is_test = true. أي صف حقيقي بيترفض برسالة واضحة.
--   - لو فيه أي بيانات حقيقية معلّقة (طلبات، شغل، مقدمين خدمة، أقسام غير اختبارية)
--     الحذف بيترفض كله — مفيش حذف جزئي.
--   - صور الأقسام/الخدمات بتتشال من storage.objects (الـbucket svc-catalog-images).
--     ده بيمنع الوصول للملف من الـAPI؛ الملف الخام في التخزين ممكن يفضل موجود
--     لحد ما يتشال من Storage API. الرقم بيرجع في الرد (storage_objects).

-- ============================================================
-- 1) svc_admin_category_save — نفس التوقيع، نفس الشكل
-- ============================================================
create or replace function public.svc_admin_category_save(p jsonb, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare c public.svc_categories; lbl text; st text; hid boolean; act boolean;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  lbl := lower(btrim(coalesce(p->>'status','')));

  if coalesce(p->>'id','') <> '' then
    select * into c from public.svc_categories where id = (p->>'id')::uuid;
    if c.id is null then raise exception 'القسم مش موجود' using errcode='P0001'; end if;
    st  := case when lbl in ('hidden','archived') then c.status else coalesce(p->>'status', c.status) end;
    hid := case when lbl = 'hidden'   then true
                when lbl = 'archived' then true
                else coalesce((p->>'is_hidden')::boolean, c.is_hidden) end;
    act := case when lbl = 'archived' then false
                else coalesce((p->>'is_active')::boolean, c.is_active) end;
    update public.svc_categories set
      name_ar = coalesce(p->>'name', name_ar),
      icon = coalesce(p->>'icon', icon),
      color = coalesce(p->>'color', color),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = act,
      status = st,
      description_ar = coalesce(p->>'description', description_ar),
      image_url = coalesce(p->>'image_url', image_url),
      is_hidden = hid,
      is_test = coalesce((p->>'is_test')::boolean, is_test),
      requires_verification = coalesce((p->>'requires_verification')::boolean, requires_verification),
      parent_id = case when p ? 'parent_id' then nullif(p->>'parent_id','')::uuid else parent_id end
     where id = (p->>'id')::uuid returning * into c;
  else
    st  := case when lbl in ('hidden','archived','') then 'coming_soon' else p->>'status' end;
    -- إصلاح 059: is_hidden / is_active من الطلب، والـstatus المخفي/المؤرشف بيفرض القيمة
    hid := case when lbl in ('hidden','archived') then true
                else coalesce((p->>'is_hidden')::boolean, false) end;
    act := case when lbl = 'archived' then false
                else coalesce((p->>'is_active')::boolean, true) end;
    insert into public.svc_categories(slug, name_ar, icon, color, sort, status, parent_id, description_ar,
                                     image_url, is_hidden, is_active, is_test)
    values (coalesce(p->>'slug','cat-'||substr(gen_random_uuid()::text,1,6)), p->>'name', p->>'icon', p->>'color',
            coalesce((p->>'sort')::int,100), st,
            nullif(p->>'parent_id','')::uuid, p->>'description', p->>'image_url', hid, act,
            coalesce((p->>'is_test')::boolean, false))
    returning * into c;
  end if;
  if c.id is null then raise exception 'القسم مش موجود' using errcode='P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'category_save','category',c.id::text,p);
  return to_jsonb(c);
end $function$;

-- ============================================================
-- 2) svc_admin_delete_test_row — دالة جديدة
-- ============================================================
create or replace function public.svc_admin_delete_test_row(
  p_kind text,
  p_id uuid,
  p_reason text default null
) returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  k text := lower(btrim(coalesce(p_kind, '')));
  before_row jsonb;
  cats uuid[] := '{}';
  svcs uuid[] := '{}';
  paths text[] := '{}';
  u text;
  n_bad int := 0;
  n_prov int := 0;
  n_orders int := 0;
  n_jobs int := 0;
  n_services int := 0;
  n_cats int := 0;
  n_storage int := 0;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_permission('catalog.write');

  if k not in ('category', 'service') then
    raise exception 'النوع لازم category أو service' using errcode = 'P0001';
  end if;
  if p_id is null then
    raise exception 'المعرّف مطلوب' using errcode = 'P0001';
  end if;

  if k = 'category' then
    select to_jsonb(c) into before_row from public.svc_categories c where c.id = p_id;
    if before_row is null then raise exception 'القسم مش موجود' using errcode = 'P0001'; end if;
    if coalesce((before_row->>'is_test')::boolean, false) is not true then
      raise exception 'مش مسموح: القسم ده مش صف اختبار (is_test = false)' using errcode = 'P0001';
    end if;

    with recursive t as (
      select id from public.svc_categories where id = p_id
      union all
      select c.id from public.svc_categories c join t on c.parent_id = t.id
    )
    select coalesce(array_agg(id), '{}') into cats from t;

    select count(*) into n_bad
      from public.svc_categories
     where id = any(cats) and coalesce(is_test, false) = false;
    if n_bad > 0 then
      raise exception 'مش مسموح: فيه % قسم جوه الشجرة مش صف اختبار', n_bad using errcode = 'P0001';
    end if;

    select count(*) into n_prov from public.svc_providers where category_id = any(cats);
    if n_prov > 0 then
      raise exception 'مش مسموح: % مقدم خدمة مربوطين بالقسم', n_prov using errcode = 'P0001';
    end if;

    select coalesce(array_agg(id), '{}') into svcs
      from public.svc_services where category_id = any(cats);

    select count(*) into n_orders
      from public.svc_orders
     where category_id = any(cats) or service_id = any(svcs);
    if n_orders > 0 then
      raise exception 'مش مسموح: فيه % طلب مربوط، امسح الطلبات الأول', n_orders using errcode = 'P0001';
    end if;

    for u in select image_url from public.svc_categories
              where id = any(cats) and coalesce(btrim(image_url), '') <> '' loop
      if position('/storage/v1/object/public/svc-catalog-images/' in u) > 0 then
        paths := paths || split_part(u, '/storage/v1/object/public/svc-catalog-images/', 2);
      elsif u not like 'http%' then
        paths := paths || ltrim(u, '/');
      end if;
    end loop;

    if array_length(paths, 1) > 0 then
      perform set_config('storage.allow_delete_query', 'true', true);
      delete from storage.objects
       where bucket_id = 'svc-catalog-images' and name = any(paths);
      get diagnostics n_storage = row_count;
    end if;

    delete from public.svc_services
     where id = any(svcs) and coalesce(is_test, false);
    get diagnostics n_services = row_count;

    delete from public.svc_categories where id = any(cats);
    get diagnostics n_cats = row_count;

    perform public.svc_audit_write('test_row_delete', 'category', p_id::text, before_row,
      jsonb_build_object('deleted_categories', n_cats,
                         'deleted_services', n_services,
                         'deleted_storage_objects', n_storage,
                         'storage_paths', to_jsonb(paths)),
      p_reason);

    return jsonb_build_object('ok', true, 'kind', 'category', 'id', p_id,
      'deleted', jsonb_build_object('categories', n_cats,
                                    'services', n_services,
                                    'storage_objects', n_storage));
  end if;

  -- service
  select to_jsonb(s) into before_row from public.svc_services s where s.id = p_id;
  if before_row is null then raise exception 'الخدمة مش موجودة' using errcode = 'P0001'; end if;
  if coalesce((before_row->>'is_test')::boolean, false) is not true then
    raise exception 'مش مسموح: الخدمة دي مش صف اختبار (is_test = false)' using errcode = 'P0001';
  end if;

  select count(*) into n_orders from public.svc_orders where service_id = p_id;
  if n_orders > 0 then
    raise exception 'مش مسموح: فيه % طلب مربوط بالخدمة', n_orders using errcode = 'P0001';
  end if;

  select count(*) into n_jobs from public.svc_jobs where service_id = p_id;
  if n_jobs > 0 then
    raise exception 'مش مسموح: فيه % شغل مربوط بالخدمة', n_jobs using errcode = 'P0001';
  end if;

  for u in select image_url from public.svc_services
            where id = p_id and coalesce(btrim(image_url), '') <> '' loop
    if position('/storage/v1/object/public/svc-catalog-images/' in u) > 0 then
      paths := paths || split_part(u, '/storage/v1/object/public/svc-catalog-images/', 2);
    elsif u not like 'http%' then
      paths := paths || ltrim(u, '/');
    end if;
  end loop;

  if array_length(paths, 1) > 0 then
    perform set_config('storage.allow_delete_query', 'true', true);
    delete from storage.objects
     where bucket_id = 'svc-catalog-images' and name = any(paths);
    get diagnostics n_storage = row_count;
  end if;

  delete from public.svc_services where id = p_id;
  get diagnostics n_services = row_count;

  perform public.svc_audit_write('test_row_delete', 'service', p_id::text, before_row,
    jsonb_build_object('deleted_services', n_services,
                       'deleted_storage_objects', n_storage,
                       'storage_paths', to_jsonb(paths)),
    p_reason);

  return jsonb_build_object('ok', true, 'kind', 'service', 'id', p_id,
    'deleted', jsonb_build_object('categories', 0,
                                  'services', n_services,
                                  'storage_objects', n_storage));
end $function$;

revoke all on function public.svc_admin_delete_test_row(text, uuid, text) from public;
grant execute on function public.svc_admin_delete_test_row(text, uuid, text) to authenticated;
