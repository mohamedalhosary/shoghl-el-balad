-- =====================================================================
-- 149_public_jobs_no_internal_ids.sql
-- إزالة معرّفات المستخدمين الداخلية من العرض العام للوظائف.
-- 19 عمود → 17: بنشيل posted_by و reviewed_by.
-- (القايمة بقت أوسع: أي عمود معرّف فاعل — user_id / author_id / created_by /
--  reviewed_by / posted_by / verified_by / updated_by — مستبعد تلقائيًا.)
--
-- الـview لازم يتعمل drop ويعاد بناؤه لأن create or replace مش بيسحب أعمدة.
-- الصلاحيات بتترجع بعد الإنشاء في نفس الملف. آمن للتشغيل أكثر من مرة.
-- =====================================================================

begin;

drop view if exists public.svc_public_jobs;

do $$
declare
  v_cols  text;
  v_where text := 'true';
  v_sql   text;
begin
  select string_agg(quote_ident(a.attname), ', ' order by a.attnum) into v_cols
    from pg_attribute a
   where a.attrelid = 'public.svc_job_listings'::regclass
     and a.attnum > 0 and not a.attisdropped
     -- وسائل تواصل
     and a.attname !~* '(phone|mobile|whatsapp|contact|email|national_id)'
     -- معرّفات فاعلين داخليين
     and a.attname !~* '(^user_id$|_by$|_by_id$)';

  if v_cols is null then
    raise exception 'مش لاقي أعمدة في svc_job_listings';
  end if;

  if exists (select 1 from information_schema.columns
              where table_schema='public' and table_name='svc_job_listings' and column_name='is_test') then
    v_where := v_where || ' and not is_test';
  end if;
  if exists (select 1 from information_schema.columns
              where table_schema='public' and table_name='svc_job_listings' and column_name='expires_at') then
    v_where := v_where || ' and (expires_at is null or expires_at > now())';
  end if;

  v_sql := format('create view public.svc_public_jobs as select %s from public.svc_job_listings where %s',
                  v_cols, v_where);
  execute v_sql;

  execute format('comment on view public.svc_public_jobs is %L',
    'نسخة عامة من إعلانات العمل: بدون أي عمود تواصل وبدون أي معرّف مستخدم داخلي. الرقم وبيانات الناشر بتتفتح للمستخدم المسجل من شاشة التفاصيل بس.');
end $$;

grant select on public.svc_public_jobs to anon, authenticated;

commit;

-- =====================================================================
-- تقرير — آخر جملة في الملف
-- =====================================================================
create temp table if not exists _v149 (item text, k text, v text) on commit drop;

do $$
declare n_all int; n_view int; n_test int; n_exp int;
begin
  insert into _v149
  select 'column', a.attname, format_type(a.atttypid, a.atttypmod)
    from pg_attribute a
   where a.attrelid = 'public.svc_public_jobs'::regclass
     and a.attnum > 0 and not a.attisdropped
   order by a.attnum;

  insert into _v149 values ('count','أعمدة الـview',
    (select count(*)::text from pg_attribute
      where attrelid='public.svc_public_jobs'::regclass and attnum>0 and not attisdropped));

  -- هل الـ0 صف لأن الجدول فاضي ولا لأن الفلتر ضيّق؟
  select count(*) into n_all from public.svc_job_listings;
  select count(*) into n_view from public.svc_public_jobs;
  insert into _v149 values ('rows','في الجدول', n_all::text);
  insert into _v149 values ('rows','في الـview', n_view::text);

  if exists (select 1 from information_schema.columns
              where table_schema='public' and table_name='svc_job_listings' and column_name='is_test') then
    execute 'select count(*) from public.svc_job_listings where is_test' into n_test;
    insert into _v149 values ('rows','مستبعد لأنه اختبار', coalesce(n_test,0)::text);
  end if;
  if exists (select 1 from information_schema.columns
              where table_schema='public' and table_name='svc_job_listings' and column_name='expires_at') then
    execute 'select count(*) from public.svc_job_listings where expires_at is not null and expires_at <= now()' into n_exp;
    insert into _v149 values ('rows','مستبعد لأنه منتهي', coalesce(n_exp,0)::text);
  end if;

  insert into _v149 values ('priv','anon→svc_public_jobs',
    case when has_table_privilege('anon','public.svc_public_jobs','SELECT') then 'مسموح' else 'ممنوع' end);
  insert into _v149 values ('priv','anon→svc_job_listings',
    case when has_table_privilege('anon','public.svc_job_listings','SELECT') then 'لسه مسموح' else 'ممنوع' end);
end $$;

select item, k, v from _v149 order by item, k;
