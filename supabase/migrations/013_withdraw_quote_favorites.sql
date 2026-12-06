-- 013: سحب العرض + المفضلة
create table if not exists public.svc_favorites (
  resident_id uuid not null references auth.users(id) on delete cascade,
  provider_id uuid not null references public.svc_providers(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (resident_id, provider_id)
);
alter table public.svc_favorites enable row level security;
drop policy if exists svc_favorites_own on public.svc_favorites;
create policy svc_favorites_own on public.svc_favorites
  for all to authenticated using (resident_id = auth.uid()) with check (resident_id = auth.uid());
grant select, insert, delete on public.svc_favorites to authenticated;

create or replace function public.svc_favorite_toggle(p_provider uuid)
returns boolean language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare uid uuid := auth.uid(); has boolean;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select exists(select 1 from public.svc_favorites f where f.resident_id = uid and f.provider_id = p_provider) into has;
  if has then
    delete from public.svc_favorites f where f.resident_id = uid and f.provider_id = p_provider;
    return false;
  else
    insert into public.svc_favorites(resident_id, provider_id) values (uid, p_provider) on conflict do nothing;
    return true;
  end if;
end $$;

create or replace function public.svc_my_favorites()
returns jsonb language sql security definer set search_path to 'public','pg_temp' as $$
  select coalesce(jsonb_agg(to_jsonb(p) order by p.display_name), '[]'::jsonb)
  from public.svc_public_providers p
  join public.svc_favorites f on f.provider_id = p.id
  where f.resident_id = auth.uid()
$$;

create or replace function public.svc_is_favorite(p_provider uuid)
returns boolean language sql security definer set search_path to 'public','pg_temp' as $$
  select exists(select 1 from public.svc_favorites f where f.resident_id = auth.uid() and f.provider_id = p_provider)
$$;

create or replace function public.svc_withdraw_quote(p_quote uuid)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare pid uuid := public.svc_my_provider_id(); q public.svc_quotes; o public.svc_orders;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  select * into q from public.svc_quotes where id = p_quote for update;
  if q.id is null then raise exception 'العرض مش موجود' using errcode = 'P0001'; end if;
  if q.provider_id <> pid then raise exception 'العرض ده مش بتاعك' using errcode = 'P0001'; end if;
  if q.status not in ('sent','countered') then
    raise exception 'مش ممكن تسحب عرض حالته %', q.status using errcode = 'P0001';
  end if;
  select * into o from public.svc_orders where id = q.order_id;
  if o.status not in ('sent','quoted') then
    raise exception 'مش ممكن تسحب عرض بعد ما الطلب اتحدد' using errcode = 'P0001';
  end if;
  update public.svc_quotes set status = 'withdrawn', updated_at = now() where id = q.id;
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (q.order_id, q.id, 'provider', auth.uid(), 'withdrawn', q.price, 'المزوّد سحب العرض');
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (q.order_id, auth.uid(), 'provider', 'المزوّد سحب عرضه (' || q.price || ' ج).', 'system');
  perform public.svc_notify(o.resident_id, 'order', 'عرض اتسحب',
    'مزوّد سحب عرضه على الطلب ' || o.code || '.', q.order_id);
  return jsonb_build_object('ok', true, 'quote_id', q.id, 'status', 'withdrawn');
end $$;

grant execute on function public.svc_favorite_toggle(uuid) to authenticated;
grant execute on function public.svc_my_favorites() to authenticated;
grant execute on function public.svc_is_favorite(uuid) to authenticated;
grant execute on function public.svc_withdraw_quote(uuid) to authenticated;

-- سحب العرض يحتاج نوع حدث جديد
alter table public.svc_quote_events drop constraint if exists svc_quote_events_kind_check;
alter table public.svc_quote_events add constraint svc_quote_events_kind_check
  check (kind in ('offer','counter','accept','reject','message','withdrawn'));
