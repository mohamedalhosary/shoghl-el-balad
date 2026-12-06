-- 060_admin_intervention_and_audit_list.sql
-- الغرض (٦ بنود في هجرة واحدة):
--   1) svc_admin_service_save: الإنشاء بقى يحترم is_active:false (كان بيتجاهله ويخزّن true).
--   2) is_test مقبول في svc_admin_place_save (areas/villages) و svc_admin_service_requirement_save.
--   3) svc_admin_order_intervene + svc_admin_job_intervene: تدخّل إداري (13.6 "Intervene according to permission"
--      + 8.3 "Administrative intervention must be auditable").
--   4) svc_admin_audit_list: RPC للوحة بترجّع السجل مع before/after وفلترة كاملة.
--   5) توحيد svc_admin_category_save و svc_admin_service_save على svc_audit_write (before/after).
--   6) svc_areas: kind جديد 'neighborhood' (حي) — إضافة للقائمة، الشجرة الحالية زي ما هي.
--
-- كل التوقيعات القديمة زي ما هي. الدوال الجديدة دوال جديدة.

-- ============================================================
-- 6) حي = neighborhood في svc_areas
-- ============================================================
alter table public.svc_areas drop constraint if exists svc_areas_kind_check;
alter table public.svc_areas add constraint svc_areas_kind_check
  check (kind = any (array['markaz','city','izba','district','neighborhood']));

-- ============================================================
-- 3-أ) صلاحيات جديدة للتدخّل
-- ============================================================
insert into public.svc_permissions(code, name_ar, group_ar) values
  ('orders.intervene', 'التدخّل في الطلبات', 'الطلبات'),
  ('jobs.intervene',   'التدخّل في الشغلانات', 'الشغل')
on conflict (code) do nothing;

insert into public.svc_role_permissions(role_id, permission_code)
select r.id, x.code
  from public.svc_roles r,
       (values ('orders.intervene'), ('jobs.intervene')) as x(code)
 where r.code in ('admin_super', 'admin_ops')
on conflict do nothing;

-- ============================================================
-- 4) svc_admin_audit_list — دالة جديدة
-- ============================================================
create or replace function public.svc_admin_audit_list(
  p_entity text default null,
  p_entity_id text default null,
  p_from timestamptz default null,
  p_to timestamptz default null,
  p_limit integer default 50,
  p_offset integer default 0
) returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  lim int := least(greatest(coalesce(p_limit, 50), 1), 200);
  off int := greatest(coalesce(p_offset, 0), 0);
  ent text := nullif(btrim(coalesce(p_entity, '')), '');
  eid text := nullif(btrim(coalesce(p_entity_id, '')), '');
  total bigint;
begin
  perform public.svc_require_permission('audit.read');

  select count(*) into total
    from public.svc_audit a
   where (ent is null or a.entity = ent)
     and (eid is null or a.entity_id = eid)
     and (p_from is null or a.created_at >= p_from)
     and (p_to   is null or a.created_at <= p_to);

  return jsonb_build_object(
    'total', total, 'limit', lim, 'offset', off,
    'rows', coalesce((
      select jsonb_agg(t) from (
        select a.id, a.actor, pf.full_name as actor_name, a.action, a.entity, a.entity_id,
               a.meta->'before' as before, a.meta->'after' as after,
               a.meta->>'reason' as reason, a.meta, a.created_at
          from public.svc_audit a
          left join public.svc_profiles pf on pf.user_id = a.actor
         where (ent is null or a.entity = ent)
           and (eid is null or a.entity_id = eid)
           and (p_from is null or a.created_at >= p_from)
           and (p_to   is null or a.created_at <= p_to)
         order by a.created_at desc, a.id desc
         limit lim offset off
      ) t), '[]'::jsonb));
end $function$;

revoke all on function public.svc_admin_audit_list(text, text, timestamptz, timestamptz, integer, integer) from public;
grant execute on function public.svc_admin_audit_list(text, text, timestamptz, timestamptz, integer, integer) to authenticated;

-- ============================================================
-- 1+5) svc_admin_category_save — نفس التوقيع، audit بقى before/after
-- ============================================================
create or replace function public.svc_admin_category_save(p jsonb, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare c public.svc_categories; before_row jsonb; lbl text; st text; hid boolean; act boolean;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  lbl := lower(btrim(coalesce(p->>'status','')));

  if coalesce(p->>'id','') <> '' then
    select * into c from public.svc_categories where id = (p->>'id')::uuid;
    if c.id is null then raise exception 'القسم مش موجود' using errcode='P0001'; end if;
    before_row := to_jsonb(c);
    st  := case when lbl in ('hidden','archived') then c.status else coalesce(p->>'status', c.status) end;
    hid := case when lbl = 'hidden'   then true
                when lbl = 'archived' then true
                else coalesce((p->>'is_hidden')::boolean, c.is_hidden) end;
    act := case when lbl = 'archived' then false
                else coalesce((p->>'is_active')::boolean, c.is_active) end;
    update public.svc_categories set
      name_ar = coalesce(p->>'name', name_ar),
      icon = coalesce(p->>'icon', icon),
      color = coalesce(p->>'color', color),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = act,
      status = st,
      description_ar = coalesce(p->>'description', description_ar),
      image_url = coalesce(p->>'image_url', image_url),
      is_hidden = hid,
      is_test = coalesce((p->>'is_test')::boolean, is_test),
      requires_verification = coalesce((p->>'requires_verification')::boolean, requires_verification),
      parent_id = case when p ? 'parent_id' then nullif(p->>'parent_id','')::uuid else parent_id end
     where id = (p->>'id')::uuid returning * into c;
  else
    st  := case when lbl in ('hidden','archived','') then 'coming_soon' else p->>'status' end;
    hid := case when lbl in ('hidden','archived') then true
                else coalesce((p->>'is_hidden')::boolean, false) end;
    act := case when lbl = 'archived' then false
                else coalesce((p->>'is_active')::boolean, true) end;
    insert into public.svc_categories(slug, name_ar, icon, color, sort, status, parent_id, description_ar,
                                     image_url, is_hidden, is_active, is_test)
    values (coalesce(p->>'slug','cat-'||substr(gen_random_uuid()::text,1,6)), p->>'name', p->>'icon', p->>'color',
            coalesce((p->>'sort')::int,100), st,
            nullif(p->>'parent_id','')::uuid, p->>'description', p->>'image_url', hid, act,
            coalesce((p->>'is_test')::boolean, false))
    returning * into c;
  end if;
  if c.id is null then raise exception 'القسم مش موجود' using errcode='P0001'; end if;
  perform public.svc_audit_write('category_save', 'category', c.id::text, before_row, to_jsonb(c), p_reason);
  return to_jsonb(c);
end $function$;

-- ============================================================
-- 1+5) svc_admin_service_save — نفس التوقيع + is_active عند الإنشاء + audit before/after
-- ============================================================
create or replace function public.svc_admin_service_save(p jsonb, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare s public.svc_services; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if coalesce(p->>'id','') <> '' then
    select * into s from public.svc_services where id = (p->>'id')::uuid;
    if s.id is null then raise exception 'الخدمة مش موجودة' using errcode='P0001'; end if;
    before_row := to_jsonb(s);
    update public.svc_services set
      name_ar = coalesce(p->>'name', name_ar),
      icon = coalesce(p->>'icon', icon),
      needs_license = coalesce((p->>'needs_license')::boolean, needs_license),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active),
      category_id = coalesce((p->>'category_id')::uuid, category_id),
      description_ar = coalesce(p->>'description', description_ar),
      image_url = coalesce(p->>'image_url', image_url),
      is_test = coalesce((p->>'is_test')::boolean, is_test)
     where id = (p->>'id')::uuid returning * into s;
  else
    -- إصلاح: الإنشاء كان بيتجاهل is_active ويخزّن true دايمًا
    insert into public.svc_services(category_id, slug, name_ar, icon, needs_license, sort, description_ar,
                                    image_url, is_active, is_test)
    values ((p->>'category_id')::uuid, coalesce(p->>'slug','svc-'||substr(gen_random_uuid()::text,1,6)),
            p->>'name', p->>'icon', coalesce((p->>'needs_license')::boolean,false), coalesce((p->>'sort')::int,100),
            p->>'description', p->>'image_url', coalesce((p->>'is_active')::boolean, true),
            coalesce((p->>'is_test')::boolean, false))
    returning * into s;
  end if;
  if s.id is null then raise exception 'الخدمة مش موجودة' using errcode='P0001'; end if;
  perform public.svc_audit_write('service_save', 'service', s.id::text, before_row, to_jsonb(s), p_reason);
  return to_jsonb(s);
end $function$;

-- ============================================================
-- 2-أ) svc_admin_service_requirement_save — is_test
-- ============================================================
create or replace function public.svc_admin_service_requirement_save(p jsonb, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare r public.svc_service_requirements; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if coalesce(p->>'service_id','') = '' or coalesce(p->>'doc_kind','') = '' then
    raise exception 'الخدمة ونوع المستند مطلوبين' using errcode='P0001';
  end if;
  select to_jsonb(x) into before_row from public.svc_service_requirements x
   where x.service_id = (p->>'service_id')::uuid and x.doc_kind = p->>'doc_kind';
  insert into public.svc_service_requirements(service_id, doc_kind, is_required, needs_review, note, is_test)
  values ((p->>'service_id')::uuid, p->>'doc_kind', coalesce((p->>'is_required')::boolean,true),
          coalesce((p->>'needs_review')::boolean,true), p->>'note',
          coalesce((p->>'is_test')::boolean, false))
  on conflict (service_id, doc_kind) do update
     set is_required = excluded.is_required, needs_review = excluded.needs_review,
         note = excluded.note, is_test = excluded.is_test
  returning * into r;
  perform public.svc_audit_write('service_requirement_save', 'service_requirement', r.id::text,
                                 before_row, to_jsonb(r), p_reason);
  return to_jsonb(r);
end $function$;

-- ============================================================
-- 2-ب) svc_admin_place_save — is_test للأحياء والقرى
-- ============================================================
create or replace function public.svc_admin_place_save(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare lvl text := p->>'level'; rid uuid; tst boolean;
begin
  perform svc_require_permission('places.write');
  tst := coalesce((p->>'is_test')::boolean, false);
  if lvl = 'governorate' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_governorates(slug, name_ar, is_active, sort)
      values (p->>'slug', p->>'name_ar', coalesce((p->>'is_active')::boolean,true), coalesce((p->>'sort')::int,0)) returning id into rid;
    else
      update svc_governorates set name_ar = coalesce(p->>'name_ar', name_ar), slug = coalesce(p->>'slug', slug),
        is_active = coalesce((p->>'is_active')::boolean, is_active), sort = coalesce((p->>'sort')::int, sort)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
  elsif lvl = 'area' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_areas(governorate_id, kind, slug, name_ar, parent_area_id, lat, lng, is_active, is_open, sort, is_test)
      values ((p->>'governorate_id')::uuid, coalesce(p->>'kind','city'), p->>'slug', p->>'name_ar',
              nullif(p->>'parent_area_id','')::uuid, (p->>'lat')::numeric, (p->>'lng')::numeric,
              coalesce((p->>'is_active')::boolean,true), coalesce((p->>'is_open')::boolean,true),
              coalesce((p->>'sort')::int,0), tst) returning id into rid;
    else
      update svc_areas set name_ar = coalesce(p->>'name_ar', name_ar), kind = coalesce(p->>'kind', kind),
        parent_area_id = coalesce(nullif(p->>'parent_area_id','')::uuid, parent_area_id),
        is_active = coalesce((p->>'is_active')::boolean, is_active), is_open = coalesce((p->>'is_open')::boolean, is_open),
        sort = coalesce((p->>'sort')::int, sort), lat = coalesce((p->>'lat')::numeric, lat), lng = coalesce((p->>'lng')::numeric, lng),
        is_test = coalesce((p->>'is_test')::boolean, is_test)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
  elsif lvl = 'village' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_villages(area_id, kind, slug, name_ar, parent_village_id, lat, lng, is_active, is_open, sort, is_test)
      values ((p->>'area_id')::uuid, coalesce(p->>'kind','village'), p->>'slug', p->>'name_ar',
              nullif(p->>'parent_village_id','')::uuid, (p->>'lat')::numeric, (p->>'lng')::numeric,
              coalesce((p->>'is_active')::boolean,true), coalesce((p->>'is_open')::boolean,true),
              coalesce((p->>'sort')::int,0), tst) returning id into rid;
    else
      update svc_villages set name_ar = coalesce(p->>'name_ar', name_ar), kind = coalesce(p->>'kind', kind),
        parent_village_id = coalesce(nullif(p->>'parent_village_id','')::uuid, parent_village_id),
        is_active = coalesce((p->>'is_active')::boolean, is_active), is_open = coalesce((p->>'is_open')::boolean, is_open),
        sort = coalesce((p->>'sort')::int, sort), lat = coalesce((p->>'lat')::numeric, lat), lng = coalesce((p->>'lng')::numeric, lng),
        is_test = coalesce((p->>'is_test')::boolean, is_test)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
  else
    raise exception 'مستوى غير معروف: %', lvl using errcode = 'P0001';
  end if;
  return jsonb_build_object('ok', true, 'id', rid);
end $function$;

-- ============================================================
-- 3-ب) svc_admin_order_intervene — دالة جديدة
-- ============================================================
create or replace function public.svc_admin_order_intervene(
  p_order uuid,
  p_action text,
  p_reason text
) returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  a text := lower(btrim(coalesce(p_action, '')));
  o public.svc_orders; o2 public.svc_orders;
  before_row jsonb; after_row jsonb; target text;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_permission('orders.intervene');

  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'السبب إلزامي للتدخّل الإداري' using errcode = 'P0001';
  end if;
  if a not in ('cancel', 'expire') then
    raise exception 'الإجراء لازم cancel أو expire' using errcode = 'P0001';
  end if;

  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.status in ('completed', 'cancelled', 'expired') then
    raise exception 'الطلب مقفول (%) — مفيش تدخّل عليه', o.status using errcode = 'P0001';
  end if;

  target := case a when 'cancel' then 'cancelled' else 'expired' end;

  if a = 'expire' and o.status not in ('sent', 'quoted') then
    raise exception 'الانتهاء مسموح للطلب المرسل أو المعروض بس (الحالة الحالية %)', o.status using errcode = 'P0001';
  end if;

  before_row := to_jsonb(o);
  update public.svc_orders set
    status = target,
    cancel_reason = case when a = 'cancel' then p_reason else cancel_reason end,
    cancelled_by = case when a = 'cancel' then 'admin' else cancelled_by end,
    updated_at = now()
   where id = o.id
   returning * into o2;
  after_row := to_jsonb(o2);

  perform public.svc_audit_write('admin_order_intervene', 'order', o.id::text, before_row, after_row, p_reason);

  return jsonb_build_object('ok', true, 'id', o.id, 'action', a,
                            'previous_status', o.status, 'status', target);
end $function$;

revoke all on function public.svc_admin_order_intervene(uuid, text, text) from public;
grant execute on function public.svc_admin_order_intervene(uuid, text, text) to authenticated;

-- ============================================================
-- 3-ج) svc_admin_job_intervene — دالة جديدة
-- ============================================================
create or replace function public.svc_admin_job_intervene(
  p_job uuid,
  p_action text,
  p_reason text
) returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  a text := lower(btrim(coalesce(p_action, '')));
  j public.svc_jobs; j2 public.svc_jobs;
  before_row jsonb; after_row jsonb; prev text;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_permission('jobs.intervene');

  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'السبب إلزامي للتدخّل الإداري' using errcode = 'P0001';
  end if;
  if a <> 'cancel' then
    raise exception 'الإجراء الوحيد المتاح دلوقتي cancel' using errcode = 'P0001';
  end if;

  select * into j from public.svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة' using errcode = 'P0001'; end if;
  if j.status in ('completed', 'cancelled') then
    raise exception 'الشغلانة مقفولة (%) — مفيش تدخّل عليها', j.status using errcode = 'P0001';
  end if;

  prev := j.status;
  before_row := to_jsonb(j);

  -- التدخّل الإداري بيتخطى تجميد النزاع عن قصد، وده الفرق عن svc_job_set_status
  update public.svc_jobs set
    status = 'cancelled',
    cancelled_at = now(),
    cancel_reason = p_reason,
    cancelled_by = 'admin'
   where id = j.id
   returning * into j2;
  after_row := to_jsonb(j2);

  insert into public.svc_job_events(job_id, status, actor, actor_id, note)
  values (j.id, 'cancelled', 'admin', auth.uid(), p_reason);

  update public.svc_orders set
    status = 'cancelled',
    cancel_reason = p_reason,
    cancelled_by = 'admin',
    updated_at = now()
   where id = j.order_id and status not in ('completed', 'cancelled');

  perform public.svc_audit_write('admin_job_intervene', 'job', j.id::text, before_row, after_row, p_reason);

  return jsonb_build_object('ok', true, 'id', j.id, 'action', a,
                            'previous_status', prev, 'status', 'cancelled');
end $function$;

revoke all on function public.svc_admin_job_intervene(uuid, text, text) from public;
grant execute on function public.svc_admin_job_intervene(uuid, text, text) to authenticated;
