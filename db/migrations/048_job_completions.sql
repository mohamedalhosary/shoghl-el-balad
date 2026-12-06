-- 048_job_completions.sql
-- سجل إتمام الشغل (job_completion_records في المواصفة 14.5): إعلان المزوّد الخلاص،
-- تأكيد العميل، المبلغ النهائي والمحصّل، ملاحظات الطرفين، وإثبات الإتمام (صور/PDF).
-- إضافة بس — مفيش دالة موجودة اتغير توقيعها أو رجوعها.
begin;

create table if not exists public.svc_job_completions (
  job_id uuid primary key references public.svc_jobs(id) on delete cascade,
  order_id uuid not null,
  provider_id uuid,
  resident_id uuid,
  declared_at timestamptz,
  confirmed_at timestamptz,
  final_price numeric,
  collected_amount numeric,
  collection_method text,
  provider_note text,
  resident_note text,
  proof_paths jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists svc_job_completions_order_idx on public.svc_job_completions(order_id);

alter table public.svc_job_completions enable row level security;
drop policy if exists svc_job_completions_read on public.svc_job_completions;
create policy svc_job_completions_read on public.svc_job_completions
  for select to authenticated using (public.svc_job_visible(job_id));

revoke all on public.svc_job_completions from anon, authenticated;
grant select on public.svc_job_completions to authenticated;

create or replace function public.svc_job_completions_trg() returns trigger
language plpgsql security definer set search_path to 'public','pg_temp' as $$
begin
  if new.status not in ('provider_done','completed') then return null; end if;

  insert into public.svc_job_completions(job_id, order_id, provider_id, resident_id,
                                         declared_at, confirmed_at, final_price, collected_amount, collection_method)
  values (new.id, new.order_id, new.provider_id, new.resident_id,
          coalesce(new.provider_done_at, now()),
          case when new.status = 'completed' then coalesce(new.completed_at, now()) end,
          coalesce(new.final_price, new.agreed_price), new.collected_amount, new.collection_method)
  on conflict (job_id) do update set
    declared_at = coalesce(public.svc_job_completions.declared_at, excluded.declared_at),
    confirmed_at = case when new.status = 'completed'
                        then coalesce(public.svc_job_completions.confirmed_at, excluded.confirmed_at)
                        else public.svc_job_completions.confirmed_at end,
    final_price = coalesce(excluded.final_price, public.svc_job_completions.final_price),
    collected_amount = coalesce(excluded.collected_amount, public.svc_job_completions.collected_amount),
    collection_method = coalesce(excluded.collection_method, public.svc_job_completions.collection_method),
    updated_at = now();
  return null;
end $$;

drop trigger if exists svc_job_completions_ins on public.svc_jobs;
create trigger svc_job_completions_ins after insert on public.svc_jobs
  for each row execute function public.svc_job_completions_trg();

drop trigger if exists svc_job_completions_upd on public.svc_jobs;
create trigger svc_job_completions_upd after update of status, final_price, collected_amount, collection_method on public.svc_jobs
  for each row execute function public.svc_job_completions_trg();

create or replace function public.svc_job_completion_get(p_job uuid)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare c jsonb;
begin
  if not public.svc_job_visible(p_job) then
    raise exception 'مالكش صلاحية على الشغلانة دي' using errcode = 'P0001';
  end if;
  select to_jsonb(x) into c from public.svc_job_completions x where x.job_id = p_job;
  return jsonb_build_object('ok', true, 'found', c is not null, 'completion', coalesce(c, '{}'::jsonb));
end $$;

create or replace function public.svc_job_completion_note(p_job uuid, p_note text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare j public.svc_jobs; pid uuid; n text := nullif(btrim(coalesce(p_note,'')), '');
begin
  select * into j from public.svc_jobs where id = p_job;
  if j.id is null then raise exception 'الشغلانة مش موجودة' using errcode = 'P0001'; end if;
  pid := public.svc_my_provider_id();
  if n is null then raise exception 'الملاحظة فاضية' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.svc_job_completions c where c.job_id = j.id) then
    raise exception 'الشغلانة لسه المزوّد ما أعلنش خلاصها' using errcode = 'P0001';
  end if;
  if pid is not null and pid = j.provider_id then
    update public.svc_job_completions set provider_note = n, updated_at = now() where job_id = j.id;
  elsif j.resident_id = auth.uid() then
    update public.svc_job_completions set resident_note = n, updated_at = now() where job_id = j.id;
  else
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.svc_job_completion_proofs(p_job uuid, p_paths text[])
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare j public.svc_jobs; pid uuid; arr text[] := coalesce(p_paths, '{}'); p text; chk jsonb; out jsonb := '[]'::jsonb;
begin
  select * into j from public.svc_jobs where id = p_job;
  if j.id is null then raise exception 'الشغلانة مش موجودة' using errcode = 'P0001'; end if;
  pid := public.svc_my_provider_id();
  if pid is null or pid <> j.provider_id then raise exception 'المزوّد المسنَد بس يرفع إثبات الإتمام' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.svc_job_completions c where c.job_id = j.id) then
    raise exception 'أعلن خلاص الشغلانة الأول وبعدين ارفع الإثبات' using errcode = 'P0001';
  end if;
  if array_length(arr, 1) is null then raise exception 'مفيش ملفات' using errcode = 'P0001'; end if;
  if array_length(arr, 1) > 6 then raise exception 'أقصى عدد ملفات إثبات 6' using errcode = 'P0001'; end if;

  foreach p in array arr loop
    if btrim(p) not like (auth.uid()::text || '/jobs/' || j.id::text || '/%') then
      raise exception 'مسار الإثبات لازم يبدأ بـ<user-id>/jobs/<job-id>/ — مثال: %/jobs/%/1.webp', auth.uid(), j.id
        using errcode = 'P0001';
    end if;
    chk := public.svc_storage_file_check('svc-proofs', p, 10485760,
              array['image/jpeg','image/png','image/webp','application/pdf']);
    out := out || to_jsonb(chk->>'path');
  end loop;

  update public.svc_job_completions set proof_paths = out, updated_at = now() where job_id = j.id;
  return jsonb_build_object('ok', true, 'count', array_length(arr, 1), 'paths', out);
end $$;

-- تعبئة رجعية
insert into public.svc_job_completions(job_id, order_id, provider_id, resident_id, declared_at, confirmed_at,
                                       final_price, collected_amount, collection_method, created_at, updated_at)
select j.id, j.order_id, j.provider_id, j.resident_id,
       coalesce(j.provider_done_at, j.updated_at),
       case when j.status = 'completed' then coalesce(j.completed_at, j.updated_at) end,
       coalesce(j.final_price, j.agreed_price), j.collected_amount, j.collection_method,
       coalesce(j.provider_done_at, j.created_at), j.updated_at
  from public.svc_jobs j
 where j.status in ('provider_done','completed')
   and not exists (select 1 from public.svc_job_completions c where c.job_id = j.id);

commit;
