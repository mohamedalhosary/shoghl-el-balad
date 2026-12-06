-- 061_audit_batch1_provider_self_and_user_test.sql
-- الغرض:
--   أ) الدفعة الأولى من توحيد التدقيق: 7 دوال جداولها مش مغطاة بـtrigger svc_audit_row،
--      فكانت بتسجّل الطلب الخام من غير before/after. بقت على svc_audit_write.
--   ب) svc_provider_detail: المزوّد بيشوف بياناته مهما كانت حالة التوثيق (وكذلك الأدمن).
--   ج) svc_admin_user_set: التعطيل بقى يقفل الحساب فعلًا (banned_until) مش بس علم.
--   د) svc_admin_user_set_test: دالة جديدة لتعليم مستخدم is_test وتعطيله.
-- كل التوقيعات القديمة زي ما هي، وأشكال الردود زي ما هي.

create or replace function public.svc_admin_field_save(p jsonb, p_reason text default null)
returns jsonb language plpgsql security definer set search_path to 'public', 'pg_temp'
as $function$
declare f public.svc_category_fields; before_row jsonb; ft text := p->>'field_type';
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if ft is not null and ft not in ('text','number','select','multiselect','boolean','date','photo','location','textarea') then
    raise exception 'نوع الحقل غير معروف: %', ft using errcode='P0001';
  end if;
  if coalesce(p->>'id','') <> '' then
    select to_jsonb(x) into before_row from public.svc_category_fields x where x.id = (p->>'id')::uuid;
    update public.svc_category_fields set
      label_ar = coalesce(p->>'label', label_ar),
      field_type = coalesce(ft, field_type),
      options = coalesce(p->'options', options),
      is_required = coalesce((p->>'is_required')::boolean, is_required),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active),
      help_ar = coalesce(p->>'help', help_ar),
      applies_to = coalesce(p->>'applies_to', applies_to)
     where id = (p->>'id')::uuid returning * into f;
  else
    insert into public.svc_category_fields(category_id, service_id, code, label_ar, field_type, options,
                                           is_required, sort, help_ar, applies_to)
    values (nullif(p->>'category_id','')::uuid, nullif(p->>'service_id','')::uuid, p->>'code', p->>'label',
            coalesce(ft,'text'), coalesce(p->'options','[]'::jsonb), coalesce((p->>'is_required')::boolean,false),
            coalesce((p->>'sort')::int,100), p->>'help', coalesce(p->>'applies_to','order'))
    returning * into f;
  end if;
  if f.id is null then raise exception 'الحقل مش موجود' using errcode='P0001'; end if;
  if f.field_type in ('select','multiselect') and jsonb_array_length(f.options) = 0 then
    raise exception 'حقل الاختيار لازم يكون له اختيارات' using errcode='P0001';
  end if;
  perform public.svc_audit_write('field_save','field',f.id::text,before_row,to_jsonb(f),p_reason);
  return to_jsonb(f);
end $function$;

create or replace function public.svc_admin_field_delete(p_id uuid, p_reason text default null)
returns jsonb language plpgsql security definer set search_path to 'public', 'pg_temp'
as $function$
declare before_row jsonb; after_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  select to_jsonb(x) into before_row from public.svc_category_fields x where x.id = p_id;
  update public.svc_category_fields set is_active = false where id = p_id returning to_jsonb(svc_category_fields) into after_row;
  if after_row is null then raise exception 'الحقل مش موجود' using errcode='P0001'; end if;
  perform public.svc_audit_write('field_delete','field',p_id::text,before_row,after_row,p_reason);
  return jsonb_build_object('ok', true, 'id', p_id, 'is_active', false);
end $function$;

create or replace function public.svc_admin_specialization_save(p jsonb, p_reason text default null)
returns jsonb language plpgsql security definer set search_path to 'public', 'pg_temp'
as $function$
declare s public.svc_specializations; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if coalesce(p->>'id','') <> '' then
    select to_jsonb(x) into before_row from public.svc_specializations x where x.id = (p->>'id')::uuid;
    update public.svc_specializations set
      name_ar = coalesce(p->>'name', name_ar),
      description_ar = coalesce(p->>'description', description_ar),
      icon = coalesce(p->>'icon', icon),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active)
     where id = (p->>'id')::uuid returning * into s;
  else
    insert into public.svc_specializations(service_id, slug, name_ar, description_ar, icon, sort)
    values ((p->>'service_id')::uuid, coalesce(p->>'slug','sp-'||substr(gen_random_uuid()::text,1,6)),
            p->>'name', p->>'description', p->>'icon', coalesce((p->>'sort')::int,100))
    returning * into s;
  end if;
  if s.id is null then raise exception 'التخصص مش موجود' using errcode='P0001'; end if;
  perform public.svc_audit_write('specialization_save','specialization',s.id::text,before_row,to_jsonb(s),p_reason);
  return to_jsonb(s);
end $function$;

create or replace function public.svc_admin_service_area_set(
  p_service uuid, p_village uuid, p_state text, p_note text default null, p_reason text default null
) returns jsonb language plpgsql security definer set search_path to 'public', 'pg_temp'
as $function$
declare before_row jsonb; after_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  select to_jsonb(x) into before_row from public.svc_service_areas x
   where x.service_id = p_service and x.village_id = p_village;

  if p_state is null or btrim(p_state) = '' then
    delete from public.svc_service_areas where service_id = p_service and village_id = p_village;
    perform public.svc_audit_write('service_area_clear','service',p_service::text,before_row,
      jsonb_build_object('village_id',p_village,'state',null),p_reason);
    return jsonb_build_object('ok', true, 'state', null);
  end if;

  if p_state not in ('available','no_provider','coming_soon','disabled','needs_verified_provider','other_areas_only') then
    raise exception 'حالة غير معروفة: %', p_state using errcode='P0001';
  end if;

  insert into public.svc_service_areas(service_id, village_id, state, note, updated_by, updated_at)
  values (p_service, p_village, p_state, p_note, auth.uid(), now())
  on conflict (service_id, village_id) do update
     set state = excluded.state, note = excluded.note, updated_by = auth.uid(), updated_at = now()
  returning to_jsonb(svc_service_areas) into after_row;

  perform public.svc_audit_write('service_area_set','service',p_service::text,before_row,after_row,p_reason);
  return jsonb_build_object('ok', true, 'state', p_state);
end $function$;

create or replace function public.svc_admin_provider_specializations(
  p_provider uuid, p_ids uuid[], p_reason text default null
) returns jsonb language plpgsql security definer set search_path to 'public', 'pg_temp'
as $function$
declare n int; before_ids uuid[]; after_ids uuid[];
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();

  select coalesce(array_agg(specialization_id order by specialization_id), '{}') into before_ids
    from public.svc_provider_specializations where provider_id = p_provider;

  delete from public.svc_provider_specializations where provider_id = p_provider;
  insert into public.svc_provider_specializations(provider_id, specialization_id)
  select p_provider, t from unnest(coalesce(p_ids,'{}'::uuid[])) t
   where exists (select 1 from public.svc_specializations s where s.id = t);
  get diagnostics n = row_count;

  select coalesce(array_agg(specialization_id order by specialization_id), '{}') into after_ids
    from public.svc_provider_specializations where provider_id = p_provider;

  perform public.svc_audit_write('provider_specializations','provider',p_provider::text,
    jsonb_build_object('ids', to_jsonb(before_ids), 'count', coalesce(array_length(before_ids,1),0)),
    jsonb_build_object('ids', to_jsonb(after_ids), 'count', n), p_reason);

  return jsonb_build_object('ok', true, 'count', n);
end $function$;

create or replace function public.svc_admin_notify(
  p_audience jsonb, p_title text, p_body text, p_reason text default null
) returns jsonb language plpgsql security definer set search_path to 'public', 'extensions'
as $function$
declare ids uuid[] := '{}'; n int := 0; a jsonb := coalesce(p_audience, '{}'::jsonb);
begin
  perform public.svc_require_permission('notifications.send');
  if coalesce(btrim(p_title), '') = '' or coalesce(btrim(p_body), '') = '' then
    raise exception 'العنوان ونص الرسالة مطلوبين' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);

  if a ? 'user_ids' then
    select coalesce(array_agg(distinct x::uuid), '{}') into ids from jsonb_array_elements_text(a -> 'user_ids') x;
  elsif a ? 'role' then
    if (a ->> 'role') not in ('resident', 'provider', 'admin') then
      raise exception 'دور غير معروف: %', a ->> 'role' using errcode = 'P0001';
    end if;
    select coalesce(array_agg(user_id), '{}') into ids from public.svc_profiles where role = a ->> 'role';
  elsif a ? 'category_id' then
    select coalesce(array_agg(distinct p.user_id), '{}') into ids
      from public.svc_providers p
     where p.category_id = (a ->> 'category_id')::uuid and p.verification_status = 'approved';
  elsif a ? 'village_id' then
    select coalesce(array_agg(user_id), '{}') into ids
      from public.svc_profiles where village_id = (a ->> 'village_id')::uuid;
  elsif coalesce((a ->> 'all')::boolean, false) then
    select coalesce(array_agg(user_id), '{}') into ids from public.svc_profiles where role <> 'admin';
  else
    raise exception 'حدد الفئة: user_ids أو role أو category_id أو village_id أو all' using errcode = 'P0001';
  end if;

  if coalesce(array_length(ids, 1), 0) = 0 then
    raise exception 'مفيش مستخدمين مطابقين للفئة المطلوبة' using errcode = 'P0001';
  end if;

  insert into public.svc_notifications(user_id, kind, title, body, link)
  select u, 'admin', p_title, p_body, a ->> 'link' from unnest(ids) u;
  get diagnostics n = row_count;

  perform public.svc_audit_write('notify_send','notification',null,null,
    jsonb_build_object('audience', a, 'sent', n, 'title', p_title), p_reason);

  return jsonb_build_object('ok', true, 'sent', n, 'audience', a);
end $function$;

create or replace function public.svc_admin_points(
  p_provider uuid, p_points integer, p_note text default null, p_reason text default null
) returns jsonb language plpgsql security definer set search_path to 'public', 'pg_temp'
as $function$
declare p public.svc_providers; before_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_admin();
  select to_jsonb(x) into before_row from public.svc_providers x where x.id = p_provider;
  perform public.svc_discipline(p_provider, 'manual', p_points, null, p_note, auth.uid());
  select * into p from public.svc_providers where id = p_provider;
  perform public.svc_audit_write('points_manual','provider',p_provider::text,before_row,to_jsonb(p),
    coalesce(p_reason, p_note));
  return to_jsonb(p);
end $function$;

create or replace function public.svc_provider_detail(p_provider uuid)
returns jsonb language plpgsql stable security definer set search_path to 'public', 'pg_temp'
as $function$
declare res jsonb; uid uuid := auth.uid(); agreed boolean; is_self boolean; is_admin boolean; prow jsonb;
begin
  is_self := exists (select 1 from public.svc_providers p where p.id = p_provider and p.user_id = uid);
  is_admin := public.svc_is_admin();

  select exists (select 1 from public.svc_orders o
                  where o.resident_id = uid and o.provider_id = p_provider
                    and o.status in ('agreed','on_way','arrived','started','provider_done','completed')) into agreed;

  select to_jsonb(pp) into prow from public.svc_public_providers pp where pp.id = p_provider;
  if prow is null and (is_self or is_admin) then
    select to_jsonb(x) into prow from public.svc_providers x where x.id = p_provider;
  end if;

  if prow is null then
    raise exception 'المزّود مش موجود أو لسه مش موثّق' using errcode = 'P0001';
  end if;

  res := jsonb_build_object(
    'provider', prow,
    'services', coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'name',s.name_ar,'price_min',ps.price_min,'price_max',ps.price_max))
                 from public.svc_provider_services ps join public.svc_services s on s.id = ps.service_id
                 where ps.provider_id = p_provider and ps.is_active), '[]'::jsonb),
    'hours', coalesce((select jsonb_agg(jsonb_build_object('weekday',h.weekday,'from',h.from_time,'to',h.to_time,'is_off',h.is_off) order by h.weekday)
                 from public.svc_provider_hours h where h.provider_id = p_provider), '[]'::jsonb),
    'reviews', coalesce((select jsonb_agg(jsonb_build_object('id',r.id,'stars',r.stars,'tags',r.tags,'comment',r.comment,
                 'reply',r.provider_reply,'created_at',r.created_at,'resident',r.resident_name) order by r.created_at desc)
                 from public.svc_public_reviews r where r.provider_id = p_provider limit 10), '[]'::jsonb),
    'offers', coalesce((select jsonb_agg(jsonb_build_object('id',of.id,'title',of.title,'body',of.body,'type',of.discount_type,'value',of.value,'ends_at',of.ends_at))
                 from public.svc_offers of where of.provider_id = p_provider and of.is_active
                   and (of.ends_at is null or of.ends_at > now())), '[]'::jsonb),
    'phone', case when (agreed or is_self or is_admin)
                  then (select phone from public.svc_providers where id = p_provider) else null end
  );
  return res;
end $function$;

create or replace function public.svc_admin_user_set(
  p_user uuid, p_block boolean default null, p_role text default null,
  p_admin_level text default null, p_note text default null, p_reason text default null
) returns jsonb language plpgsql security definer set search_path to 'public', 'pg_temp'
as $function$
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if p_block is not null or p_role is not null then perform svc_require_permission('users.block'); end if;
  if p_admin_level is not null then perform svc_require_permission('users.roles'); end if;

  if p_block is not null then
    update svc_profiles set is_blocked = p_block, updated_at = now() where user_id = p_user;
    update auth.users
       set banned_until = case when p_block then 'infinity'::timestamptz else null end
     where id = p_user;
  end if;
  if p_role is not null then
    update svc_profiles set role = p_role, updated_at = now() where user_id = p_user;
  end if;
  if p_admin_level is not null then
    if p_admin_level = 'none' then
      delete from svc_admins where user_id = p_user;
      update svc_profiles set role = 'resident' where user_id = p_user and role = 'admin';
    else
      insert into svc_admins(user_id, level, created_by) values (p_user, p_admin_level, auth.uid())
      on conflict (user_id) do update set level = excluded.level;
      update svc_profiles set role = 'admin', updated_at = now() where user_id = p_user;
    end if;
  end if;
  insert into svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'admin:user_set', 'svc_profiles', p_user::text,
          jsonb_build_object('block', p_block, 'role', p_role, 'admin_level', p_admin_level, 'note', p_note));
  return jsonb_build_object('ok', true, 'user_id', p_user,
    'is_blocked', (select is_blocked from svc_profiles where user_id = p_user),
    'role', (select role from svc_profiles where user_id = p_user),
    'admin_level', (select level from svc_admins where user_id = p_user));
end $function$;

create or replace function public.svc_admin_user_set_test(
  p_user uuid, p_is_test boolean, p_reason text default null
) returns jsonb language plpgsql security definer set search_path to 'public', 'pg_temp'
as $function$
declare before_row jsonb; after_row jsonb;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  perform public.svc_require_permission('users.block');
  if p_user is null then raise exception 'المستخدم مطلوب' using errcode = 'P0001'; end if;

  select to_jsonb(x) into before_row from public.svc_profiles x where x.user_id = p_user;
  if before_row is null then raise exception 'المستخدم مش موجود' using errcode = 'P0001'; end if;

  if coalesce(p_is_test, false) then
    update public.svc_profiles set is_test = true, is_blocked = true, updated_at = now()
     where user_id = p_user returning to_jsonb(svc_profiles) into after_row;
    update auth.users set banned_until = 'infinity'::timestamptz where id = p_user;
  else
    update public.svc_profiles set is_test = false, updated_at = now()
     where user_id = p_user returning to_jsonb(svc_profiles) into after_row;
  end if;

  perform public.svc_audit_write('user_set_test', 'profile', p_user::text, before_row, after_row, p_reason);

  return jsonb_build_object('ok', true, 'user_id', p_user,
    'is_test', (select is_test from public.svc_profiles where user_id = p_user),
    'is_blocked', (select is_blocked from public.svc_profiles where user_id = p_user));
end $function$;

revoke all on function public.svc_admin_user_set_test(uuid, boolean, text) from public;
grant execute on function public.svc_admin_user_set_test(uuid, boolean, text) to authenticated;
