-- =====================================================================
-- 148_jobs_phone_leak_and_provider_block.sql
--  (أ) سدّ تسريب أرقام الموبايل: svc_job_listings مقروء لـanon وفيه phone
--  (ب) فلتر «المزوّد المحظور» الحقيقي (على svc_profiles مش svc_providers)
--  (ج) فحص عام: كل جدول مقروء لـanon × الأعمدة اللي شبه بيانات شخصية
--
-- ملاحظات:
--  • `svc_providers` مفيهاش عمود is_blocked — اللي موجود user_id و phone.
--    ففلتر 146 كان بيعدّي من غير ما يفلتر أي حاجة (وده اللي شوفته في الأرقام
--    16 = 16). هنا بقى بيقرا من svc_profiles.is_blocked عن طريق user_id.
--  • `svc_job_listings.phone` عمود نصي مباشر، والجدول مقروء لـanon —
--    يعني رقم أي حد ناشر إعلان شغل مكشوف لأي زائر. بنسحب anon من الجدول
--    ونعرض view من غير الأعمدة دي.
--  • مفيش دالة موجودة اتلمست. آمن للتشغيل أكثر من مرة.
-- =====================================================================

begin;

-- ---------------------------------------------------------------- (ب) فلتر الحظر الحقيقي
do $$
declare
  v_has_deleted boolean;
  v_sql text;
begin
  select exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_profiles'
                    and column_name='deleted_at') into v_has_deleted;

  v_sql := $v$create or replace view public.svc_public_providers as
  select p.id, p.display_name, p.headline, p.bio, p.years_experience,
         p.category_id, c.slug as category_slug, c.name_ar as category_name,
         p.village_id, v.name_ar as village_name, a.name_ar as area_name,
         g.name_ar as governorate_name,
         p.rating_avg, p.rating_count, p.completed_orders, p.discipline_points,
         p.travel_fee, p.is_available, p.is_featured, p.avatar_url, p.is_test,
         case when p.discipline_points >= 90 then 'committed'
              when p.discipline_points >= 70 then 'normal'
              when p.discipline_points >= 50 then 'warning' else 'suspended' end as badge
    from svc_providers p
    left join public.svc_profiles pr on pr.user_id = p.user_id
    left join svc_categories c on c.id = p.category_id
    left join svc_villages v on v.id = p.village_id
    left join svc_areas a on a.id = v.area_id
    left join svc_governorates g on g.id = a.governorate_id
   where p.verification_status = 'approved'
     and not coalesce(pr.is_blocked, false)
     __DELETED__
     and not (p.is_test and coalesce((select s.hide_test_data from svc_settings s where s.id = 1), false))$v$;

  if v_has_deleted then
    v_sql := replace(v_sql, '__DELETED__', 'and pr.deleted_at is null');
  else
    v_sql := replace(v_sql, '__DELETED__', '');
  end if;

  execute v_sql;
end $$;

comment on view public.svc_public_providers is
  'عرض عام بصلاحية المالك: أعمدة عامة بس، ويفلتر approved + المحظورين (svc_profiles.is_blocked عن طريق user_id) + المحذوفين + بيانات الاختبار. ممنوع تحويله لـsecurity_invoker — anon مالوش صلاحية على الجداول الأساسية.';

-- ---------------------------------------------------------------- (أ) view للوظائف من غير phone
do $$
declare
  v_cols text;
  v_where text := 'true';
  v_sql  text;
begin
  -- كل الأعمدة ما عدا أي عمود بيوصل لوسيلة تواصل
  select string_agg(quote_ident(a.attname), ', ' order by a.attnum) into v_cols
    from pg_attribute a
   where a.attrelid = 'public.svc_job_listings'::regclass
     and a.attnum > 0 and not a.attisdropped
     and a.attname !~* '(phone|mobile|whatsapp|contact|email|national_id)';

  if v_cols is null then
    raise exception 'مش لاقي أعمدة في svc_job_listings';
  end if;

  -- فلتر الصفوف: بيانات الاختبار والمنتهية بس (من غير ما نغيّر منطق الحالة)
  if exists (select 1 from information_schema.columns
              where table_schema='public' and table_name='svc_job_listings' and column_name='is_test') then
    v_where := v_where || ' and not is_test';
  end if;
  if exists (select 1 from information_schema.columns
              where table_schema='public' and table_name='svc_job_listings' and column_name='expires_at') then
    v_where := v_where || ' and (expires_at is null or expires_at > now())';
  end if;

  v_sql := format('create or replace view public.svc_public_jobs as select %s from public.svc_job_listings where %s',
                  v_cols, v_where);
  execute v_sql;

  execute format('comment on view public.svc_public_jobs is %L',
    'نسخة عامة من إعلانات العمل بدون أي عمود تواصل (phone/واتساب/إيميل). الرقم بيتفتح للمستخدم المسجل من شاشة التفاصيل بس.');
end $$;

-- اسحب القراءة العامة من الجدول الأصلي
revoke select on public.svc_job_listings from anon;
grant select on public.svc_public_jobs to anon, authenticated;

commit;

-- =====================================================================
-- تقرير — آخر جملة في الملف
-- =====================================================================
create temp table if not exists _v148 (item text, k text, v text) on commit drop;

do $$
declare r record;
begin
  -- ١) أعمدة الـview الجديد
  insert into _v148
  select 'public_jobs_columns', a.attname, format_type(a.atttypid, a.atttypmod)
    from pg_attribute a
   where a.attrelid = 'public.svc_public_jobs'::regclass
     and a.attnum > 0 and not a.attisdropped
   order by a.attnum;

  -- ٢) حالة الصلاحيات
  insert into _v148 values
   ('priv','anon→svc_job_listings',
    case when has_table_privilege('anon','public.svc_job_listings','SELECT') then 'لسه مسموح' else 'اتسحبت' end),
   ('priv','anon→svc_public_jobs',
    case when has_table_privilege('anon','public.svc_public_jobs','SELECT') then 'مسموح' else 'ممنوع' end),
   ('priv','anon→svc_providers',
    case when has_table_privilege('anon','public.svc_providers','SELECT') then 'مسموح — فيه phone! راجعه' else 'ممنوع' end);

  -- ٣) فلتر الحظر في عرض المزوّدين (هل بقى موجود)
  insert into _v148 values ('providers_filter','نص الفلتر',
    case when pg_get_viewdef('public.svc_public_providers'::regclass, true) ilike '%is_blocked%'
         then 'موجود' else 'مفقود' end);

  -- ٤) الفحص العام: كل جدول مقروء لـanon وفيه عمود شبه بيانات شخصية
  for r in
    select c.relname,
           string_agg(a.attname, ', ' order by a.attnum) as cols
      from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
      join pg_attribute a on a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped
     where n.nspname = 'public' and c.relkind = 'r'
       and has_table_privilege('anon', c.oid, 'SELECT')
       and a.attname ~* '(phone|mobile|whatsapp|contact|email|national_id)'
     group by c.relname
     order by c.relname
  loop
    insert into _v148 values ('pii_scan', r.relname, r.cols);
  end loop;

  -- ٥) svc_post_comments: أعمدة
  if to_regclass('public.svc_post_comments') is not null then
    insert into _v148 values ('post_comments_columns','كل الأعمدة',
      (select string_agg(column_name, ', ' order by ordinal_position)
         from information_schema.columns
        where table_schema='public' and table_name='svc_post_comments'));
  else
    insert into _v148 values ('post_comments_columns','الجدول','مش موجود بهذا الاسم');
  end if;
end $$;

select item, k, v from _v148 order by item, k;
