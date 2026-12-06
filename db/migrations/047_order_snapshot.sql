-- 047_order_snapshot.sql
-- المواصفة: "Preserve a snapshot of the submitted service description and form data" +
-- "Do not allow later edits to the service catalog to silently alter historical requests".
-- التنفيذ في جدول مستقل بدل أعمدة على svc_orders، عشان مفيش أي دالة موجودة يتغير شكل الـjsonb اللي بترجعه.
-- إضافة بس — مفيش توقيع ولا رجوع اتغير.
begin;

create table if not exists public.svc_order_snapshots (
  order_id uuid primary key references public.svc_orders(id) on delete cascade,
  service jsonb not null default '{}'::jsonb,
  category jsonb not null default '{}'::jsonb,
  village jsonb not null default '{}'::jsonb,
  fields jsonb not null default '[]'::jsonb,
  answers jsonb,
  captured_at timestamptz not null default now(),
  answers_captured_at timestamptz
);

alter table public.svc_order_snapshots enable row level security;
drop policy if exists svc_order_snapshots_read on public.svc_order_snapshots;
create policy svc_order_snapshots_read on public.svc_order_snapshots
  for select to authenticated using (public.svc_order_visible(order_id));

revoke all on public.svc_order_snapshots from anon, authenticated;
grant select on public.svc_order_snapshots to authenticated;

create or replace function public.svc_order_snapshot_capture(p_order uuid) returns void
language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare o public.svc_orders; svc jsonb; cat jsonb; vil jsonb; flds jsonb;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then return; end if;

  select jsonb_build_object('id',s.id,'slug',s.slug,'name_ar',s.name_ar,'description_ar',s.description_ar,
                            'category_id',s.category_id,'base_price',s.base_price,'needs_license',s.needs_license,
                            'icon',s.icon)
    into svc from public.svc_services s where s.id = o.service_id;

  select jsonb_build_object('id',c.id,'slug',c.slug,'name_ar',c.name_ar,'description_ar',c.description_ar,
                            'parent_id',c.parent_id,'level',c.level)
    into cat from public.svc_categories c where c.id = o.category_id;

  select jsonb_build_object('id',v.id,'slug',v.slug,'name_ar',v.name_ar,'lat',v.lat,'lng',v.lng,'kind',v.kind)
    into vil from public.svc_villages v where v.id = o.village_id;

  select coalesce(jsonb_agg(jsonb_build_object('code',f.code,'label_ar',f.label_ar,'field_type',f.field_type,
                            'options',f.options,'is_required',f.is_required,'sort',f.sort,'applies_to',f.applies_to)
                            order by f.sort, f.code), '[]'::jsonb)
    into flds
    from public.svc_category_fields f
   where f.category_id = o.category_id
     and (f.service_id is null or f.service_id = o.service_id)
     and coalesce(f.is_active, true);

  insert into public.svc_order_snapshots(order_id, service, category, village, fields, answers)
  values (o.id, coalesce(svc,'{}'::jsonb), coalesce(cat,'{}'::jsonb), coalesce(vil,'{}'::jsonb),
          coalesce(flds,'[]'::jsonb), nullif(o.answers,'{}'::jsonb))
  on conflict (order_id) do nothing;
end $$;

create or replace function public.svc_order_snapshot_trg() returns trigger
language plpgsql security definer set search_path to 'public','pg_temp' as $$
begin
  if tg_op = 'INSERT' then
    perform public.svc_order_snapshot_capture(new.id);
    return null;
  end if;
  -- أول مرة تتحفظ فيها الإجابات بتتجمّد في الـsnapshot
  if new.answers is distinct from old.answers and new.answers is not null then
    update public.svc_order_snapshots
       set answers = new.answers, answers_captured_at = now()
     where order_id = new.id and answers is null;
  end if;
  return null;
end $$;

drop trigger if exists svc_order_snapshot_ins on public.svc_orders;
create trigger svc_order_snapshot_ins after insert on public.svc_orders
  for each row execute function public.svc_order_snapshot_trg();

drop trigger if exists svc_order_snapshot_upd on public.svc_orders;
create trigger svc_order_snapshot_upd after update of answers on public.svc_orders
  for each row execute function public.svc_order_snapshot_trg();

create or replace function public.svc_order_snapshot_get(p_order uuid)
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare s jsonb;
begin
  if not public.svc_order_visible(p_order) then
    raise exception 'مالكش صلاحية على الطلب ده' using errcode = 'P0001';
  end if;
  select to_jsonb(x) into s from public.svc_order_snapshots x where x.order_id = p_order;
  return jsonb_build_object('ok', true, 'found', s is not null, 'snapshot', coalesce(s, '{}'::jsonb));
end $$;

-- تعبئة رجعية للطلبات الموجودة
select public.svc_order_snapshot_capture(o.id) from public.svc_orders o
 where not exists (select 1 from public.svc_order_snapshots s where s.order_id = o.id);

commit;
