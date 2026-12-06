-- 055_chat_media_validation.sql
-- المواصفة 14.8 + 16.3: مرفقات المحادثات لازم bucket خاص + مسار <uid>/... + فحص وجود/حجم/نوع.
-- قرار المالك (6 ديسمبر 2026): نفس فحص 045 بالظبط، والتعديل جوه svc_conversation_send بنفس التوقيع والرجوع.
begin;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('svc-chat-media', 'svc-chat-media', false, 10485760,
        array['image/jpeg','image/png','image/webp'])
on conflict (id) do update
  set public = false,
      file_size_limit = 10485760,
      allowed_mime_types = array['image/jpeg','image/png','image/webp'];

create or replace function public.svc_chat_media_visible(p_name text)
returns boolean language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare parts text[]; cid uuid; pid uuid;
begin
  parts := string_to_array(coalesce(p_name,''), '/');
  if array_length(parts, 1) < 4 or parts[2] <> 'chat' then return false; end if;
  if parts[3] !~ '^[0-9a-fA-F-]{36}$' then return false; end if;
  cid := parts[3]::uuid;
  if public.svc_is_admin() then return true; end if;
  pid := public.svc_my_provider_id();
  return exists (select 1 from public.svc_conversations c
                  where c.id = cid and (c.resident_id = auth.uid() or (pid is not null and c.provider_id = pid)));
end $$;

drop policy if exists svc_chat_media_write on storage.objects;
create policy svc_chat_media_write on storage.objects for insert to authenticated
  with check (bucket_id = 'svc-chat-media'
              and (storage.foldername(name))[1] = (auth.uid())::text
              and (storage.foldername(name))[2] = 'chat');

drop policy if exists svc_chat_media_read on storage.objects;
create policy svc_chat_media_read on storage.objects for select to authenticated
  using (bucket_id = 'svc-chat-media' and public.svc_chat_media_visible(name));

drop policy if exists svc_chat_media_update on storage.objects;
create policy svc_chat_media_update on storage.objects for update to authenticated
  using (bucket_id = 'svc-chat-media' and owner = auth.uid())
  with check (bucket_id = 'svc-chat-media' and owner = auth.uid());

drop policy if exists svc_chat_media_delete on storage.objects;
create policy svc_chat_media_delete on storage.objects for delete to authenticated
  using (bucket_id = 'svc-chat-media' and owner = auth.uid());

create or replace function public.svc_conversation_send(p_conversation uuid, p_body text, p_media_path text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare c public.svc_conversations; pid uuid := public.svc_my_provider_id(); role text; mid uuid; chk jsonb; media text;
begin
  select * into c from public.svc_conversations where id = p_conversation;
  if c.id is null then raise exception 'المحادثة مش موجودة' using errcode = 'P0001'; end if;
  if c.resident_id = auth.uid() then role := 'resident';
  elsif pid is not null and c.provider_id = pid then role := 'provider';
  elsif public.svc_is_admin() then role := 'admin';
  else raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  if coalesce(trim(p_body),'') = '' and p_media_path is null then raise exception 'الرسالة فاضية' using errcode = 'P0001'; end if;

  if p_media_path is not null then
    if btrim(p_media_path) not like (auth.uid()::text || '/chat/' || c.id::text || '/%') then
      raise exception 'مسار مرفق الرسالة لازم يبدأ بـ<user-id>/chat/<conversation-id>/ — مثال: %/chat/%/1.jpg',
        auth.uid(), c.id using errcode = 'P0001';
    end if;
    chk := public.svc_storage_file_check('svc-chat-media', p_media_path, 10485760,
              array['image/jpeg','image/png','image/webp']);
    media := chk->>'path';
  end if;

  insert into svc_messages(order_id, conversation_id, sender_id, sender_role, body, kind, media_path)
  values (c.order_id, c.id, auth.uid(), role, coalesce(p_body,''),
          case when media is null then 'text' else 'photo' end, media)
  returning id into mid;
  update svc_conversations set last_message_at = now() where id = c.id;
  return jsonb_build_object('ok', true, 'message_id', mid);
end $$;

commit;
