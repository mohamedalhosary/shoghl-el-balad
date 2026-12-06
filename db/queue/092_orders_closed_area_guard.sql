-- 092_orders_closed_area_guard.sql — منع إنشاء طلب جديد في منطقة مقفولة
-- قرار محمد: المنطقة المقفولة مفيهاش مزوّدين، فالطلب بيدخل فراغ ومحدش بيرد عليه.
-- التريجر على `svc_orders` قبل الإدخال بس — **الطلبات الموجودة قبل القفل مش بتتأثر**.
--
-- بيتخطى: الجلسات بدون مستخدم (service_role والوظايف الداخلية) والأدمن.

begin;

create or replace function public.svc_orders_area_open_trg()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_area uuid;
  v_open boolean;
  v_found boolean := false;
begin
  if auth.uid() is null or public.svc_is_admin() then
    return new;
  end if;

  v_area := new.area_id;
  if v_area is null and new.village_id is not null then
    select x.area_id into v_area from public.svc_villages x where x.id = new.village_id;
  end if;
  if v_area is null then
    return new;
  end if;

  select a.is_open into v_open from public.svc_areas a where a.id = v_area;
  if found then
    v_found := true;
  else
    -- لو اللي جاي في area_id كان قرية/عزبة، بنجيب مركزها
    select a.is_open into v_open
      from public.svc_villages x join public.svc_areas a on a.id = x.area_id
     where x.id = v_area;
    if found then v_found := true; end if;
  end if;

  if v_found and v_open is false then
    raise exception 'المنطقة دي لسه مش مفتوحة، هتفتح قريب. سجّل اهتمامك وهنبلغك أول ما مزوّدين يشتغلوا فيها.'
      using errcode = 'P0001';
  end if;

  return new;
end $function$;

drop trigger if exists svc_orders_area_open on public.svc_orders;
create trigger svc_orders_area_open before insert on public.svc_orders
  for each row execute function public.svc_orders_area_open_trg();

commit;
