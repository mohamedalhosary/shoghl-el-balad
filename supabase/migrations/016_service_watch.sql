-- 016: عرّفني لما الخدمة تتوفر
create table if not exists public.svc_service_watch (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  service_id uuid not null references public.svc_services(id) on delete cascade,
  village_id uuid,
  created_at timestamptz not null default now(),
  notified_at timestamptz,
  unique (user_id, service_id)
);
alter table public.svc_service_watch enable row level security;
drop policy if exists svc_service_watch_own on public.svc_service_watch;
create policy svc_service_watch_own on public.svc_service_watch
  for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, delete on public.svc_service_watch to authenticated;

create or replace function public.svc_watch_service(p_service uuid, p_village uuid default null)
returns boolean language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare uid uuid := auth.uid(); has boolean;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select exists(select 1 from public.svc_service_watch w where w.user_id = uid and w.service_id = p_service) into has;
  if has then
    delete from public.svc_service_watch w where w.user_id = uid and w.service_id = p_service;
    return false;
  end if;
  insert into public.svc_service_watch(user_id, service_id, village_id)
  values (uid, p_service, p_village) on conflict (user_id, service_id) do nothing;
  return true;
end $$;
grant execute on function public.svc_watch_service(uuid, uuid) to authenticated;
