-- 131_catalog_dedupe.sql
--   أ) تنظيف أسماء الخدمات المكرّرة: مقارنة كل صف (id · عدد الطلبات · عدد ربط المزوّدين · is_active)،
--      والقرار: دمج في الصف اللي عليه شغل، تعطيل التاني، والحذف للفاضي بس (بلا طلبات وبلا ربط مزوّدين).
--      لو الصفين في تصنيفين مختلفين → مفيش أي لمس، البند بيتسجّل «محتاج قرارك».
--   ب) تقرير الـ٧ طلبات اللي بروفايل عميلها بلا مكان: أثرها الحقيقي (هل بتظهر للعميل في قايمته؟).
--   ج) تقرير: هل القاعدة بتسمح أصلًا ببروفايل بلا مكان (قيود الأعمدة + trigger + دالة التسجيل).
--
-- مفيش create or replace لأي دالة. مفيش أي لمس للفلوس (svc_orders.service_id وربط المزوّدين بس).
-- النتيجة جدول في آخر الملف.

begin;

create temp table if not exists _r131 (ord int, item text, decision text, result text, detail text);
delete from _r131;

-- ═══ أ) الأسماء المكرّرة ═══
do $$
declare
  g record; v_id uuid; v_cat uuid; v_act boolean; v_ord int; v_ps int; v_w int;
  v_best uuid; v_best_w int; v_best_name text; v_details text; v_actions text;
  v_err text; v_deleted boolean; v_ord2 int; v_ps2 int; v_n int := 0;
begin
  for g in
    select btrim(name_ar) as nm, array_agg(id order by id::text) as ids, count(*) as c,
           count(distinct category_id) as ncats
      from public.svc_services
     where name_ar is not null and btrim(name_ar) <> ''
     group by btrim(name_ar)
    having count(*) > 1
     order by 1
  loop
    v_n := v_n + 1;
    v_details := ''; v_actions := ''; v_best := null; v_best_w := -1; v_err := null;

    foreach v_id in array g.ids loop
      select category_id, is_active into v_cat, v_act from public.svc_services where id = v_id;
      select count(*) into v_ord from public.svc_orders where service_id = v_id;
      select count(*) into v_ps  from public.svc_provider_services where service_id = v_id;
      v_w := v_ord * 100 + v_ps * 10 + case when coalesce(v_act,false) then 1 else 0 end;
      v_details := v_details || v_id || ' [طلبات ' || v_ord || ' · مزوّدين ' || v_ps || ' · '
                   || case when coalesce(v_act,false) then 'مفعّل' else 'موقوف' end || '] · ';
      if v_w > v_best_w then v_best_w := v_w; v_best := v_id; end if;
    end loop;

    if g.ncats > 1 then
      insert into _r131 values (100 + v_n, 'زوج: «' || g.nm || '»', 'محتاج قرارك', 'SKIP',
        'نفس الاسم في ' || g.ncats || ' تصنيفات مختلفة — مش تكرار واضح، مالمستش حاجة · ' || v_details);
      continue;
    end if;

    foreach v_id in array g.ids loop
      continue when v_id = v_best;

      -- ١) ربط المزوّدين: امسح المكرر لنفس المزوّد وبعدين انقل الباقي
      begin
        delete from public.svc_provider_services t
         where t.service_id = v_id
           and exists (select 1 from public.svc_provider_services k
                        where k.provider_id = t.provider_id and k.service_id = v_best);
        update public.svc_provider_services set service_id = v_best where service_id = v_id;
      exception when others then v_err := sqlerrm; end;

      -- ٢) الطلبات
      begin
        update public.svc_orders set service_id = v_best, updated_at = now() where service_id = v_id;
      exception when others then v_err := coalesce(v_err,'') || ' | ' || sqlerrm; end;

      -- ٣) فاضي؟ امسح. وإلا عطّل.
      select count(*) into v_ord2 from public.svc_orders where service_id = v_id;
      select count(*) into v_ps2  from public.svc_provider_services where service_id = v_id;
      v_deleted := false;
      if v_ord2 = 0 and v_ps2 = 0 then
        begin
          delete from public.svc_services where id = v_id;
          v_deleted := true;
        exception when others then v_err := coalesce(v_err,'') || ' | الحذف: ' || sqlerrm; end;
      end if;
      if not v_deleted then
        update public.svc_services set is_active = false where id = v_id;
        v_actions := v_actions || 'عطّلت ' || v_id || ' (بعد النقل: طلبات ' || v_ord2 || ' · مزوّدين ' || v_ps2 || ') · ';
      else
        v_actions := v_actions || 'مسحت ' || v_id || ' (فاضي) · ';
      end if;

      begin
        perform public.svc_audit_write('catalog_dedupe','svc_services', v_id::text,
          jsonb_build_object('service_id', v_id, 'name', g.nm),
          jsonb_build_object('service_id', v_best, 'deleted', v_deleted),
          'دمج خدمة مكرّرة في ' || v_best::text);
      exception when others then null; end;
    end loop;

    insert into _r131 values (100 + v_n, 'زوج: «' || g.nm || '»', 'دمج في ' || v_best, 'PASS',
      v_details || ' ⟵ ' || v_actions || case when v_err is not null then ' · تنبيه: ' || v_err else '' end);
  end loop;

  if v_n = 0 then
    insert into _r131 values (100,'أ) الأسماء المكرّرة','—','PASS','مفيش أي اسم مكرّر');
  end if;
exception when others then
  insert into _r131 values (199,'أ) الأسماء المكرّرة','—','FAIL', sqlerrm);
end $$;

-- ═══ ب) أثر الطلبات اللي بلا مكان ═══
do $$
declare
  n int := 0; v_row record; v_in int; v_seen text := ''; v_res uuid; v_test int := 0;
begin
  select count(*) into n from public.svc_orders where area_id is null;
  select count(*) into v_test from public.svc_orders where area_id is null and coalesce(is_test,false);

  for v_row in
    select o.id, o.code, o.status, o.resident_id, coalesce(m.money_state,'—') as ms
      from public.svc_orders o
      left join public.svc_order_money m on m.order_id = o.id
     where o.area_id is null
     order by o.created_at
     limit 12
  loop
    v_in := null;
    begin
      perform set_config('request.jwt.claims',
        json_build_object('sub', v_row.resident_id::text,'role','authenticated')::text, true);
      select count(*) into v_in
        from jsonb_array_elements(public.svc_my_orders('resident', 100)) e
       where (e->>'id')::uuid = v_row.id;
    exception when others then v_in := null; end;
    v_seen := v_seen || v_row.code || ' [' || v_row.status || ' · فلوس ' || v_row.ms || ' · '
              || case when v_in is null then 'الفحص فشل' when v_in > 0 then 'ظاهر للعميل' else 'مش ظاهر للعميل' end
              || '] · ';
  end loop;

  insert into _r131 values (200,'ب) طلبات بلا مكان','—','معلومة',
    'العدد الحالي ' || n || ' (منهم تجريبي ' || v_test || ') · ' || coalesce(nullif(v_seen,''),'مفيش'));
exception when others then
  insert into _r131 values (200,'ب) طلبات بلا مكان','—','FAIL', sqlerrm);
end $$;

-- ═══ ج) هل القاعدة بتسمح ببروفايل بلا مكان؟ ═══
do $$
declare v_cols text; v_trg text; v_fn text; v_n int; v_null text;
begin
  select string_agg(column_name || '=' || is_nullable, ', ' order by column_name) into v_cols
    from information_schema.columns
   where table_schema = 'public' and table_name = 'svc_profiles'
     and column_name in ('village_id','area_id','governorate_id');

  select coalesce(string_agg(t.tgname || ' → ' || p.proname, ', '), 'مفيش') into v_trg
    from pg_trigger t
    join pg_class c on c.oid = t.tgrelid
    join pg_proc p on p.oid = t.tgfoid
    join pg_namespace n2 on n2.oid = c.relnamespace
   where n2.nspname = 'public' and c.relname = 'svc_profiles' and not t.tgisinternal;

  select coalesce(string_agg(p.proname || case when p.prosrc like '%village_id%' then ' (بتكتب مكان)' else ' (بلا مكان)' end, ', '), 'مش موجودة')
    into v_fn
    from pg_proc p join pg_namespace n2 on n2.oid = p.pronamespace
   where n2.nspname = 'public' and p.proname in ('svc_ensure_profile','svc_signup','handle_new_user','svc_handle_new_user');

  select count(*) into v_n from public.svc_profiles
   where (select count(*) from information_schema.columns c2
           where c2.table_schema='public' and c2.table_name='svc_profiles' and c2.column_name='village_id') > 0
     and village_id is null;

  insert into _r131 values (300,'ج) بروفايل بلا مكان','—','معلومة',
    'أعمدة المكان: ' || coalesce(v_cols,'مش موجودة') || ' · trigger على svc_profiles: ' || v_trg
    || ' · دالة التسجيل: ' || v_fn || ' · بروفايلات بلا قرية: ' || v_n);
exception when others then
  insert into _r131 values (300,'ج) بروفايل بلا مكان','—','FAIL', sqlerrm);
end $$;

-- ═══ د) الحكم ═══
do $$
declare n_pass int; n_fail int; n_other int;
begin
  select count(*) filter (where result='PASS'),
         count(*) filter (where result='FAIL'),
         count(*) filter (where result not in ('PASS','FAIL'))
    into n_pass, n_fail, n_other from _r131;
  insert into _r131 values (900,'النتيجة','—', case when n_fail = 0 then 'PASS' else 'FAIL' end,
    'نجح ' || n_pass || ' · فشل ' || n_fail || ' · معلومة/متخطّى ' || n_other);
end $$;

commit;

select item as "البند", decision as "القرار", result as "النتيجة", detail as "التفصيل"
  from _r131 order by ord;
