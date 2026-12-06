-- 043_catalog_images.sql
-- فجوة 13.4: رفع أيقونات وصور الأقسام والخدمات من اللوحة.
-- الملف ده بيبني البنية بس: bucket عام للصور + سياسات وصول + دوال إدارية محمية.
-- مفيش أي رفع ملفات هنا ومفيش أي لمس لداتا حقيقية.
begin;

-- ============ 1) الـbucket ============
-- قراءة عامة (الكتالوج في الموبايل محتاج يعرض الصور من غير تسجيل دخول).
-- الكتابة للأدمن بس عبر السياسات تحت. الحد 2 ميجا وأنواع صور فقط (مفيش SVG: خطر XSS).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('svc-catalog-images', 'svc-catalog-images', true, 2097152,
        array['image/jpeg','image/png','image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- ============ 2) سياسات الـbucket ============
drop policy if exists svc_catalog_images_read   on storage.objects;
drop policy if exists svc_catalog_images_insert on storage.objects;
drop policy if exists svc_catalog_images_update on storage.objects;
drop policy if exists svc_catalog_images_delete on storage.objects;

create policy svc_catalog_images_read on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'svc-catalog-images');

create policy svc_catalog_images_insert on storage.objects
  for insert to authenticated
  with check (bucket_id = 'svc-catalog-images' and public.svc_is_admin());

create policy svc_catalog_images_update on storage.objects
  for update to authenticated
  using (bucket_id = 'svc-catalog-images' and public.svc_is_admin())
  with check (bucket_id = 'svc-catalog-images' and public.svc_is_admin());

create policy svc_catalog_images_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'svc-catalog-images' and public.svc_is_admin());

-- ============ 3) التحقق المشترك ============
create or replace function public.svc_catalog_image_check(p_value text)
returns text
language plpgsql
stable
security definer
set search_path to 'public','pg_temp'
as $$
declare v text := btrim(coalesce(p_value,'')); p text; o storage.objects; ext text; arr text[];
begin
  if v = '' then raise exception 'المسار فاضي' using errcode = 'P0001'; end if;
  if length(v) > 500 then raise exception 'المسار طويل جدًا (أقصى 500 حرف)' using errcode = 'P0001'; end if;

  if v like 'http%' then
    if position('/storage/v1/object/public/svc-catalog-images/' in v) = 0 then
      raise exception 'الرابط مش تابع لـsvc-catalog-images' using errcode = 'P0001';
    end if;
    p := split_part(v, '/storage/v1/object/public/svc-catalog-images/', 2);
  else
    p := v;
  end if;

  p := ltrim(p, '/');
  if p = '' or p like '%..%' then raise exception 'مسار غير صالح' using errcode = 'P0001'; end if;
  arr := string_to_array(p, '.');
  ext := lower(arr[array_length(arr,1)]);
  if ext not in ('jpg','jpeg','png','webp') then
    raise exception 'امتداد غير مسموح (jpg, png, webp بس)' using errcode = 'P0001';
  end if;

  select * into o from storage.objects where bucket_id = 'svc-catalog-images' and name = p;
  if o.id is null then
    raise exception 'الملف % مش موجود في الـbucket — ارفع الصورة الأول وبعدين اربطها', p using errcode = 'P0001';
  end if;
  if coalesce(o.metadata->>'size','0')::bigint > 2097152 then
    raise exception 'حجم الصورة أكبر من 2 ميجا' using errcode = 'P0001';
  end if;
  return p;
end $$;

-- ============ 4) دوال اللوحة ============
create or replace function public.svc_admin_category_media_set(p_category uuid, p_kind text, p_value text, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path to 'public','pg_temp'
as $$
declare c public.svc_categories; before jsonb;
begin
  perform public.svc_require_permission('catalog.write');
  if p_kind not in ('icon','image') then raise exception 'النوع لازم icon أو image' using errcode='P0001'; end if;
  select * into c from public.svc_categories where id = p_category for update;
  if c.id is null then raise exception 'القسم مش موجود' using errcode='P0001'; end if;
  before := jsonb_build_object('icon', c.icon, 'image_url', c.image_url);

  if p_kind = 'image' then
    perform public.svc_catalog_image_check(p_value);
    update public.svc_categories set image_url = btrim(p_value) where id = c.id;
  else
    if coalesce(btrim(p_value),'') = '' then raise exception 'الأيقونة فاضية' using errcode='P0001'; end if;
    if p_value like 'http%' or position('/' in p_value) > 0 then
      perform public.svc_catalog_image_check(p_value);
    end if;
    update public.svc_categories set icon = btrim(p_value) where id = c.id;
  end if;

  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_audit_write('category_media_set', 'category', c.id::text, before,
    jsonb_build_object('kind', p_kind, 'value', btrim(p_value)), p_reason);
  return jsonb_build_object('ok', true, 'id', c.id, 'kind', p_kind, 'value', btrim(p_value));
end $$;

create or replace function public.svc_admin_service_media_set(p_service uuid, p_kind text, p_value text, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path to 'public','pg_temp'
as $$
declare s public.svc_services; before jsonb;
begin
  perform public.svc_require_permission('catalog.write');
  if p_kind not in ('icon','image') then raise exception 'النوع لازم icon أو image' using errcode='P0001'; end if;
  select * into s from public.svc_services where id = p_service for update;
  if s.id is null then raise exception 'الخدمة مش موجودة' using errcode='P0001'; end if;
  before := jsonb_build_object('icon', s.icon, 'image_url', s.image_url);

  if p_kind = 'image' then
    perform public.svc_catalog_image_check(p_value);
    update public.svc_services set image_url = btrim(p_value) where id = s.id;
  else
    if coalesce(btrim(p_value),'') = '' then raise exception 'الأيقونة فاضية' using errcode='P0001'; end if;
    if p_value like 'http%' or position('/' in p_value) > 0 then
      perform public.svc_catalog_image_check(p_value);
    end if;
    update public.svc_services set icon = btrim(p_value) where id = s.id;
  end if;

  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_audit_write('service_media_set', 'service', s.id::text, before,
    jsonb_build_object('kind', p_kind, 'value', btrim(p_value)), p_reason);
  return jsonb_build_object('ok', true, 'id', s.id, 'kind', p_kind, 'value', btrim(p_value));
end $$;

create or replace function public.svc_catalog_image_policy()
returns jsonb
language sql
stable
security definer
set search_path to 'public','pg_temp'
as $$
  select jsonb_build_object(
    'bucket', 'svc-catalog-images',
    'public_read', true,
    'max_bytes', 2097152,
    'allowed_mime', jsonb_build_array('image/jpeg','image/png','image/webp'),
    'path_examples', jsonb_build_array('categories/<slug>-<ts>.webp','services/<slug>-<ts>.webp'),
    'public_url_pattern', '<PROJECT_URL>/storage/v1/object/public/svc-catalog-images/<path>',
    'upload_requires_admin', true
  );
$$;

-- ============ 5) الصلاحيات ============
revoke all on function public.svc_catalog_image_check(text) from public;
revoke all on function public.svc_admin_category_media_set(uuid,text,text,text) from public;
revoke all on function public.svc_admin_service_media_set(uuid,text,text,text) from public;
grant execute on function public.svc_admin_category_media_set(uuid,text,text,text) to authenticated;
grant execute on function public.svc_admin_service_media_set(uuid,text,text,text) to authenticated;
grant execute on function public.svc_catalog_image_policy() to anon, authenticated;

commit;
