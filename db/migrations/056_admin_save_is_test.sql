-- 056_admin_save_is_test.sql
-- ملاحظة وكيل اللوحة (6 ديسمبر 2026): svc_admin_category_save و svc_admin_service_save كانوا بيتجاهلوا p.is_test.
-- الإصلاح: is_test يتسجّل زي ما بييجي (والافتراضي false)، مع قاعدة المالك: أي صف اختبار لازم is_test=true.
-- نفس التوقيع ونفس شكل الرجوع — مفيش أي عقد اتغير.
begin;

create or replace function public.svc_admin_category_save(p jsonb, p_reason text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare c public.svc_categories; lbl text; st text; hid boolean; act boolean;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  lbl := lower(btrim(coalesce(p->>'status','')));

  if coalesce(p->>'id','') <> '' then
    select * into c from public.svc_categories where id = (p->>'id')::uuid;
    if c.id is null then raise exception 'القسم مش موجود' using errcode='P0001'; end if;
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
    hid := lbl in ('hidden','archived');
    act := lbl <> 'archived';
    insert into public.svc_categories(slug, name_ar, icon, color, sort, status, parent_id, description_ar,
                                     image_url, is_hidden, is_active, is_test)
    values (coalesce(p->>'slug','cat-'||substr(gen_random_uuid()::text,1,6)), p->>'name', p->>'icon', p->>'color',
            coalesce((p->>'sort')::int,100), st,
            nullif(p->>'parent_id','')::uuid, p->>'description', p->>'image_url', hid, act,
            coalesce((p->>'is_test')::boolean, false))
    returning * into c;
  end if;
  if c.id is null then raise exception 'القسم مش موجود' using errcode='P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'category_save','category',c.id::text,p);
  return to_jsonb(c);
end $$;

create or replace function public.svc_admin_service_save(p jsonb, p_reason text default null)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare s public.svc_services;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if coalesce(p->>'id','') <> '' then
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
    insert into public.svc_services(category_id, slug, name_ar, icon, needs_license, sort, description_ar, image_url, is_test)
    values ((p->>'category_id')::uuid, coalesce(p->>'slug','svc-'||substr(gen_random_uuid()::text,1,6)),
            p->>'name', p->>'icon', coalesce((p->>'needs_license')::boolean,false), coalesce((p->>'sort')::int,100),
            p->>'description', p->>'image_url', coalesce((p->>'is_test')::boolean, false))
    returning * into s;
  end if;
  if s.id is null then raise exception 'الخدمة مش موجودة' using errcode='P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'service_save','service',s.id::text,p);
  return to_jsonb(s);
end $$;

commit;
