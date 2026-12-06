-- 057_storage_baseline_buckets.sql
-- نتيجة إعادة البناء من الصفر (6 ديسمبر 2026): 5 buckets و3 سياسات تخزين موجودة على الـlive
-- بس **مش موجودة في أي migration** — اتعملت يدوي على المشروع في أول التأسيس.
-- من غير الملف ده، أي بناء من الصفر بيطلع 3 buckets بدل 8 وناقص 3 سياسات.
-- الملف idempotent: على الـlive مش بيغيّر حاجة.
begin;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('svc-avatars',       'svc-avatars',       true,  5242880,  array['image/jpeg','image/png','image/webp']),
  ('svc-local-media',   'svc-local-media',   true,  10485760, array['image/jpeg','image/png','image/webp']),
  ('svc-order-photos',  'svc-order-photos',  false, 10485760, array['image/jpeg','image/png','image/webp','application/pdf']),
  ('svc-proofs',        'svc-proofs',        false, 10485760, array['image/jpeg','image/png','image/webp','application/pdf']),
  ('svc-provider-docs', 'svc-provider-docs', false, 10485760, array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists svc_storage_read on storage.objects;
create policy svc_storage_read on storage.objects for select to authenticated
  using (
    bucket_id = any (array['svc-avatars','svc-local-media'])
    or (bucket_id = any (array['svc-order-photos','svc-provider-docs','svc-proofs'])
        and (owner = auth.uid() or public.svc_is_admin()))
  );

drop policy if exists svc_storage_write on storage.objects;
create policy svc_storage_write on storage.objects for insert to authenticated
  with check (
    bucket_id = any (array['svc-avatars','svc-order-photos','svc-provider-docs','svc-proofs','svc-local-media'])
    and (storage.foldername(name))[1] = (auth.uid())::text
  );

drop policy if exists svc_storage_update on storage.objects;
create policy svc_storage_update on storage.objects for update to authenticated
  using (owner = auth.uid()
         and bucket_id = any (array['svc-avatars','svc-order-photos','svc-provider-docs','svc-proofs','svc-local-media']))
  with check (owner = auth.uid()
         and bucket_id = any (array['svc-avatars','svc-order-photos','svc-provider-docs','svc-proofs','svc-local-media']));

commit;
