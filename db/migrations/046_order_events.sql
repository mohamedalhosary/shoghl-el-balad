-- 046_order_events.sql
-- سجل أحداث الطلب (timeline): كل إنشاء وكل تغيير حالة وكل تغيير مالي بيتسجل صف.
-- إضافة بس — مفيش أي دالة موجودة اتغير توقيعها أو رجوعها.
begin;

create table if not exists public.svc_order_events (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.svc_orders(id) on delete cascade,
  event_type text not null,
  actor_id uuid,
  actor_role text not null default 'system',
  from_status text,
  to_status text,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index if not exists svc_order_events_order_idx on public.svc_order_events(order_id, created_at desc);

alter table public.svc_order_events enable row level security;
drop policy if exists svc_order_events_read on public.svc_order_events;
create policy svc_order_events_read on public.svc_order_events
  for select to authenticated using (public.svc_order_visible(order_id));

revoke all on public.svc_order_events from anon, authenticated;
grant select on public.svc_order_events to authenticated;

create or replace function public.svc_order_actor_role(p_order public.svc_orders) returns text
language sql stable security definer set search_path to 'public','pg_temp' as $$
  select case
    when auth.uid() is null then 'system'
    when auth.uid() = p_order.resident_id then 'resident'
    when exists (select 1 from public.svc_providers pr where pr.id = p_order.provider_id and pr.user_id = auth.uid()) then 'provider'
    when public.svc_is_admin() then 'admin'
    else 'other' end;
$$;

create or replace function public.svc_order_events_log() returns trigger
language plpgsql security definer set search_path to 'public','pg_temp' as $$
begin
  if tg_op = 'INSERT' then
    insert into public.svc_order_events(order_id, event_type, actor_id, actor_role, to_status, payload)
    values (new.id, 'created', auth.uid(), public.svc_order_actor_role(new), new.status,
            jsonb_build_object('mode', new.mode, 'service_id', new.service_id, 'category_id', new.category_id,
                               'village_id', new.village_id, 'estimate_max', new.estimate_max,
                               'targets', to_jsonb(new.draft_targets), 'is_test', new.is_test));
    return null;
  end if;

  if new.status is distinct from old.status then
    insert into public.svc_order_events(order_id, event_type, actor_id, actor_role, from_status, to_status, payload)
    values (new.id, 'status_changed', auth.uid(), public.svc_order_actor_role(new), old.status, new.status,
            jsonb_build_object('cancel_reason', new.cancel_reason, 'cancelled_by', new.cancelled_by));
    return null;
  end if;

  if (new.agreed_price, new.final_price, new.collected_amount, new.increase_requested, new.increase_approved)
     is distinct from (old.agreed_price, old.final_price, old.collected_amount, old.increase_requested, old.increase_approved) then
    insert into public.svc_order_events(order_id, event_type, actor_id, actor_role, payload)
    values (new.id, 'financial_change', auth.uid(), public.svc_order_actor_role(new),
            jsonb_build_object(
              'agreed_price', jsonb_build_object('from', old.agreed_price, 'to', new.agreed_price),
              'final_price', jsonb_build_object('from', old.final_price, 'to', new.final_price),
              'collected_amount', jsonb_build_object('from', old.collected_amount, 'to', new.collected_amount),
              'increase_requested', jsonb_build_object('from', old.increase_requested, 'to', new.increase_requested),
              'increase_approved', jsonb_build_object('from', old.increase_approved, 'to', new.increase_approved)));
    return null;
  end if;

  return null;
end $$;

drop trigger if exists svc_order_events_ins on public.svc_orders;
create trigger svc_order_events_ins after insert on public.svc_orders
  for each row execute function public.svc_order_events_log();

drop trigger if exists svc_order_events_upd on public.svc_orders;
create trigger svc_order_events_upd after update on public.svc_orders
  for each row execute function public.svc_order_events_log();

create or replace function public.svc_order_events_list(p_order uuid)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare ev jsonb; n int;
begin
  if not public.svc_order_visible(p_order) then
    raise exception 'مالكش صلاحية على الطلب ده' using errcode = 'P0001';
  end if;
  select count(*) into n from public.svc_order_events where order_id = p_order;
  select coalesce(jsonb_agg(to_jsonb(e) order by e.created_at), '[]'::jsonb) into ev
    from public.svc_order_events e where e.order_id = p_order;
  return jsonb_build_object('ok', true, 'count', n, 'events', ev);
end $$;

-- تعبئة رجعية للطلبات الموجودة
insert into public.svc_order_events(order_id, event_type, actor_id, actor_role, to_status, payload, created_at)
select o.id, 'created', o.resident_id, 'resident', 'draft', jsonb_build_object('backfill', true), o.created_at
  from public.svc_orders o
 where not exists (select 1 from public.svc_order_events e where e.order_id = o.id and e.event_type = 'created');

insert into public.svc_order_events(order_id, event_type, actor_id, actor_role, to_status, payload, created_at)
select o.id, 'status_snapshot', null, 'system', o.status, jsonb_build_object('backfill', true), o.updated_at
  from public.svc_orders o
 where o.status <> 'draft'
   and not exists (select 1 from public.svc_order_events e where e.order_id = o.id and e.event_type = 'status_snapshot');

commit;
