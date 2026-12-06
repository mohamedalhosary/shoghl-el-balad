-- 049_provider_doc_history.sql
-- سجل مستندات المزوّد (append-only): كل إضافة، كل مراجعة بقرارها، وكل طلب مستند.
-- إضافة بس — مفيش دالة موجودة اتغير توقيعها أو رجوعها.
begin;

create table if not exists public.svc_provider_doc_history (
  id uuid primary key default gen_random_uuid(),
  doc_id uuid not null references public.svc_provider_docs(id) on delete cascade,
  provider_id uuid not null references public.svc_providers(id) on delete cascade,
  kind text,
  file_path text,
  event_type text not null,
  from_status text,
  to_status text,
  actor_id uuid,
  actor_role text not null default 'system',
  note text,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index if not exists svc_provider_doc_history_provider_idx on public.svc_provider_doc_history(provider_id, created_at desc);
create index if not exists svc_provider_doc_history_doc_idx on public.svc_provider_doc_history(doc_id, created_at desc);

create or replace function public.svc_provider_doc_visible(p_provider uuid) returns boolean
language sql stable security definer set search_path to 'public','pg_temp' as $$
  select exists (select 1 from public.svc_providers p
                  where p.id = p_provider and (p.user_id = auth.uid() or public.svc_is_admin()));
$$;

alter table public.svc_provider_doc_history enable row level security;
drop policy if exists svc_provider_doc_history_read on public.svc_provider_doc_history;
create policy svc_provider_doc_history_read on public.svc_provider_doc_history
  for select to authenticated using (public.svc_provider_doc_visible(provider_id));

revoke all on public.svc_provider_doc_history from anon, authenticated;
grant select on public.svc_provider_doc_history to authenticated;

create or replace function public.svc_provider_doc_history_trg() returns trigger
language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare role_txt text;
begin
  role_txt := case
    when auth.uid() is null then 'system'
    when public.svc_is_admin() then 'admin'
    when exists (select 1 from public.svc_providers p where p.id = new.provider_id and p.user_id = auth.uid()) then 'provider'
    else 'other' end;

  if tg_op = 'INSERT' then
    insert into public.svc_provider_doc_history(doc_id, provider_id, kind, file_path, event_type,
                                                to_status, actor_id, actor_role, payload)
    values (new.id, new.provider_id, new.kind, new.file_path,
            case when new.status = 'requested' then 'requested' else 'added' end,
            new.status, auth.uid(), role_txt,
            jsonb_build_object('note', new.note, 'expires_at', new.expires_at));
    return null;
  end if;

  if new.status is distinct from old.status then
    insert into public.svc_provider_doc_history(doc_id, provider_id, kind, file_path, event_type,
                                                from_status, to_status, actor_id, actor_role, note, payload)
    values (new.id, new.provider_id, new.kind, new.file_path, 'reviewed',
            old.status, new.status, auth.uid(), role_txt, new.note,
            jsonb_build_object('reviewed_by', new.reviewed_by, 'reviewed_at', new.reviewed_at,
                               'old_note', old.note, 'old_file_path', old.file_path));
    return null;
  end if;

  if new.file_path is distinct from old.file_path or new.expires_at is distinct from old.expires_at then
    insert into public.svc_provider_doc_history(doc_id, provider_id, kind, file_path, event_type,
                                                from_status, to_status, actor_id, actor_role, note, payload)
    values (new.id, new.provider_id, new.kind, new.file_path, 'updated',
            old.status, new.status, auth.uid(), role_txt, new.note,
            jsonb_build_object('old_file_path', old.file_path, 'old_expires_at', old.expires_at,
                               'new_expires_at', new.expires_at));
    return null;
  end if;

  return null;
end $$;

drop trigger if exists svc_provider_doc_history_ins on public.svc_provider_docs;
create trigger svc_provider_doc_history_ins after insert on public.svc_provider_docs
  for each row execute function public.svc_provider_doc_history_trg();

drop trigger if exists svc_provider_doc_history_upd on public.svc_provider_docs;
create trigger svc_provider_doc_history_upd after update on public.svc_provider_docs
  for each row execute function public.svc_provider_doc_history_trg();

create or replace function public.svc_provider_doc_history_list(p_doc uuid default null, p_limit integer default 100)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare pid uuid; ev jsonb; n int; lim int := least(greatest(coalesce(p_limit, 100), 1), 500);
begin
  if p_doc is not null then
    select d.provider_id into pid from public.svc_provider_docs d where d.id = p_doc;
    if pid is null then raise exception 'المستند مش موجود' using errcode = 'P0001'; end if;
    if not public.svc_provider_doc_visible(pid) then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  else
    pid := public.svc_my_provider_id();
    if pid is null then raise exception 'مفيش ملف مزوّد' using errcode = 'P0001'; end if;
  end if;

  select count(*) into n from public.svc_provider_doc_history h
   where h.provider_id = pid and (p_doc is null or h.doc_id = p_doc);

  select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc), '[]'::jsonb) into ev
    from (select * from public.svc_provider_doc_history h
           where h.provider_id = pid and (p_doc is null or h.doc_id = p_doc)
           order by h.created_at desc limit lim) x;

  return jsonb_build_object('ok', true, 'count', n, 'events', ev);
end $$;

-- تعبئة رجعية
insert into public.svc_provider_doc_history(doc_id, provider_id, kind, file_path, event_type, to_status,
                                            actor_id, actor_role, note, payload, created_at)
select d.id, d.provider_id, d.kind, d.file_path,
       case when d.status = 'requested' then 'requested' else 'added' end,
       d.status, null, 'system', d.note, jsonb_build_object('backfill', true), d.created_at
  from public.svc_provider_docs d
 where not exists (select 1 from public.svc_provider_doc_history h
                    where h.doc_id = d.id and h.event_type in ('added','requested'));

insert into public.svc_provider_doc_history(doc_id, provider_id, kind, file_path, event_type,
                                            from_status, to_status, actor_id, actor_role, note, payload, created_at)
select d.id, d.provider_id, d.kind, d.file_path, 'reviewed', 'pending', d.status,
       d.reviewed_by, 'admin', d.note,
       jsonb_build_object('backfill', true, 'reviewed_by', d.reviewed_by, 'reviewed_at', d.reviewed_at),
       coalesce(d.reviewed_at, d.created_at)
  from public.svc_provider_docs d
 where d.status is not null and d.status not in ('pending','requested')
   and not exists (select 1 from public.svc_provider_doc_history h
                    where h.doc_id = d.id and h.event_type = 'reviewed');

commit;
