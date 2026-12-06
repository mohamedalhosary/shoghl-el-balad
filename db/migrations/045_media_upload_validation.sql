-- 045_media_upload_validation.sql
-- قرارات المالك (6 ديسمبر 2026، 14:00):
--   ١) svc_order_media_add و svc_provider_portfolio_add يتأكدوا إن الملف مرفوع فعلاً — نفس التوقيع والرجوع.
--   ٢) svc-order-photos يسمح PDF بحد 10 ميجا، و p_kind='doc' يعدّي.
-- البنية بس — مفيش رفع ملفات.
begin;

update storage.buckets
   set file_size_limit = 10485760,
       allowed_mime_types = array['image/jpeg','image/png','image/webp','application/pdf']
 where id = 'svc-order-photos';

create or replace function public.svc_order_media_add(
  p_order uuid, p_path text, p_mime text default null, p_bytes bigint default null, p_kind text default 'photo')
returns jsonb
language plpgsql
security definer
set search_path to 'public','pg_temp'
as $$
declare o svc_orders; n int; rid uuid; maxn int := 6; chk jsonb; mt text[]; lim bigint; sz bigint;
begin
  select * into o from svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> auth.uid() then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if p_kind not in ('photo','video','doc') then raise exception 'نوع ميديا غير معروف' using errcode = 'P0001'; end if;
  if p_kind = 'video' then
    raise exception 'رفع الفيديو مش متاح حاليًا — صور ومستندات PDF بس' using errcode = 'P0001';
  end if;

  if p_kind = 'doc' then
    mt := array['application/pdf']; lim := 10485760;
  else
    mt := array['image/jpeg','image/png','image/webp']; lim := 8388608;
  end if;

  chk := public.svc_storage_file_check('svc-order-photos', p_path, lim, mt);
  sz := (chk->>'size')::bigint;
  if p_bytes is not null and p_bytes <> sz then
    raise exception 'حجم الملف المسجّل (%) مش مطابق للمرفوع (%)', p_bytes, sz using errcode = 'P0001';
  end if;

  select count(*) into n from svc_order_media where order_id = o.id and kind = p_kind;
  if n >= maxn then raise exception 'أقصى عدد ملفات % لكل طلب', maxn using errcode = 'P0001'; end if;

  insert into svc_order_media(order_id, uploader_id, file_path, mime_type, byte_size, kind)
  values (o.id, auth.uid(), chk->>'path', coalesce(nullif(btrim(coalesce(p_mime,'')),''), chk->>'mimetype'), sz, p_kind)
  returning id into rid;

  update svc_orders set photos = coalesce(photos,'[]'::jsonb) || to_jsonb(chk->>'path'), updated_at = now() where id = o.id;
  return jsonb_build_object('ok', true, 'id', rid, 'count', n + 1);
end $$;

create or replace function public.svc_provider_portfolio_add(p_path text, p_caption text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public','pg_temp'
as $$
declare pid uuid := public.svc_my_provider_id(); rid uuid; chk jsonb; n int;
begin
  if pid is null then raise exception 'مفيش ملف مزوّد' using errcode = 'P0001'; end if;
  if btrim(coalesce(p_path,'')) not like (auth.uid()::text || '/portfolio/%') then
    raise exception 'مسار صورة الشغل لازم يبدأ بـ<user-id>/portfolio/ — مثال: %/portfolio/work1.webp', auth.uid()
      using errcode = 'P0001';
  end if;

  chk := public.svc_storage_file_check('svc-local-media', p_path, 10485760,
            array['image/jpeg','image/png','image/webp']);

  select count(*) into n from public.svc_provider_portfolio where provider_id = pid;
  if n >= 12 then raise exception 'أقصى عدد صور شغل 12 صورة — امسح واحدة الأول' using errcode = 'P0001'; end if;

  insert into svc_provider_portfolio(provider_id, file_path, caption)
  values (pid, chk->>'path', nullif(btrim(coalesce(p_caption,'')), ''))
  returning id into rid;

  return jsonb_build_object('ok', true, 'id', rid);
end $$;

commit;
