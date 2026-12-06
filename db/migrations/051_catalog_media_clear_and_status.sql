-- 051_catalog_media_clear_and_status.sql
-- طلب وكيل اللوحة (6 ديسمبر 2026) بعد قرار المالك:
--   ١) مسار واضح لإزالة صورة/أيقونة مربوطة — دالتين جديدتين _media_clear (مفيش تغيير في الدوال القديمة).
--   ٢) svc_admin_category_save يقبل status = hidden / archived بدل ما يرفضهم بالـcheck constraint،
--      بترجمة للحقول الموجودة: hidden → is_hidden=true، archived → is_hidden=true و is_active=false.
--      القيمة النهائية للحالة تفضل من (active, coming_soon) — مفيش حالة جديدة في القيد.
-- إضافة بس — مفيش توقيع ولا شكل رجوع اتغير.
begin;

create or replace function public.svc_admin_category_media_clear(
  p_category uuid, p_kind text, p_reason text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare c public.svc_categories; before jsonb; prev text;
begin
  perform public.svc_require_permission('catalog.write');
  if p_kind not in ('icon','image') then raise exception 'النوع لازم icon أو image' using errcode='P0001'; end if;
  select * into c from public.svc_categories where id = p_category for update;
  if c.id is null then raise exception 'القسم مش موجود' using errcode='P0001'; end if;
  before := jsonb_build_object('icon', c.icon, 'image_url', c.image_url);

  if p_kind = 'image' then
    prev := c.image_url;
    update public.svc_categories set image_url = null where id = c.id;
  else
    prev := c.icon;
    update public.svc_categories set icon = null where id = c.id;
  end if;

  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_audit_write('category_media_clear', 'category', c.id::text, before,
    jsonb_build_object('kind', p_kind, 'cleared', prev), p_reason);
  return jsonb_build_object('ok', true, 'id', c.id, 'kind', p_kind, 'cleared', prev);
end $$;

create or replace function public.svc_admin_service_media_clear(
  p_service uuid, p_kind text, p_reason text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare s public.svc_services; before jsonb; prev text;
begin
  perform public.svc_require_permission('catalog.write');
  if p_kind not in ('icon','image') then raise exception 'النوع لازم icon أو image' using errcode='P0001'; end if;
  select * into s from public.svc_services where id = p_service for update;
  if s.id is null then raise exception 'الخدمة مش موجودة' using errcode='P0001'; end if;
  before := jsonb_build_object('icon', s.icon, 'image_url', s.image_url);

  if p_kind = 'image' then
    prev := s.image_url;
    update public.svc_services set image_url = null where id = s.id;
  else
    prev := s.icon;
    update public.svc_services set icon = null where id = s.id;
  end if;

  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_audit_write('service_media_clear', 'service', s.id::text, before,
    jsonb_build_object('kind', p_kind, 'cleared', prev), p_reason);
  return jsonb_build_object('ok', true, 'id', s.id, 'kind', p_kind, 'cleared', prev);
end $$;

create or replace function public.svc_admin_category_save(p jsonb, p_reason text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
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
      requires_verification = coalesce((p->>'requires_verification')::boolean, requires_verification),
      parent_id = case when p ? 'parent_id' then nullif(p->>'parent_id','')::uuid else parent_id end
     where id = (p->>'id')::uuid returning * into c;
  else
    st  := case when lbl in ('hidden','archived','') then 'coming_soon' else p->>'status' end;
    hid := lbl in ('hidden','archived');
    act := lbl <> 'archived';
    insert into public.svc_categories(slug, name_ar, icon, color, sort, status, parent_id, description_ar,
                                     image_url, is_hidden, is_active)
    values (coalesce(p->>'slug','cat-'||substr(gen_random_uuid()::text,1,6)), p->>'name', p->>'icon', p->>'color',
            coalesce((p->>'sort')::int,100), st,
            nullif(p->>'parent_id','')::uuid, p->>'description', p->>'image_url', hid, act)
    returning * into c;
  end if;
  if c.id is null then raise exception 'القسم مش موجود' using errcode='P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'category_save','category',c.id::text,p);
  return to_jsonb(c);
end $$;

commit;
