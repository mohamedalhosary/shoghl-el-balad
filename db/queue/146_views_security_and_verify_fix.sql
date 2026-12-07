-- =====================================================================
-- 146_views_security_and_verify_fix.sql
-- (أ) إصلاح أمان الـ3 views العامة  (ب) إصلاح فحص الـstorage في 143
-- (ج) إصلاح فحص «هل 142 اشتغلت»   (د) تقرير أعمدة svc_offers
--
-- ⚠ قرار مهم لازم يتقري قبل التشغيل:
--   أنا **مش** بقلب الـviews لـ`security_invoker = true`. السبب بالأرقام:
--   الـ3 views دي بتقرأ من svc_providers وsvc_reviews وsvc_profiles وsvc_settings،
--   و`anon` معندوش صلاحية SELECT على الجداول دي (من نتيجة 143: الـ19 جدول
--   اللي anon بيقراها مش فيهم ولا واحد منهم). فلو قلبنا لـinvoker، القراءة
--   هتفشل أو ترجع صفر صفوف = البورتفوليو العام والتقييمات تختفي للزائر.
--   والحل التاني (منح anon صلاحية على svc_profiles) هيكشف أسماء وتليفونات
--   كل المستخدمين — أسوأ من المشكلة.
--   فالتصميم الصح هنا: view بصلاحية المالك **بفلتر صفوف وأعمدة مكتوب جواه**
--   (وده اللي هو حاصل فعلًا)، + `security_barrier` لمنع تسريب الشروط،
--   + إضافة الفلتر الناقص (is_blocked). التفاصيل في آخر تقرير الملف.
-- =====================================================================

begin;

-- ---------------------------------------------------------------- (أ) ١) فلتر is_blocked الناقص
-- svc_public_providers بيفلتر verification_status و is_test، بس **مش بيفلتر المحظورين**.
do $$
declare
  v_has_blocked boolean;
  v_sql text;
begin
  select exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name='svc_providers'
                    and column_name='is_blocked') into v_has_blocked;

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
    left join svc_categories c on c.id = p.category_id
    left join svc_villages v on v.id = p.village_id
    left join svc_areas a on a.id = v.area_id
    left join svc_governorates g on g.id = a.governorate_id
   where p.verification_status = 'approved'
     and not (p.is_test and coalesce((select s.hide_test_data from svc_settings s where s.id = 1), false))
     __BLOCKED__$v$;

  if v_has_blocked then
    v_sql := replace(v_sql, '__BLOCKED__',
      'and not coalesce(p.is_blocked, false)');
    raise notice 'svc_public_providers: اتضاف فلتر is_blocked';
  else
    v_sql := replace(v_sql, '__BLOCKED__', '');
    raise notice 'svc_public_providers: عمود is_blocked مش موجود — الفلتر ما اتضافش';
  end if;

  execute v_sql;
end $$;

-- ---------------------------------------------------------------- (أ) ٢) security_barrier على التلاتة
alter view public.svc_public_providers set (security_barrier = true);
alter view public.svc_public_reviews   set (security_barrier = true);
alter view public.svc_public_settings  set (security_barrier = true);

-- ---------------------------------------------------------------- (أ) ٣) الـgrants زي ما هي (إعادة تأكيد)
grant select on public.svc_public_providers to anon, authenticated;
grant select on public.svc_public_reviews   to anon, authenticated;
grant select on public.svc_public_settings  to anon, authenticated;

-- ---------------------------------------------------------------- (أ) ٤) توثيق القرار على الـviews
comment on view public.svc_public_providers is
  'عرض عام مقصود بصلاحية المالك: أعمدة عامة بس + فلتر approved و is_blocked و is_test. ممنوع تحويله لـsecurity_invoker — anon مالوش صلاحية على الجدول الأساسي.';
comment on view public.svc_public_reviews is
  'عرض عام مقصود بصلاحية المالك: اسم صاحب التقييم مقصوص ١٢ حرف، والصفوف المخفية والمزوّد غير المعتمد مستبعدين.';
comment on view public.svc_public_settings is
  'عرض عام مقصود: بيانات تواصل الدعم بس (هاتف/إيميل/واتساب/عنوان) من صف الإعدادات الوحيد.';

commit;

-- =====================================================================
-- تقرير — آخر جملة في الملف
-- =====================================================================
create temp table if not exists _v146 (item text, k text, v text) on commit drop;

do $$
declare
  v text;
  n int;
begin
  -- ١) الـviews: الخيارات + نص الفلتر
  for v in select unnest(array['svc_public_providers','svc_public_reviews','svc_public_settings']) loop
    insert into _v146 values ('view', v,
      'options=' || coalesce((select array_to_string(c.reloptions,',') from pg_class c
                               join pg_namespace n2 on n2.oid=c.relnamespace
                              where n2.nspname='public' and c.relname=v), 'بدون'));
    insert into _v146 values ('view_filter', v,
      left(regexp_replace(pg_get_viewdef(('public.'||v)::regclass, true), '\s+', ' ', 'g'), 700));
  end loop;

  -- ٢) فحص الـstorage (النسخة المصححة: cast لـtext)
  begin
    insert into _v146 values ('storage_policies','العدد',
      (select count(*)::text from pg_policy pol
         join pg_class c on c.oid=pol.polrelid
         join pg_namespace n2 on n2.oid=c.relnamespace
        where n2.nspname='storage' and c.relname='objects'));
    insert into _v146
    select 'storage_policy', pol.polname,
           'cmd=' || pol.polcmd::text || ' roles=' ||
           coalesce((select string_agg(r.rolname, ',' order by r.rolname)
                       from unnest(pol.polroles) rr join pg_roles r on r.oid=rr), 'public') ||
           ' :: ' || left(coalesce(pg_get_expr(pol.polqual, pol.polrelid), 'TRUE'), 300)
      from pg_policy pol
      join pg_class c on c.oid=pol.polrelid
      join pg_namespace n2 on n2.oid=c.relnamespace
     where n2.nspname='storage' and c.relname='objects'
     order by pol.polname;
  exception when others then
    insert into _v146 values ('storage_policies','خطأ', sqlerrm);
  end;

  -- ٣) هل 142 اشتغلت؟ الفحص الصح: الصفحات المنشورة نفسها
  begin
    select count(*) into n from public.svc_cms_pages
     where status='published' and slug in ('privacy','terms','retention');
    insert into _v146 values ('file142','صفحات منشورة من التلاتة', n::text);
    insert into _v146
    select 'file142_page', slug, status || ' / ' || length(body)::text || ' حرف'
      from public.svc_cms_pages where slug in ('privacy','terms','retention') order by slug;
    insert into _v146 values ('file142','أسئلة نشطة',
      (select count(*)::text from public.svc_faqs where is_active));
  exception when others then
    insert into _v146 values ('file142','خطأ', sqlerrm);
  end;

  -- ٤) أعمدة svc_offers (للسؤال: في عمود حساس؟)
  begin
    insert into _v146 values ('offers_columns','كل الأعمدة',
      (select string_agg(column_name || ':' || data_type, ', ' order by ordinal_position)
         from information_schema.columns
        where table_schema='public' and table_name='svc_offers'));
  exception when others then
    insert into _v146 values ('offers_columns','خطأ', sqlerrm);
  end;

  -- ٥) بيانات الدعم في الإعدادات (فاضية ولا مليانة؟ — من غير طباعة القيمة)
  begin
    insert into _v146
    select 'support_contact', 'svc_settings.' || col,
           case when coalesce((select (to_jsonb(s)->>col) from public.svc_settings s where s.id=1),'') = ''
                then 'فاضي' else 'متسجل' end
      from unnest(array['support_phone','contact_email','contact_whatsapp','contact_address']) col;
  exception when others then
    insert into _v146 values ('support_contact','خطأ', sqlerrm);
  end;
end $$;

select item, k, v from _v146 order by item, k;
