-- 088: دمج المناطق المكرّرة الأربعة في المناطق النضيفة ثم حذفها — ترانزاكشن واحدة
-- فاقوس: faqous-markaz + faqous-city → seed-d5b81450fd (فاقوس)
-- أبو حماد: abu-hammad-markaz → seed-084cf58eb7 (أبو حماد)
-- الزقازيق: zagazig-city → seed-7f49d8870d (الزقازيق)
begin;

create temp table _area_map(dup_slug text primary key, clean_slug text not null, dup_id uuid, clean_id uuid);
insert into _area_map(dup_slug, clean_slug) values
  ('faqous-markaz', 'seed-d5b81450fd'),
  ('faqous-city', 'seed-d5b81450fd'),
  ('abu-hammad-markaz', 'seed-084cf58eb7'),
  ('zagazig-city', 'seed-7f49d8870d');

update _area_map m set dup_id = a.id from public.svc_areas a where a.slug = m.dup_slug;
update _area_map m set clean_id = a.id from public.svc_areas a where a.slug = m.clean_slug;

-- لازم كل الأربعة موجودين والثلاثة النضيفين موجودين
do $$
declare n int;
begin
  select count(*) into n from _area_map where dup_id is null or clean_id is null;
  if n > 0 then
    raise exception 'خريطة الدمج ناقصة (% صفوف مش متطابقة)', n;
  end if;
end $$;

-- ١) القرى اللي أبوها منطقة مكرّرة تتنقل للمنطقة النضيفة
update public.svc_villages v
   set area_id = m.clean_id
  from _area_map m
 where v.area_id = m.dup_id;

-- ٢) كل عمود area_id في جداول حقيقية (مش views) يتحدّث
do $$
declare r record;
begin
  for r in
    select c.table_name
      from information_schema.columns c
      join information_schema.tables t
        on t.table_schema = c.table_schema and t.table_name = c.table_name
     where c.table_schema = 'public'
       and c.column_name = 'area_id'
       and c.table_name like 'svc\_%'
       and t.table_type = 'BASE TABLE'
       and c.table_name <> 'svc_areas'
  loop
    execute format(
      'update public.%I t set area_id = m.clean_id from _area_map m where t.area_id = m.dup_id',
      r.table_name);
  end loop;
end $$;

-- ٣) حذف الأربعة المكرّرين
delete from public.svc_areas a using _area_map m where a.id = m.dup_id;

commit;

-- تحقق: الأعداد + البحث
select 'مراكز' as level, count(*) as n from public.svc_areas where kind = 'markaz'
union all select 'مدن', count(*) from public.svc_areas where kind = 'city'
union all select 'قرى', count(*) from public.svc_villages where kind = 'village'
union all select 'عزب', count(*) from public.svc_villages where kind = 'izba'
union all select 'مناطق كلها', count(*) from public.svc_areas;
