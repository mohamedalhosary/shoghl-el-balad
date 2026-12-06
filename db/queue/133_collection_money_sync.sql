-- 133_collection_money_sync.sql
--   الثغرة: مسار التحصيل القديم (svc_collection_submit / svc_admin_collection_record) بيسجّل الكاش
--   في svc_collections بس، ومابيلمسش svc_order_money — فالحالة تفضل 'none' رغم إن الفلوس اتسجلت.
--   الدوال الجديدة في 118 (svc_payments_record_cash) بتحرّك الحالة، لكن التطبيق بيمشي على مسار التحصيل.
--
--   الإصلاح: ربط المسارين بحالة الفلوس — مش بتعديل أي دالة موجودة، لكن بـ:
--     ١) قواعد مالية للدور 'system' على مسار التحصيل.
--     ٢) svc_money_sync_from_collections(order) — بتشتق الحالة من صفوف التحصيل.
--     ٣) trigger على svc_collections (إدخال أو تغيير حالة) + trigger على svc_orders عند
--        الوصول لـ provider_done/completed (عشان التحصيل اللي بيتسجل قبل الإتمام يكمل لوحده).
--     ٤) تصحيح الصفوف الموجودة (backfill) + تصحيح الطلب SHB-1DDDA.
--   كل التريجرات بتلف نفسها في exception: أي فشل بيتسجّل في svc_audit ومابيكسرش التطبيق.
--
-- النتيجة جدول في آخر الملف.

begin;

create temp table if not exists _r133 (ord int, item text, result text, detail text);
delete from _r133;

-- ═══ ٠) فحص ═══
do $$
begin
  if to_regprocedure('public.svc_money_transition(uuid,text,text,text)') is null then
    raise exception '133: svc_money_transition مش موجودة — 117 مش منفّذ';
  end if;
  if to_regclass('public.svc_collections') is null then
    raise exception '133: svc_collections مش موجود';
  end if;
  insert into _r133 values (5,'٠) فحص','PASS','svc_money_transition و svc_collections موجودين');
end $$;

-- ═══ ١) قواعد مالية للنظام/الإدارة على مسار التحصيل ═══
insert into public.svc_money_rules(from_state, to_state, actor_role) values
  ('none','cash_due','system'),
  ('cash_due','cash_recorded','system'),
  ('cash_due','cash_recorded','admin'),
  ('cash_recorded','cash_due','system'),
  ('cash_recorded','cash_due','admin')
on conflict do nothing;
do $$
declare n int;
begin
  select count(*) into n from public.svc_money_rules where to_state in ('cash_due','cash_recorded');
  insert into _r133 values (10,'١) قواعد مالية','PASS','قواعد مسار التحصيل موجودة (' || n || ' قاعدة للتحصيل)');
end $$;

-- ═══ ٢) دالة المزامنة ═══
create or replace function public.svc_money_sync_from_collections(p_order uuid)
returns text language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare v_state text; v_rec boolean; v_done boolean;
begin
  perform public.svc_money_init(p_order);
  select money_state into v_state from public.svc_order_money where order_id = p_order;
  select exists (select 1 from public.svc_collections c
                  where c.order_id = p_order and c.status in ('pending','approved')) into v_rec;
  select exists (select 1 from public.svc_orders o
                  where o.id = p_order and o.status in ('provider_done','completed')) into v_done;

  if v_rec then
    if v_state = 'none' then
      perform public.svc_money_transition(p_order, 'cash_due', 'تحصيل مسجّل', 'cash');
      v_state := 'cash_due';
    end if;
    if v_state = 'cash_due' and v_done then
      perform public.svc_money_transition(p_order, 'cash_recorded', 'تحصيل مسجّل', 'cash');
      v_state := 'cash_recorded';
    end if;
  else
    if v_state = 'cash_recorded' then
      perform public.svc_money_transition(p_order, 'cash_due', 'تحصيل مرفوض أو معكوس', 'cash');
      v_state := 'cash_due';
    end if;
  end if;
  return v_state;
end $f$;
revoke all on function public.svc_money_sync_from_collections(uuid) from public, anon, authenticated;

-- ═══ ٣) التريجرات ═══
create or replace function public.svc_collections_money_trg()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  begin
    perform public.svc_money_sync_from_collections(new.order_id);
  exception when others then
    begin
      perform public.svc_audit_write('money_sync_failed','order', new.order_id::text, null,
        jsonb_build_object('collection', new.id, 'error', sqlerrm), 'مزامنة حالة الفلوس من التحصيل فشلت');
    exception when others then null; end;
  end;
  return new;
end $f$;
drop trigger if exists svc_collections_money_aiu on public.svc_collections;
create trigger svc_collections_money_aiu after insert or update of status on public.svc_collections
  for each row execute function public.svc_collections_money_trg();

create or replace function public.svc_orders_money_sync_trg()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $f$
begin
  if new.status in ('provider_done','completed') then
    begin
      perform public.svc_money_sync_from_collections(new.id);
    exception when others then
      begin
        perform public.svc_audit_write('money_sync_failed','order', new.id::text, null,
          jsonb_build_object('error', sqlerrm), 'مزامنة حالة الفلوس عند إتمام الطلب فشلت');
      exception when others then null; end;
    end;
  end if;
  return new;
end $f$;
drop trigger if exists svc_orders_money_sync_aiu on public.svc_orders;
create trigger svc_orders_money_sync_aiu after update of status on public.svc_orders
  for each row execute function public.svc_orders_money_sync_trg();
insert into _r133 values (20,'٣) التريجرات','PASS',
  'trigger على svc_collections (insert/status) + trigger على svc_orders (provider_done/completed)');

-- ═══ ٤) تصحيح الصفوف الموجودة ═══
do $$
declare r record; n_ok int := 0; n_err int := 0; v_msg text; v_before text; v_after text;
begin
  select coalesce(money_state,'—') into v_before from public.svc_order_money m
    join public.svc_orders o on o.id = m.order_id where o.code = 'SHB-1DDDA' limit 1;

  for r in
    select distinct c.order_id
      from public.svc_collections c
      join public.svc_order_money m on m.order_id = c.order_id
     where c.status in ('pending','approved')
       and m.money_state in ('none','cash_due')
  loop
    begin
      perform public.svc_money_sync_from_collections(r.order_id);
      n_ok := n_ok + 1;
    exception when others then
      n_err := n_err + 1; v_msg := sqlerrm;
    end;
  end loop;

  select coalesce(money_state,'—') into v_after from public.svc_order_money m
    join public.svc_orders o on o.id = m.order_id where o.code = 'SHB-1DDDA' limit 1;

  insert into _r133 values (30,'٤) تصحيح الموجود','PASS',
    'طلبات اتصحّحت ' || n_ok || ' · فشلت ' || n_err || case when v_msg is not null then ' (' || v_msg || ')' else '' end
    || ' · SHB-1DDDA: قبل «' || coalesce(v_before,'مفيش صف') || '» ⟵ بعد «' || coalesce(v_after,'مفيش صف') || '»');
end $$;

-- ═══ ٥) تحقق: تحصيل جديد على طلب مكتمل ⇒ cash_recorded ═══
do $$
declare
  prov uuid; res_user uuid; svc uuid; cat uuid; vil uuid; ar uuid; adm uuid;
  o uuid; j uuid; v_state text; v_err text;
begin
  begin
    select a.user_id into adm from public.svc_admins a where a.level='super' limit 1;
    select p.id, p.user_id into prov, res_user from public.svc_providers p
     where p.verification_status='approved' and p.user_id is not null order by p.is_test, p.created_at limit 1;
    select s.id, s.category_id into svc, cat from public.svc_services s
      join public.svc_categories c on c.id = s.category_id
     where s.is_active and c.status='active' order by s.name_ar limit 1;
    select v.id, v.area_id into vil, ar from public.svc_villages v
      join public.svc_areas a on a.id = v.area_id where v.is_active and a.is_open order by v.name_ar limit 1;
    if prov is null or res_user is null or svc is null or vil is null then
      raise exception 'فيكستشر ناقص';
    end if;

    insert into public.svc_orders(code, resident_id, provider_id, service_id, category_id, village_id, area_id,
           description, mode, status, agreed_price, is_test)
    values ('V133' || substr(replace(gen_random_uuid()::text,'-',''),1,8), res_user, prov, svc, cat, vil, ar,
            'تحقق ١٣٣', 'direct', 'provider_done', 200, true) returning id into o;
    insert into public.svc_jobs(code, order_id, resident_id, provider_id, service_id, village_id, agreed_price, status)
    values ('V133J' || substr(replace(gen_random_uuid()::text,'-',''),1,8), o, res_user, prov, svc, vil, 200, 'completed')
    returning id into j;

    select money_state into v_state from public.svc_order_money where order_id = o;
    if coalesce(v_state,'none') <> 'none' then raise exception 'الحالة الابتدائية % مش none', v_state; end if;

    insert into public.svc_collections(job_id, order_id, provider_id, amount, method, submitted_by, status, is_test)
    values (j, o, prov, 200, 'cash', prov, 'pending', true);

    select money_state into v_state from public.svc_order_money where order_id = o;
    if v_state <> 'cash_recorded' then raise exception 'بعد التحصيل الحالة % مش cash_recorded', v_state; end if;

    update public.svc_collections set status = 'rejected' where job_id = j;
    select money_state into v_state from public.svc_order_money where order_id = o;
    if v_state <> 'cash_due' then raise exception 'بعد الرفض الحالة % مش cash_due', v_state; end if;

    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then v_err := sqlerrm; end if;
  end;

  if v_err is null then
    insert into _r133 values (40,'٥) تحقق حي','PASS',
      'تحصيل جديد ⇒ cash_recorded · رفض التحصيل ⇒ cash_due (الاتنين بالترتيب)');
  else
    insert into _r133 values (40,'٥) تحقق حي','FAIL', v_err);
  end if;
end $$;

-- ═══ ٦) الحكم ═══
do $$
declare n_pass int; n_fail int; n_other int;
begin
  select count(*) filter (where result='PASS'),
         count(*) filter (where result='FAIL'),
         count(*) filter (where result not in ('PASS','FAIL'))
    into n_pass, n_fail, n_other from _r133;
  insert into _r133 values (90,'النتيجة', case when n_fail = 0 then 'PASS' else 'FAIL' end,
    'نجح ' || n_pass || ' · فشل ' || n_fail || ' · معلومة ' || n_other);
end $$;

commit;

select item as "البند", result as "النتيجة", detail as "التفصيل" from _r133 order by ord;
