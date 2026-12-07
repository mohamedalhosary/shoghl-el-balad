-- 148 — حزمة أدلة للشريك: DDL الـ3 views + المالك + الصلاحيات + قراءة anon حية
-- + عينة صف مقنّعة (أنواع بس) + أعمدة الجداول المطلوبة. قراءة فقط.
create temp table if not exists _e (ord int, item text, k text, v text) on commit drop;
truncate _e;

insert into _e select 10, 'ddl', c.relname, pg_get_viewdef(c.oid, false)
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relname in ('svc_public_providers','svc_public_reviews','svc_public_settings');

insert into _e select 20, 'owner', c.relname, pg_get_userbyid(c.relowner)
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relname like 'svc_public_%' and c.relkind = 'v';

insert into _e select 30, 'grant_view', c.relname, a.grantee::regrole::text || ':' || a.privilege_type
  from pg_class c join pg_namespace n on n.oid = c.relnamespace, aclexplode(c.relacl) a
 where n.nspname = 'public' and c.relname like 'svc_public_%' and c.relkind = 'v';

insert into _e select 40, 'grant_table', c.relname, a.grantee::regrole::text || ':' || a.privilege_type
  from pg_class c join pg_namespace n on n.oid = c.relnamespace, aclexplode(c.relacl) a
 where n.nspname = 'public' and c.relname in ('svc_providers','svc_reviews','svc_settings') and c.relkind = 'r';

insert into _e values
 (50,'count','svc_public_providers',(select count(*)::text from public.svc_public_providers)),
 (51,'count','svc_public_reviews',(select count(*)::text from public.svc_public_reviews)),
 (52,'count','svc_public_settings',(select count(*)::text from public.svc_public_settings)),
 (53,'count','providers_approved',(select count(*)::text from public.svc_providers where verification_status = 'approved'));

do $$
declare n int; v_err text;
begin
  if exists(select 1 from information_schema.columns where table_schema='public' and table_name='svc_providers' and column_name='is_blocked') then
    execute 'select count(*) from public.svc_providers where verification_status = ''approved'' and coalesce(is_blocked,false)' into n;
    insert into _e values (54,'count','providers_approved_not_blocked',n::text);
  else
    insert into _e values (54,'count','is_blocked_column','مش موجود على svc_providers');
  end if;

  begin
    set local role anon;
    execute 'select count(*) from public.svc_public_providers' into n;
    reset role;
    insert into _e values (60,'anon_read','svc_public_providers',n::text);
  exception when others then
    reset role; v_err := sqlerrm;
    insert into _e values (60,'anon_read','svc_public_providers','خطأ: '||v_err);
  end;
  begin
    set local role anon;
    execute 'select count(*) from public.svc_public_reviews' into n;
    reset role;
    insert into _e values (61,'anon_read','svc_public_reviews',n::text);
  exception when others then
    reset role; v_err := sqlerrm;
    insert into _e values (61,'anon_read','svc_public_reviews','خطأ: '||v_err);
  end;
  begin
    set local role anon;
    execute 'select count(*) from public.svc_public_settings' into n;
    reset role;
    insert into _e values (62,'anon_read','svc_public_settings',n::text);
  exception when others then
    reset role; v_err := sqlerrm;
    insert into _e values (62,'anon_read','svc_public_settings','خطأ: '||v_err);
  end;
end $$;

insert into _e select 70, 'column', table_name || '.' || column_name, data_type
  from information_schema.columns
 where table_schema='public' and table_name in ('svc_job_listings','svc_local_posts','svc_post_comments')
 order by table_name, ordinal_position;

insert into _e select 80, 'sample_types', 'svc_public_settings',
  (select string_agg(key || ':' || jsonb_typeof(value), ', ' order by key) from (select to_jsonb(x) j from (select * from public.svc_public_settings limit 1) x) r, jsonb_each(r.j));
insert into _e select 81, 'sample_types', 'svc_public_providers',
  (select string_agg(key || ':' || jsonb_typeof(value), ', ' order by key) from (select to_jsonb(x) j from (select * from public.svc_public_providers limit 1) x) r, jsonb_each(r.j));
insert into _e select 82, 'sample_types', 'svc_public_reviews',
  (select string_agg(key || ':' || jsonb_typeof(value), ', ' order by key) from (select to_jsonb(x) j from (select * from public.svc_public_reviews limit 1) x) r, jsonb_each(r.j));

insert into _e select 90, 'contact', 'contact_email', coalesce(contact_email, '(فاضي)') from public.svc_settings where id = 1;
insert into _e select 91, 'contact', 'contact_address', coalesce(contact_address, '(فاضي)') from public.svc_settings where id = 1;
insert into _e select 92, 'contact', 'support_phone', coalesce(support_phone, '(فاضي)') from public.svc_settings where id = 1;
insert into _e select 93, 'contact', 'contact_whatsapp', coalesce(contact_whatsapp, '(فاضي)') from public.svc_settings where id = 1;

select item, k, v from _e order by ord, k;
