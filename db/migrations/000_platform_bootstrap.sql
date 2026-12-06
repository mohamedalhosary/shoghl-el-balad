-- 000_platform_bootstrap.sql
-- الحاجات اللي منصّة Supabase بتوفّرها جاهزة قبل أي migration: سكيما auth،
-- دالة auth.uid()، جدول auth.users، والأدوار anon/authenticated/service_role.
-- على مشروع Supabase حقيقي الملف ده كله no-op (كل حاجة موجودة أصلاً)،
-- وبيبقى ضروري لو بنبني على قاعدة فاضية (Postgres عادي أو مشروع جديد).
-- الترتيب: يتشغّل قبل 000_baseline.sql.

do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin noinherit; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin noinherit; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role nologin noinherit bypassrls; end if;
end $$;

create schema if not exists auth;
grant usage on schema auth to anon, authenticated, service_role;

create table if not exists auth.users (
  id uuid primary key default gen_random_uuid(),
  email text,
  phone text,
  raw_user_meta_data jsonb default '{}'::jsonb,
  created_at timestamptz default now()
);

-- نفس سلوك Supabase: بتقرأ sub من request.jwt.claims
create or replace function auth.uid() returns uuid
language sql stable as $$
  select nullif(current_setting('request.jwt.claims', true)::jsonb ->> 'sub', '')::uuid
$$;

create or replace function auth.role() returns text
language sql stable as $$
  select coalesce(nullif(current_setting('request.jwt.claims', true)::jsonb ->> 'role', ''), 'anon')
$$;

grant execute on function auth.uid() to anon, authenticated, service_role;
grant execute on function auth.role() to anon, authenticated, service_role;
