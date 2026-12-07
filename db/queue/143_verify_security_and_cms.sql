-- =====================================================================
-- 143_verify_security_and_cms.sql
-- فحص للقراءة فقط — لا يعدّل ولا ينشئ أي شيء.
-- الغرض: تأكيد حالة الأمان الحقيقية على القاعدة الحالية + وجود الـCMS.
-- يعمل كملف واحد ويُرجع جدول نتيجة واحد في الآخر.
-- =====================================================================

create temp table if not exists _verify (item text, k text, v text) on commit drop;

do $$
declare
  v text;
begin
  -- ---------- ١) وجود جداول الـCMS ----------
  insert into _verify values
    ('cms_table','svc_cms_pages',   case when to_regclass('public.svc_cms_pages')   is null then 'مفقود' else 'موجود' end),
    ('cms_table','svc_faqs',        case when to_regclass('public.svc_faqs')        is null then 'مفقود' else 'موجود' end),
    ('cms_table','svc_banners',     case when to_regclass('public.svc_banners')     is null then 'مفقود' else 'موجود' end),
    ('cms_table','svc_feature_flags',case when to_regclass('public.svc_feature_flags') is null then 'مفقود' else 'موجود' end);

  -- ---------- ٢) وجود دوال الـCMS ----------
  insert into _verify
  select 'cms_function', x,
         case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                            where n.nspname='public' and p.proname=x) then 'موجودة' else 'مفقودة' end
    from unnest(array['svc_cms_page','svc_faqs_list','svc_banners_active',
                      'svc_admin_cms_page_save','svc_admin_cms_pages',
                      'svc_admin_faq_save','svc_admin_banner_save',
                      'svc_admin_feature_flag_set']) x;

  -- ---------- ٣) محتوى الصفحات المنشورة ----------
  begin
    insert into _verify
    select 'published_page', slug, status || ' / ' || length(body)::text || ' حرف'
      from public.svc_cms_pages order by slug;
  exception when others then
    insert into _verify values ('published_page','تعذّرت القراءة', sqlerrm);
  end;

  begin
    insert into _verify values ('faq','عدد الأسئلة النشطة',
      (select count(*)::text from public.svc_faqs where is_active));
  exception when others then
    insert into _verify values ('faq','تعذّرت القراءة', sqlerrm);
  end;

  -- ---------- ٤) الـviews وحالة security_invoker ----------
  begin
    insert into _verify
    select 'view', c.relname, coalesce(array_to_string(c.reloptions,','),'بدون خيارات')
      from pg_class c join pg_namespace n on n.oid=c.relnamespace
     where n.nspname='public' and c.relkind='v'
     order by c.relname;
  exception when others then
    insert into _verify values ('view','خطأ', sqlerrm);
  end;

  -- ---------- ٥) دوال SECURITY DEFINER بدون search_path ----------
  begin
    select count(*)::text into v
      from pg_proc p join pg_namespace n on n.oid=p.pronamespace
     where n.nspname='public' and p.prosecdef
       and not exists (select 1 from unnest(coalesce(p.proconfig,'{}')) cfg
                        where cfg like 'search_path=%');
    insert into _verify values ('definer_no_search_path','العدد', v);
    select count(*)::text into v
      from pg_proc p join pg_namespace n on n.oid=p.pronamespace
     where n.nspname='public' and p.prosecdef;
    insert into _verify values ('definer_total','العدد', v);
  exception when others then
    insert into _verify values ('definer','خطأ', sqlerrm);
  end;

  -- ---------- ٦) سياسات svc_offers ----------
  begin
    insert into _verify
    select 'offers_policy', pol.polname,
           'roles=' || coalesce((select string_agg(r.rolname, ',' order by r.rolname)
                                   from unnest(pol.polroles) rr join pg_roles r on r.oid=rr),'public')
           || ' :: ' || coalesce(pg_get_expr(pol.polqual, pol.polrelid), 'TRUE')
      from pg_policy pol
      join pg_class c on c.oid = pol.polrelid
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname='public' and c.relname='svc_offers';
    if not found then
      insert into _verify values ('offers_policy','النتيجة','مفيش سياسة على svc_offers');
    end if;
  exception when others then
    insert into _verify values ('offers_policy','خطأ', sqlerrm);
  end;

  -- ---------- ٧) سياسات الـstorage ----------
  begin
    insert into _verify values ('storage_policies','العدد',
      (select count(*)::text from pg_policy pol
        join pg_class c on c.oid=pol.polrelid
        join pg_namespace n on n.oid=c.relnamespace
       where n.nspname='storage' and c.relname='objects'));
    insert into _verify
    select 'storage_policy', pol.polname,
           'cmd=' || pol.polcmd || ' roles=' ||
           coalesce((select string_agg(r.rolname, ',' order by r.rolname)
                       from unnest(pol.polroles) rr join pg_roles r on r.oid=rr),'public')
      from pg_policy pol
      join pg_class c on c.oid=pol.polrelid
      join pg_namespace n on n.oid=c.relnamespace
     where n.nspname='storage' and c.relname='objects'
     order by pol.polname;
  exception when others then
    insert into _verify values ('storage_policies','خطأ', sqlerrm);
  end;

  -- ---------- ٨) جداول يقرأها anon ----------
  begin
    insert into _verify values ('anon_readable_tables','العدد',
      (select count(*)::text from pg_class c join pg_namespace n on n.oid=c.relnamespace
        where n.nspname='public' and c.relkind='r'
          and has_table_privilege('anon', c.oid, 'SELECT')));
    insert into _verify
    select 'anon_table', c.relname, 'SELECT'
      from pg_class c join pg_namespace n on n.oid=c.relnamespace
     where n.nspname='public' and c.relkind='r'
       and has_table_privilege('anon', c.oid, 'SELECT')
     order by c.relname;
  exception when others then
    insert into _verify values ('anon_tables','خطأ', sqlerrm);
  end;

  -- ---------- ٩) أهداف سياسة الاحتفاظ: موجود ولا لأ ----------
  insert into _verify
  select 'retention_target', t,
         case when to_regclass('public.'||t) is null then 'مفقود' else 'موجود' end
    from unnest(array['svc_notifications','svc_errors','svc_push_outbox','svc_messages',
                      'svc_offers','svc_banners','svc_provider_docs','svc_disputes',
                      'svc_audit','svc_orders','svc_profiles']) t;

  -- ---------- ١٠) هل ملف 142 اتشغّل؟ ----------
  insert into _verify values ('file142','svc_retention_policy',
    case when to_regclass('public.svc_retention_policy') is null then 'لم يُشغَّل' else 'اتشغّل' end);
end $$;

select item, k, v from _verify order by item, k;
