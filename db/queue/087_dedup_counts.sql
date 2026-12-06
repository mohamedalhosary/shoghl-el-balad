-- 087: مين مربوط بالمناطق المكرّرة الأربعة (تقرير بس، مفيش تغيير بيانات)
-- المكرّرون: مركز فاقوس / مدينة فاقوس / مركز أبو حماد / مدينة الزقازيق
drop table if exists _dedup_counts;
create temp table _dedup_counts(tbl text, col text, n bigint);

do $$
declare r record; c bigint; q text;
begin
  for r in
    select table_name, column_name
      from information_schema.columns
     where table_schema = 'public'
       and table_name like 'svc\_%'
       and column_name in ('area_id', 'village_id')
  loop
    if r.column_name = 'area_id' then
      q := format(
        'select count(*) from public.%I t where t.area_id in (select id from public.svc_areas where slug in (%L,%L,%L,%L))',
        r.table_name, 'faqous-markaz', 'faqous-city', 'abu-hammad-markaz', 'zagazig-city');
    else
      q := format(
        'select count(*) from public.%I t where t.village_id in (select v.id from public.svc_villages v where v.area_id in (select id from public.svc_areas where slug in (%L,%L,%L,%L)))',
        r.table_name, 'faqous-markaz', 'faqous-city', 'abu-hammad-markaz', 'zagazig-city');
    end if;
    execute q into c;
    if c > 0 then
      insert into _dedup_counts values (r.table_name, r.column_name, c);
    end if;
  end loop;
end $$;

select tbl, col, n from _dedup_counts order by n desc;
