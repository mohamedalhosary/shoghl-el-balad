-- 054_report_attachments.sql
-- المواصفة 14.7 (complaint_attachments): دليل مع البلاغ/الشكوى.
-- قرار المالك (6 ديسمبر 2026): نوع/حجم/عدد واضح، مسار <uid>/...، والملف لازم يكون مرفوع فعلاً.
-- إضافة بس — مفيش أي دالة موجودة اتغير توقيعها أو رجوعها.
begin;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('svc-report-attachments', 'svc-report-attachments', false, 10485760,
        array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict (id) do update
  set public = false,
      file_size_limit = 10485760,
      allowed_mime_types = array['image/jpeg','image/png','image/webp','application/pdf'];

-- جدول المرفقات
create table if not exists public.svc_report_attachments (
  id uuid primary key default gen_random_uuid(),
  report_id uuid not null references public.svc_reports(id) on delete cascade,
  uploader_id uuid not null,
  file_path text not null,
  mime_type text,
  byte_size bigint,
  created_at timestamptz not null default now()
);
create index if not exists svc_report_attachments_report_idx on public.svc_report_attachments(report_id, created_at);

-- هل المستخدم الحالي شايف البلاغ؟
create or replace function public.svc_report_visible(p_report uuid)
returns boolean language sql stable security definer set search_path to 'public','pg_temp' as $$
  select exists (select 1 from public.svc_reports r
                  where r.id = p_report and (r.reporter_id = auth.uid() or public.svc_is_admin()));
$$;

-- هل المسار في الـstorage تابع لبلاغ المستخدم الحالي (أو أدمن)؟
create or replace function public.svc_report_path_visible(p_name text)
returns boolean language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare parts text[]; rid uuid;
begin
  parts := string_to_array(coalesce(p_name,''), '/');
  if array_length(parts, 1) < 4 or parts[2] <> 'reports' then return false; end if;
  if parts[3] !~ '^[0-9a-fA-F-]{36}$' then return false; end if;
  rid := parts[3]::uuid;
  return public.svc_report_visible(rid);
end $$;

alter table public.svc_report_attachments enable row level security;
drop policy if exists svc_report_attachments_read on public.svc_report_attachments;
create policy svc_report_attachments_read on public.svc_report_attachments
  for select to authenticated using (public.svc_report_visible(report_id));

revoke all on public.svc_report_attachments from anon, authenticated;
grant select on public.svc_report_attachments to authenticated;

-- سياسات التخزين للـbucket الجديد
drop policy if exists svc_report_attach_write on storage.objects;
create policy svc_report_attach_write on storage.objects for insert to authenticated
  with check (bucket_id = 'svc-report-attachments'
              and (storage.foldername(name))[1] = (auth.uid())::text
              and (storage.foldername(name))[2] = 'reports');

drop policy if exists svc_report_attach_read on storage.objects;
create policy svc_report_attach_read on storage.objects for select to authenticated
  using (bucket_id = 'svc-report-attachments' and public.svc_report_path_visible(name));

drop policy if exists svc_report_attach_update on storage.objects;
create policy svc_report_attach_update on storage.objects for update to authenticated
  using (bucket_id = 'svc-report-attachments' and owner = auth.uid())
  with check (bucket_id = 'svc-report-attachments' and owner = auth.uid());

drop policy if exists svc_report_attach_delete on storage.objects;
create policy svc_report_attach_delete on storage.objects for delete to authenticated
  using (bucket_id = 'svc-report-attachments' and (owner = auth.uid() or public.svc_is_admin()));

-- إرفاق دليل ببلاغ
create or replace function public.svc_report_attach(p_report uuid, p_paths text[])
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare r public.svc_reports; p text; chk jsonb; n int; out_paths jsonb := '[]'::jsonb; cnt int;
begin
  select * into r from public.svc_reports where id = p_report for update;
  if r.id is null then raise exception 'البلاغ مش موجود' using errcode = 'P0001'; end if;
  if r.reporter_id <> auth.uid() and not public.svc_is_admin() then
    raise exception 'مالكش صلاحية على البلاغ ده' using errcode = 'P0001';
  end if;
  if r.status not in ('open','in_review','reviewing','escalated') then
    raise exception 'البلاغ مقفول (%) — مينفعش يتضاف له دليل', r.status using errcode = 'P0001';
  end if;
  if coalesce(array_length(p_paths, 1), 0) = 0 then raise exception 'مفيش ملفات' using errcode = 'P0001'; end if;

  select count(*) into cnt from public.svc_report_attachments where report_id = r.id;
  if cnt + array_length(p_paths, 1) > 5 then
    raise exception 'أقصى عدد مرفقات للبلاغ 5 ملفات (عندك %)', cnt using errcode = 'P0001';
  end if;

  foreach p in array p_paths loop
    if btrim(p) not like (auth.uid()::text || '/reports/' || r.id::text || '/%') then
      raise exception 'مسار المرفق لازم يبدأ بـ<user-id>/reports/<report-id>/ — مثال: %/reports/%/1.jpg', auth.uid(), r.id
        using errcode = 'P0001';
    end if;
    chk := public.svc_storage_file_check('svc-report-attachments', p, 10485760,
              array['image/jpeg','image/png','image/webp','application/pdf']);
    insert into public.svc_report_attachments(report_id, uploader_id, file_path, mime_type, byte_size)
    values (r.id, auth.uid(), chk->>'path', chk->>'mimetype', (chk->>'size')::bigint);
    out_paths := out_paths || to_jsonb(chk->>'path');
  end loop;

  select count(*) into n from public.svc_report_attachments where report_id = r.id;
  perform public.svc_audit_write('report_attach', 'report', r.id::text, null,
                                 jsonb_build_object('count', array_length(p_paths, 1), 'total', n), null);
  return jsonb_build_object('ok', true, 'count', array_length(p_paths, 1), 'total', n, 'paths', out_paths);
end $$;

-- عرض مرفقات بلاغ
create or replace function public.svc_report_attachments_list(p_report uuid)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare att jsonb; n int;
begin
  if not public.svc_report_visible(p_report) then
    raise exception 'مالكش صلاحية على البلاغ ده' using errcode = 'P0001';
  end if;
  select count(*) into n from public.svc_report_attachments where report_id = p_report;
  select coalesce(jsonb_agg(to_jsonb(a) order by a.created_at), '[]'::jsonb) into att
    from public.svc_report_attachments a where a.report_id = p_report;
  return jsonb_build_object('ok', true, 'count', n, 'attachments', att);
end $$;

-- بلاغات المستخدم الحالي مع عدد المرفقات (يستخدمها التطبيق في شاشة "بلاغاتي")
create or replace function public.svc_my_reports(p_limit integer default 30, p_offset integer default 0)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare res jsonb; lim int := greatest(1, least(100, coalesce(p_limit, 30))); off int := greatest(0, coalesce(p_offset, 0));
begin
  if auth.uid() is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select coalesce(jsonb_agg(t order by t.created_at desc), '[]'::jsonb) into res from (
    select r.id, r.target_type, r.target_id, r.reason_code, r.body, r.status, r.action_note,
           r.created_at, r.handled_at,
           (select count(*) from public.svc_report_attachments a where a.report_id = r.id) as attachments
      from public.svc_reports r
     where r.reporter_id = auth.uid()
     order by r.created_at desc limit lim offset off) t;
  return jsonb_build_object('ok', true, 'reports', res);
end $$;

revoke all on function public.svc_report_attach(uuid, text[]) from public;
revoke all on function public.svc_report_attachments_list(uuid) from public;
revoke all on function public.svc_my_reports(integer, integer) from public;
grant execute on function public.svc_report_attach(uuid, text[]) to authenticated;
grant execute on function public.svc_report_attachments_list(uuid) to authenticated;
grant execute on function public.svc_my_reports(integer, integer) to authenticated;

commit;
