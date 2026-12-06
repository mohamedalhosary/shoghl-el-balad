-- 044_storage_delete_and_portfolio_check.sql
-- قرارات المالك (6 ديسمبر 2026، 13:58):
--   ١) صور شغل المزوّد في svc-local-media بمسار <uid>/portfolio/<file> مع فحص وجود/نوع/حجم.
--   ٢) سياسة DELETE لصاحب الملف على الـ5 buckets بتاعة المستخدمين.
-- البنية بس — مفيش رفع ملفات ولا لمس لداتا حقيقية.
begin;

-- ============ ١) سياسة الحذف لصاحب الملف ============
drop policy if exists svc_storage_delete on storage.objects;
create policy svc_storage_delete on storage.objects
  for delete to authenticated
  using (
    owner = auth.uid()
    and bucket_id in ('svc-avatars','svc-order-photos','svc-proofs','svc-provider-docs','svc-local-media')
  );

-- ============ ٢) فحص ملف مرفوع (مشترك) ============
-- بيتأكد إن الملف موجود فعلاً في الـbucket، ونوعه ضمن المسموح، وحجمه في الحد.
-- بيرجّع jsonb فيه المسار والحجم والنوع، وبيرمي رسالة عربية واضحة لو فشل.
create or replace function public.svc_storage_file_check(
  p_bucket text, p_path text, p_max_bytes bigint, p_mimes text[])
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public','pg_temp'
as $$
declare p text := btrim(coalesce(p_path,'')); o storage.objects; mt text; sz bigint;
begin
  if p = '' then raise exception 'مسار الملف فاضي' using errcode = 'P0001'; end if;
  if p like '%..%' then raise exception 'مسار غير صالح' using errcode = 'P0001'; end if;
  p := ltrim(p, '/');
  if p not like (auth.uid()::text || '/%') then
    raise exception 'مسار الملف لازم يبدأ بـ<user-id>/ — مثال: %/portfolio/img1.webp', auth.uid()
      using errcode = 'P0001';
  end if;

  select * into o from storage.objects where bucket_id = p_bucket and name = p;
  if o.id is null then
    raise exception 'الملف % مش مرفوع في % — ارفع الملف الأول وبعدين اربطه', p, p_bucket
      using errcode = 'P0001';
  end if;

  mt := lower(coalesce(o.metadata->>'mimetype', o.metadata->>'contentType', ''));
  if p_mimes is not null and array_length(p_mimes,1) > 0 and mt <> all (p_mimes) then
    raise exception 'نوع الملف غير مسموح (%) — المسموح: %', coalesce(nullif(mt,''),'غير معروف'), array_to_string(p_mimes, ', ')
      using errcode = 'P0001';
  end if;

  sz := coalesce((o.metadata->>'size')::bigint, 0);
  if p_max_bytes is not null and sz > p_max_bytes then
    raise exception 'حجم الملف أكبر من الحد (% بايت)', p_max_bytes using errcode = 'P0001';
  end if;

  return jsonb_build_object('ok', true, 'bucket', p_bucket, 'path', p, 'size', sz, 'mimetype', mt);
end $$;

-- ============ ٣) صور شغل المزوّد (دالة جديدة، مفيش تغيير في القديمة) ============
create or replace function public.svc_provider_portfolio_attach(p_path text, p_caption text)
returns jsonb
language plpgsql
security definer
set search_path to 'public','pg_temp'
as $$
declare pid uuid := public.svc_my_provider_id(); p text := btrim(coalesce(p_path,'')); n int; rid uuid; chk jsonb;
begin
  if pid is null then raise exception 'مفيش ملف مزوّد' using errcode = 'P0001'; end if;
  if p not like (auth.uid()::text || '/portfolio/%') then
    raise exception 'مسار صورة الشغل لازم يبدأ بـ<user-id>/portfolio/ — مثال: %/portfolio/work1.webp', auth.uid()
      using errcode = 'P0001';
  end if;

  chk := public.svc_storage_file_check('svc-local-media', p, 10485760,
            array['image/jpeg','image/png','image/webp']);

  select count(*) into n from public.svc_provider_portfolio where provider_id = pid;
  if n >= 12 then raise exception 'أقصى عدد صور شغل 12 صورة — امسح واحدة الأول' using errcode = 'P0001'; end if;

  insert into public.svc_provider_portfolio(provider_id, file_path, caption)
  values (pid, p, nullif(btrim(coalesce(p_caption,'')), ''))
  returning id into rid;

  return jsonb_build_object('ok', true, 'id', rid, 'path', p, 'count', n + 1, 'check', chk);
end $$;

-- ============ ٤) الصلاحيات ============
revoke all on function public.svc_storage_file_check(text,text,bigint,text[]) from public;
revoke all on function public.svc_provider_portfolio_attach(text,text) from public;
grant execute on function public.svc_provider_portfolio_attach(text,text) to authenticated;

commit;
