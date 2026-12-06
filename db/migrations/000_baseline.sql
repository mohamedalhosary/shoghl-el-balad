-- 000_baseline.sql — schema baseline generated from the live DB (public schema).
-- Objects: tables, sequences, constraints, indexes, views, RLS policies, triggers,
-- functions and grants. No data (see 000_seed.sql). Excludes everything that
-- migrations 033-038 add, so those run on top of this file.
begin;

-- الدوال المكتوبة بلغة sql بتتحقق من جسمها وقت الإنشاء، وترتيب الملف أبجدي
-- فبعضها بينادي دوال لسه هتتعرف بعدين. pg_dump بيحل ده بنفس السطر:
set check_function_bodies = false;

create extension if not exists "pg_stat_statements";

create extension if not exists "pg_trgm";

create extension if not exists "pgcrypto";

create extension if not exists "supabase_vault";

create extension if not exists "uuid-ossp";

create sequence if not exists public.svc_audit_id_seq;

create sequence if not exists public.svc_job_events_id_seq;

create sequence if not exists public.svc_transactions_id_seq;

create table if not exists public.svc_admins (
  user_id uuid not null,
  level text default 'ops'::text not null,
  created_by uuid,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_areas (
  id uuid default gen_random_uuid() not null,
  governorate_id uuid not null,
  kind text not null,
  slug text not null,
  name_ar text not null,
  is_active boolean default true not null,
  is_open boolean default true not null,
  sort integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  parent_area_id uuid,
  lat numeric,
  lng numeric,
  is_test boolean default false not null
);

create table if not exists public.svc_audit (
  id bigint default nextval('svc_audit_id_seq'::regclass) not null,
  actor uuid,
  action text not null,
  entity text,
  entity_id text,
  meta jsonb,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_categories (
  id uuid default gen_random_uuid() not null,
  slug text not null,
  name_ar text not null,
  icon text,
  color text,
  sort integer default 0 not null,
  is_active boolean default true not null,
  status text default 'active'::text not null,
  created_at timestamp with time zone default now() not null,
  parent_id uuid,
  description_ar text,
  image_url text,
  requires_verification boolean default false not null,
  is_test boolean default false not null,
  level integer default 1 not null,
  is_hidden boolean default false not null,
  requests_count integer default 0 not null
);

create table if not exists public.svc_category_fields (
  id uuid default gen_random_uuid() not null,
  category_id uuid,
  service_id uuid,
  code text not null,
  label_ar text not null,
  field_type text not null,
  options jsonb default '[]'::jsonb not null,
  is_required boolean default false not null,
  sort integer default 0 not null,
  is_active boolean default true not null,
  help_ar text,
  applies_to text default 'order'::text not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_collections (
  id uuid default gen_random_uuid() not null,
  job_id uuid not null,
  order_id uuid not null,
  provider_id uuid not null,
  commission_id uuid,
  amount numeric not null,
  method text not null,
  reference text,
  proof_path text,
  proof_note text,
  submitted_by uuid not null,
  submitted_at timestamp with time zone default now() not null,
  status text default 'pending'::text not null,
  reviewed_by uuid,
  reviewed_at timestamp with time zone,
  review_note text,
  is_test boolean default false not null,
  collected_amount numeric
);

create table if not exists public.svc_commission_adjustments (
  id uuid default gen_random_uuid() not null,
  commission_id uuid not null,
  old_base numeric,
  new_base numeric,
  old_amount numeric,
  new_amount numeric,
  reason text not null,
  actor uuid default auth.uid(),
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_commissions (
  id uuid default gen_random_uuid() not null,
  job_id uuid not null,
  order_id uuid not null,
  provider_id uuid not null,
  base_amount numeric not null,
  rate numeric not null,
  amount numeric not null,
  status text default 'pending'::text not null,
  collected_at timestamp with time zone,
  due_at timestamp with time zone,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_conversations (
  id uuid default gen_random_uuid() not null,
  order_id uuid,
  job_id uuid,
  resident_id uuid not null,
  provider_id uuid,
  kind text default 'order'::text not null,
  last_message_at timestamp with time zone,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_device_tokens (
  id uuid default gen_random_uuid() not null,
  user_id uuid not null,
  token text not null,
  platform text default 'android'::text not null,
  last_seen_at timestamp with time zone default now() not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_discipline_events (
  id uuid default gen_random_uuid() not null,
  provider_id uuid not null,
  event text not null,
  points integer not null,
  order_id uuid,
  note text,
  created_by uuid,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_disputes (
  id uuid default gen_random_uuid() not null,
  order_id uuid not null,
  opened_by uuid not null,
  reason text not null,
  status text default 'open'::text not null,
  decision text,
  decided_by uuid,
  decided_at timestamp with time zone,
  created_at timestamp with time zone default now() not null,
  job_id uuid,
  evidence jsonb default '[]'::jsonb not null,
  resolution_amount numeric,
  is_test boolean default false not null
);

create table if not exists public.svc_fair_prices (
  service_id uuid not null,
  area_id uuid not null,
  p05 numeric(10,2),
  p50 numeric(10,2),
  p95 numeric(10,2),
  sample_count integer default 0 not null,
  updated_at timestamp with time zone default now() not null
);

create table if not exists public.svc_favorites (
  resident_id uuid not null,
  provider_id uuid not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_governorates (
  id uuid default gen_random_uuid() not null,
  slug text not null,
  name_ar text not null,
  is_active boolean default true not null,
  sort integer default 0 not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_job_agreements (
  id uuid default gen_random_uuid() not null,
  order_id uuid not null,
  quote_id uuid,
  resident_id uuid not null,
  provider_id uuid not null,
  price numeric not null,
  terms jsonb default '{}'::jsonb not null,
  resident_accepted_at timestamp with time zone,
  provider_accepted_at timestamp with time zone,
  is_locked boolean default true not null,
  fingerprint text,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_job_events (
  id bigint generated always as identity not null,
  job_id uuid not null,
  status text,
  actor text not null,
  actor_id uuid,
  note text,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_job_listings (
  id uuid default gen_random_uuid() not null,
  title text not null,
  employer_name text,
  phone text,
  description text,
  wage numeric,
  wage_unit text,
  governorate_id uuid,
  area_id uuid,
  village_id uuid,
  work_date date,
  seats integer default 1,
  status text default 'pending_review'::text not null,
  posted_by uuid,
  reviewed_by uuid,
  reviewed_at timestamp with time zone,
  review_note text,
  expires_at timestamp with time zone,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_jobs (
  id uuid default gen_random_uuid() not null,
  code text not null,
  order_id uuid not null,
  agreement_id uuid,
  resident_id uuid not null,
  provider_id uuid not null,
  service_id uuid,
  village_id uuid,
  agreed_price numeric default 0 not null,
  final_price numeric,
  status text default 'scheduled'::text not null,
  scheduled_at timestamp with time zone,
  started_at timestamp with time zone,
  provider_done_at timestamp with time zone,
  completed_at timestamp with time zone,
  cancelled_at timestamp with time zone,
  cancel_reason text,
  cancelled_by text,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  collected_amount numeric,
  collection_method text
);

create table if not exists public.svc_local_posts (
  id uuid default gen_random_uuid() not null,
  kind text not null,
  title text not null,
  body text,
  media jsonb default '[]'::jsonb not null,
  governorate_id uuid,
  area_id uuid,
  village_id uuid,
  audience_scope text default 'area'::text not null,
  status text default 'draft'::text not null,
  publish_at timestamp with time zone,
  expires_at timestamp with time zone,
  is_pinned boolean default false not null,
  is_test boolean default false not null,
  comments_enabled boolean default false not null,
  author_id uuid,
  created_by uuid,
  reviewed_by uuid,
  reviewed_at timestamp with time zone,
  review_note text,
  views integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);

create table if not exists public.svc_message_reads (
  conversation_id uuid not null,
  user_id uuid not null,
  last_read_at timestamp with time zone default now() not null
);

create table if not exists public.svc_messages (
  id uuid default gen_random_uuid() not null,
  order_id uuid,
  sender_id uuid not null,
  sender_role text not null,
  body text not null,
  kind text default 'text'::text not null,
  created_at timestamp with time zone default now() not null,
  conversation_id uuid,
  media_path text
);

create table if not exists public.svc_notification_prefs (
  user_id uuid not null,
  orders boolean default true not null,
  offers boolean default true not null,
  messages boolean default true not null,
  community boolean default true not null,
  marketing boolean default false not null,
  updated_at timestamp with time zone default now() not null
);

create table if not exists public.svc_notifications (
  id uuid default gen_random_uuid() not null,
  user_id uuid not null,
  kind text default 'general'::text not null,
  title text not null,
  body text,
  order_id uuid,
  read_at timestamp with time zone,
  created_at timestamp with time zone default now() not null,
  link text,
  is_test boolean default false not null
);

create table if not exists public.svc_offers (
  id uuid default gen_random_uuid() not null,
  provider_id uuid,
  service_id uuid,
  title text not null,
  body text,
  discount_type text not null,
  value numeric(10,2) not null,
  starts_at timestamp with time zone default now() not null,
  ends_at timestamp with time zone,
  is_active boolean default true not null,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_order_media (
  id uuid default gen_random_uuid() not null,
  order_id uuid not null,
  uploader_id uuid not null,
  file_path text not null,
  mime_type text,
  byte_size bigint,
  kind text default 'photo'::text not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_order_targets (
  id uuid default gen_random_uuid() not null,
  order_id uuid not null,
  provider_id uuid not null,
  status text default 'pending'::text not null,
  sent_at timestamp with time zone default now() not null,
  responded_at timestamp with time zone
);

create table if not exists public.svc_orders (
  id uuid default gen_random_uuid() not null,
  code text not null,
  resident_id uuid not null,
  provider_id uuid,
  service_id uuid not null,
  category_id uuid not null,
  village_id uuid,
  description text default ''::text not null,
  photos jsonb default '[]'::jsonb not null,
  address_text text,
  lat numeric(9,6),
  lng numeric(9,6),
  scheduled_at timestamp with time zone,
  mode text default 'quotes'::text not null,
  status text default 'sent'::text not null,
  estimate_max numeric(10,2),
  agreed_price numeric(10,2),
  final_price numeric(10,2),
  increase_requested numeric(10,2),
  increase_approved boolean default false not null,
  resident_confirmed_at timestamp with time zone,
  provider_confirmed_at timestamp with time zone,
  response_deadline timestamp with time zone,
  cancel_reason text,
  cancelled_by text,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  is_test boolean default false not null,
  answers jsonb default '{}'::jsonb not null,
  area_id uuid,
  cancel_note text,
  collected_amount numeric,
  collection_method text,
  collected_at timestamp with time zone,
  collected_by uuid,
  draft_targets uuid[]
);

create table if not exists public.svc_payout_items (
  payout_id uuid not null,
  commission_id uuid not null,
  amount numeric not null
);

create table if not exists public.svc_payouts (
  id uuid default gen_random_uuid() not null,
  payout_no text not null,
  provider_id uuid not null,
  period_start date,
  period_end date,
  gross numeric default 0 not null,
  commission numeric default 0 not null,
  net numeric default 0 not null,
  status text default 'draft'::text not null,
  method text,
  reference text,
  created_by uuid,
  approved_by uuid,
  approved_at timestamp with time zone,
  paid_at timestamp with time zone,
  note text,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_permissions (
  code text not null,
  name_ar text not null,
  group_ar text,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_post_comments (
  id uuid default gen_random_uuid() not null,
  post_id uuid not null,
  user_id uuid not null,
  body text not null,
  status text default 'visible'::text not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_profiles (
  user_id uuid not null,
  full_name text default ''::text not null,
  phone text,
  role text default 'resident'::text not null,
  governorate_id uuid,
  area_id uuid,
  village_id uuid,
  avatar_url text,
  is_test boolean default false not null,
  is_blocked boolean default false not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);

create table if not exists public.svc_provider_areas (
  provider_id uuid not null,
  village_id uuid not null
);

create table if not exists public.svc_provider_categories (
  provider_id uuid not null,
  category_id uuid not null
);

create table if not exists public.svc_provider_docs (
  id uuid default gen_random_uuid() not null,
  provider_id uuid not null,
  kind text not null,
  file_path text,
  status text default 'pending'::text not null,
  note text,
  reviewed_by uuid,
  reviewed_at timestamp with time zone,
  created_at timestamp with time zone default now() not null,
  expires_at date,
  is_test boolean default false not null
);

create table if not exists public.svc_provider_hours (
  provider_id uuid not null,
  weekday integer not null,
  from_time time without time zone,
  to_time time without time zone,
  is_off boolean default false not null
);

create table if not exists public.svc_provider_portfolio (
  id uuid default gen_random_uuid() not null,
  provider_id uuid not null,
  file_path text not null,
  caption text,
  sort integer default 0 not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_provider_services (
  provider_id uuid not null,
  service_id uuid not null,
  price_min numeric(10,2),
  price_max numeric(10,2),
  notes text,
  is_active boolean default true not null
);

create table if not exists public.svc_provider_specializations (
  provider_id uuid not null,
  specialization_id uuid not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_provider_timeoff (
  id uuid default gen_random_uuid() not null,
  provider_id uuid not null,
  day date not null,
  reason text,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_providers (
  id uuid default gen_random_uuid() not null,
  user_id uuid,
  display_name text not null,
  category_id uuid not null,
  headline text,
  bio text,
  years_experience integer default 0 not null,
  phone text,
  village_id uuid,
  area_id uuid,
  governorate_id uuid,
  avatar_url text,
  verification_status text default 'draft'::text not null,
  verification_note text,
  verified_at timestamp with time zone,
  verified_by uuid,
  discipline_points integer default 100 not null,
  rating_avg numeric(3,2) default 0 not null,
  rating_count integer default 0 not null,
  completed_orders integer default 0 not null,
  cancelled_orders integer default 0 not null,
  is_featured boolean default false not null,
  featured_until timestamp with time zone,
  travel_fee numeric(10,2) default 0 not null,
  is_available boolean default true not null,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);

create table if not exists public.svc_quote_events (
  id uuid default gen_random_uuid() not null,
  order_id uuid not null,
  quote_id uuid,
  actor text not null,
  actor_id uuid,
  kind text not null,
  price numeric(10,2),
  body text,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_quotes (
  id uuid default gen_random_uuid() not null,
  order_id uuid not null,
  provider_id uuid not null,
  price numeric(10,2) not null,
  note text,
  eta_minutes integer,
  status text default 'sent'::text not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  expires_at timestamp with time zone
);

create table if not exists public.svc_receipts (
  id uuid default gen_random_uuid() not null,
  receipt_no text not null,
  order_id uuid not null,
  resident_id uuid not null,
  provider_id uuid not null,
  amount numeric not null,
  commission_rate numeric default 0 not null,
  commission_amount numeric default 0 not null,
  payment_method text default 'direct'::text not null,
  note text,
  issued_at timestamp with time zone default now() not null,
  created_at timestamp with time zone default now() not null,
  job_id uuid,
  collection_id uuid,
  proof_path text,
  status text default 'issued'::text not null,
  is_test boolean default false not null
);

create table if not exists public.svc_referrals (
  id uuid default gen_random_uuid() not null,
  code text not null,
  referrer_id uuid not null,
  invitee_id uuid,
  status text default 'pending'::text not null,
  reward numeric(10,2) default 0 not null,
  created_at timestamp with time zone default now() not null,
  credited_at timestamp with time zone
);

create table if not exists public.svc_refunds (
  id uuid default gen_random_uuid() not null,
  order_id uuid not null,
  job_id uuid,
  dispute_id uuid,
  amount numeric not null,
  reason text not null,
  status text default 'pending'::text not null,
  requested_by uuid,
  approved_by uuid,
  approved_at timestamp with time zone,
  paid_at timestamp with time zone,
  note text,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_reports (
  id uuid default gen_random_uuid() not null,
  reporter_id uuid not null,
  target_type text not null,
  target_id uuid not null,
  reason_code text not null,
  body text,
  status text default 'open'::text not null,
  handled_by uuid,
  handled_at timestamp with time zone,
  action_note text,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_reviews (
  id uuid default gen_random_uuid() not null,
  order_id uuid not null,
  resident_id uuid not null,
  provider_id uuid not null,
  stars integer not null,
  tags text[] default '{}'::text[] not null,
  comment text,
  provider_reply text,
  replied_at timestamp with time zone,
  created_at timestamp with time zone default now() not null,
  job_id uuid,
  is_hidden boolean default false not null,
  flagged_count integer default 0 not null,
  is_test boolean default false not null
);

create table if not exists public.svc_role_permissions (
  role_id uuid not null,
  permission_code text not null
);

create table if not exists public.svc_roles (
  id uuid default gen_random_uuid() not null,
  code text not null,
  name_ar text not null,
  scope text default 'admin'::text not null,
  is_system boolean default true not null,
  description_ar text,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_service_areas (
  id uuid default gen_random_uuid() not null,
  service_id uuid not null,
  village_id uuid not null,
  state text not null,
  note text,
  updated_by uuid,
  updated_at timestamp with time zone default now() not null,
  is_test boolean default false not null
);

create table if not exists public.svc_service_requirements (
  id uuid default gen_random_uuid() not null,
  service_id uuid not null,
  doc_kind text not null,
  is_required boolean default true not null,
  needs_review boolean default true not null,
  note text,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_service_watch (
  id uuid default gen_random_uuid() not null,
  user_id uuid not null,
  service_id uuid not null,
  village_id uuid,
  created_at timestamp with time zone default now() not null,
  notified_at timestamp with time zone
);

create table if not exists public.svc_services (
  id uuid default gen_random_uuid() not null,
  category_id uuid not null,
  slug text not null,
  name_ar text not null,
  icon text,
  needs_license boolean default false not null,
  sort integer default 0 not null,
  is_active boolean default true not null,
  created_at timestamp with time zone default now() not null,
  description_ar text,
  image_url text,
  base_price numeric,
  is_test boolean default false not null,
  category_id_path uuid[]
);

create table if not exists public.svc_settings (
  id integer default 1 not null,
  provider_response_min integer default 15 not null,
  max_quote_targets integer default 3 not null,
  max_counters integer default 2 not null,
  auto_review_hours integer default 24 not null,
  min_order_amount numeric default 150 not null,
  commission_rate numeric default 0.07 not null,
  commission_rate_after numeric default 0.10 not null,
  commission_promo_until timestamp with time zone default (now() + '3 mons'::interval) not null,
  hide_test_data boolean default false not null,
  support_phone text,
  updated_at timestamp with time zone default now() not null,
  max_orders_per_day integer default 10 not null
);

create table if not exists public.svc_specializations (
  id uuid default gen_random_uuid() not null,
  service_id uuid not null,
  slug text not null,
  name_ar text not null,
  description_ar text,
  icon text,
  sort integer default 0 not null,
  is_active boolean default true not null,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_sports_matches (
  id uuid default gen_random_uuid() not null,
  home_team_id uuid not null,
  away_team_id uuid not null,
  home_score integer,
  away_score integer,
  played_at timestamp with time zone,
  status text default 'scheduled'::text not null,
  village_id uuid,
  post_id uuid,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_sports_teams (
  id uuid default gen_random_uuid() not null,
  name text not null,
  village_id uuid,
  logo_url text,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_transactions (
  id bigint generated always as identity not null,
  kind text not null,
  job_id uuid,
  order_id uuid,
  provider_id uuid,
  user_id uuid,
  amount numeric not null,
  direction text not null,
  status text default 'posted'::text not null,
  method text,
  reference text,
  idempotency_key text not null,
  created_by uuid,
  created_at timestamp with time zone default now() not null
);

create table if not exists public.svc_user_roles (
  user_id uuid not null,
  role_id uuid not null,
  granted_by uuid,
  granted_at timestamp with time zone default now() not null
);

create table if not exists public.svc_villages (
  id uuid default gen_random_uuid() not null,
  area_id uuid not null,
  slug text not null,
  name_ar text not null,
  lat numeric(9,6),
  lng numeric(9,6),
  is_active boolean default true not null,
  is_open boolean default true not null,
  sort integer default 0 not null,
  created_at timestamp with time zone default now() not null,
  kind text default 'village'::text not null,
  parent_village_id uuid,
  is_test boolean default false not null
);

alter table public.svc_admins add constraint svc_admins_level_check CHECK ((level = ANY (ARRAY['super'::text, 'ops'::text, 'finance'::text])));

alter table public.svc_admins add constraint svc_admins_pkey PRIMARY KEY (user_id);

alter table public.svc_areas add constraint svc_areas_governorate_id_slug_key UNIQUE (governorate_id, slug);

alter table public.svc_areas add constraint svc_areas_kind_check CHECK ((kind = ANY (ARRAY['markaz'::text, 'city'::text, 'izba'::text, 'district'::text])));

alter table public.svc_areas add constraint svc_areas_pkey PRIMARY KEY (id);

alter table public.svc_audit add constraint svc_audit_pkey PRIMARY KEY (id);

alter table public.svc_categories add constraint svc_categories_pkey PRIMARY KEY (id);

alter table public.svc_categories add constraint svc_categories_slug_key UNIQUE (slug);

alter table public.svc_categories add constraint svc_categories_status_check CHECK ((status = ANY (ARRAY['active'::text, 'coming_soon'::text])));

alter table public.svc_category_fields add constraint svc_category_fields_applies_to_check CHECK ((applies_to = ANY (ARRAY['order'::text, 'provider'::text])));

alter table public.svc_category_fields add constraint svc_category_fields_field_type_check CHECK ((field_type = ANY (ARRAY['text'::text, 'number'::text, 'select'::text, 'multiselect'::text, 'boolean'::text, 'date'::text, 'photo'::text, 'location'::text, 'textarea'::text])));

alter table public.svc_category_fields add constraint svc_category_fields_owner_chk CHECK (((category_id IS NOT NULL) OR (service_id IS NOT NULL)));

alter table public.svc_category_fields add constraint svc_category_fields_pkey PRIMARY KEY (id);

alter table public.svc_collections add constraint svc_collections_amount_check CHECK ((amount > (0)::numeric));

alter table public.svc_collections add constraint svc_collections_method_check CHECK ((method = ANY (ARRAY['cash'::text, 'instapay'::text, 'vodafone_cash'::text, 'bank_transfer'::text, 'wallet'::text, 'other'::text])));

alter table public.svc_collections add constraint svc_collections_pkey PRIMARY KEY (id);

alter table public.svc_collections add constraint svc_collections_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text, 'reversed'::text])));

alter table public.svc_commission_adjustments add constraint svc_commission_adjustments_pkey PRIMARY KEY (id);

alter table public.svc_commissions add constraint svc_commissions_amount_check CHECK ((amount >= (0)::numeric));

alter table public.svc_commissions add constraint svc_commissions_base_amount_check CHECK ((base_amount >= (0)::numeric));

alter table public.svc_commissions add constraint svc_commissions_job_id_key UNIQUE (job_id);

alter table public.svc_commissions add constraint svc_commissions_order_id_key UNIQUE (order_id);

alter table public.svc_commissions add constraint svc_commissions_pkey PRIMARY KEY (id);

alter table public.svc_commissions add constraint svc_commissions_rate_check CHECK (((rate >= (0)::numeric) AND (rate <= (1)::numeric)));

alter table public.svc_commissions add constraint svc_commissions_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'invoiced'::text, 'collected'::text, 'waived'::text, 'refunded'::text, 'settled'::text, 'partially_settled'::text])));

alter table public.svc_conversations add constraint svc_conversations_kind_check CHECK ((kind = ANY (ARRAY['order'::text, 'job'::text, 'support'::text])));

alter table public.svc_conversations add constraint svc_conversations_order_id_key UNIQUE (order_id);

alter table public.svc_conversations add constraint svc_conversations_pkey PRIMARY KEY (id);

alter table public.svc_device_tokens add constraint svc_device_tokens_pkey PRIMARY KEY (id);

alter table public.svc_device_tokens add constraint svc_device_tokens_platform_check CHECK ((platform = ANY (ARRAY['android'::text, 'ios'::text, 'web'::text])));

alter table public.svc_device_tokens add constraint svc_device_tokens_token_key UNIQUE (token);

alter table public.svc_discipline_events add constraint svc_discipline_events_event_check CHECK ((event = ANY (ARRAY['on_time'::text, 'five_star'::text, 'late'::text, 'cancel_after_accept'::text, 'no_show'::text, 'manual'::text, 'restore'::text])));

alter table public.svc_discipline_events add constraint svc_discipline_events_pkey PRIMARY KEY (id);

alter table public.svc_disputes add constraint svc_disputes_pkey PRIMARY KEY (id);

alter table public.svc_disputes add constraint svc_disputes_status_check CHECK ((status = ANY (ARRAY['open'::text, 'resolved_refund'::text, 'resolved_repair'::text, 'resolved_reject'::text])));

alter table public.svc_fair_prices add constraint svc_fair_prices_pkey PRIMARY KEY (service_id, area_id);

alter table public.svc_favorites add constraint svc_favorites_pkey PRIMARY KEY (resident_id, provider_id);

alter table public.svc_governorates add constraint svc_governorates_pkey PRIMARY KEY (id);

alter table public.svc_governorates add constraint svc_governorates_slug_key UNIQUE (slug);

alter table public.svc_job_agreements add constraint svc_job_agreements_order_id_key UNIQUE (order_id);

alter table public.svc_job_agreements add constraint svc_job_agreements_pkey PRIMARY KEY (id);

alter table public.svc_job_agreements add constraint svc_job_agreements_price_check CHECK ((price > (0)::numeric));

alter table public.svc_job_events add constraint svc_job_events_actor_check CHECK ((actor = ANY (ARRAY['resident'::text, 'provider'::text, 'admin'::text, 'system'::text])));

alter table public.svc_job_events add constraint svc_job_events_pkey PRIMARY KEY (id);

alter table public.svc_job_listings add constraint svc_job_listings_pkey PRIMARY KEY (id);

alter table public.svc_job_listings add constraint svc_job_listings_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'pending_review'::text, 'published'::text, 'rejected'::text, 'closed'::text, 'expired'::text])));

alter table public.svc_job_listings add constraint svc_job_listings_wage_unit_check CHECK ((wage_unit = ANY (ARRAY['day'::text, 'hour'::text, 'job'::text, 'month'::text])));

alter table public.svc_jobs add constraint svc_jobs_agreed_price_check CHECK ((agreed_price >= (0)::numeric));

alter table public.svc_jobs add constraint svc_jobs_cancelled_by_check CHECK ((cancelled_by = ANY (ARRAY['resident'::text, 'provider'::text, 'admin'::text, 'system'::text])));

alter table public.svc_jobs add constraint svc_jobs_code_key UNIQUE (code);

alter table public.svc_jobs add constraint svc_jobs_final_price_check CHECK ((final_price >= (0)::numeric));

alter table public.svc_jobs add constraint svc_jobs_order_id_key UNIQUE (order_id);

alter table public.svc_jobs add constraint svc_jobs_pkey PRIMARY KEY (id);

alter table public.svc_jobs add constraint svc_jobs_status_check CHECK ((status = ANY (ARRAY['scheduled'::text, 'in_progress'::text, 'provider_done'::text, 'completed'::text, 'cancelled'::text, 'disputed'::text])));

alter table public.svc_local_posts add constraint svc_local_posts_audience_scope_check CHECK ((audience_scope = ANY (ARRAY['country'::text, 'governorate'::text, 'area'::text, 'village'::text])));

alter table public.svc_local_posts add constraint svc_local_posts_kind_check CHECK ((kind = ANY (ARRAY['news'::text, 'announcement'::text, 'event'::text, 'alert'::text, 'sports'::text, 'initiative'::text, 'match_result'::text])));

alter table public.svc_local_posts add constraint svc_local_posts_pkey PRIMARY KEY (id);

alter table public.svc_local_posts add constraint svc_local_posts_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'pending_review'::text, 'published'::text, 'rejected'::text, 'archived'::text])));

alter table public.svc_message_reads add constraint svc_message_reads_pkey PRIMARY KEY (conversation_id, user_id);

alter table public.svc_messages add constraint svc_messages_kind_check CHECK ((kind = ANY (ARRAY['text'::text, 'photo'::text, 'system'::text])));

alter table public.svc_messages add constraint svc_messages_pkey PRIMARY KEY (id);

alter table public.svc_messages add constraint svc_messages_sender_role_check CHECK ((sender_role = ANY (ARRAY['resident'::text, 'provider'::text, 'admin'::text])));

alter table public.svc_notification_prefs add constraint svc_notification_prefs_pkey PRIMARY KEY (user_id);

alter table public.svc_notifications add constraint svc_notifications_pkey PRIMARY KEY (id);

alter table public.svc_offers add constraint svc_offers_discount_type_check CHECK ((discount_type = ANY (ARRAY['percent'::text, 'amount'::text])));

alter table public.svc_offers add constraint svc_offers_pkey PRIMARY KEY (id);

alter table public.svc_offers add constraint svc_offers_value_check CHECK ((value > (0)::numeric));

alter table public.svc_order_media add constraint svc_order_media_byte_size_check CHECK (((byte_size IS NULL) OR (byte_size <= 8388608)));

alter table public.svc_order_media add constraint svc_order_media_kind_check CHECK ((kind = ANY (ARRAY['photo'::text, 'video'::text, 'doc'::text])));

alter table public.svc_order_media add constraint svc_order_media_pkey PRIMARY KEY (id);

alter table public.svc_order_targets add constraint svc_order_targets_order_id_provider_id_key UNIQUE (order_id, provider_id);

alter table public.svc_order_targets add constraint svc_order_targets_pkey PRIMARY KEY (id);

alter table public.svc_order_targets add constraint svc_order_targets_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'quoted'::text, 'declined'::text, 'expired'::text, 'accepted'::text])));

alter table public.svc_orders add constraint svc_orders_cancelled_by_check CHECK ((cancelled_by = ANY (ARRAY['resident'::text, 'provider'::text, 'admin'::text, 'system'::text])));

alter table public.svc_orders add constraint svc_orders_code_key UNIQUE (code);

alter table public.svc_orders add constraint svc_orders_mode_check CHECK ((mode = ANY (ARRAY['direct'::text, 'quotes'::text])));

alter table public.svc_orders add constraint svc_orders_pkey PRIMARY KEY (id);

alter table public.svc_orders add constraint svc_orders_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'sent'::text, 'quoted'::text, 'agreed'::text, 'on_way'::text, 'arrived'::text, 'started'::text, 'provider_done'::text, 'completed'::text, 'cancelled'::text, 'disputed'::text, 'expired'::text])));

alter table public.svc_payout_items add constraint svc_payout_items_pkey PRIMARY KEY (payout_id, commission_id);

alter table public.svc_payouts add constraint svc_payouts_commission_check CHECK ((commission >= (0)::numeric));

alter table public.svc_payouts add constraint svc_payouts_gross_check CHECK ((gross >= (0)::numeric));

alter table public.svc_payouts add constraint svc_payouts_payout_no_key UNIQUE (payout_no);

alter table public.svc_payouts add constraint svc_payouts_pkey PRIMARY KEY (id);

alter table public.svc_payouts add constraint svc_payouts_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'approved'::text, 'paid'::text, 'cancelled'::text])));

alter table public.svc_permissions add constraint svc_permissions_pkey PRIMARY KEY (code);

alter table public.svc_post_comments add constraint svc_post_comments_pkey PRIMARY KEY (id);

alter table public.svc_post_comments add constraint svc_post_comments_status_check CHECK ((status = ANY (ARRAY['visible'::text, 'hidden'::text, 'deleted'::text])));

alter table public.svc_profiles add constraint svc_profiles_pkey PRIMARY KEY (user_id);

alter table public.svc_profiles add constraint svc_profiles_role_check CHECK ((role = ANY (ARRAY['resident'::text, 'provider'::text, 'admin'::text])));

alter table public.svc_provider_areas add constraint svc_provider_areas_pkey PRIMARY KEY (provider_id, village_id);

alter table public.svc_provider_categories add constraint svc_provider_categories_pkey PRIMARY KEY (provider_id, category_id);

alter table public.svc_provider_docs add constraint svc_provider_docs_kind_check CHECK ((kind = ANY (ARRAY['id_front'::text, 'id_back'::text, 'selfie'::text, 'reference'::text, 'license'::text, 'certificate'::text, 'commercial_register'::text, 'address_proof'::text, 'medical_license'::text, 'lawyer_license'::text, 'security_license'::text, 'vet_license'::text])));

alter table public.svc_provider_docs add constraint svc_provider_docs_pkey PRIMARY KEY (id);

alter table public.svc_provider_docs add constraint svc_provider_docs_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text, 'requested'::text, 'expired'::text])));

alter table public.svc_provider_hours add constraint svc_provider_hours_pkey PRIMARY KEY (provider_id, weekday);

alter table public.svc_provider_hours add constraint svc_provider_hours_weekday_check CHECK (((weekday >= 0) AND (weekday <= 6)));

alter table public.svc_provider_portfolio add constraint svc_provider_portfolio_pkey PRIMARY KEY (id);

alter table public.svc_provider_services add constraint svc_provider_services_pkey PRIMARY KEY (provider_id, service_id);

alter table public.svc_provider_specializations add constraint svc_provider_specializations_pkey PRIMARY KEY (provider_id, specialization_id);

alter table public.svc_provider_timeoff add constraint svc_provider_timeoff_pkey PRIMARY KEY (id);

alter table public.svc_provider_timeoff add constraint svc_provider_timeoff_provider_id_day_key UNIQUE (provider_id, day);

alter table public.svc_providers add constraint svc_providers_pkey PRIMARY KEY (id);

alter table public.svc_providers add constraint svc_providers_user_id_key UNIQUE (user_id);

alter table public.svc_providers add constraint svc_providers_verification_status_check CHECK ((verification_status = ANY (ARRAY['draft'::text, 'pending'::text, 'approved'::text, 'rejected'::text, 'suspended'::text, 'needs_docs'::text])));

alter table public.svc_providers add constraint svc_providers_years_experience_check CHECK (((years_experience >= 0) AND (years_experience <= 70)));

alter table public.svc_quote_events add constraint svc_quote_events_actor_check CHECK ((actor = ANY (ARRAY['resident'::text, 'provider'::text, 'admin'::text])));

alter table public.svc_quote_events add constraint svc_quote_events_kind_check CHECK ((kind = ANY (ARRAY['offer'::text, 'counter'::text, 'accept'::text, 'reject'::text, 'message'::text, 'withdrawn'::text])));

alter table public.svc_quote_events add constraint svc_quote_events_pkey PRIMARY KEY (id);

alter table public.svc_quotes add constraint svc_quotes_pkey PRIMARY KEY (id);

alter table public.svc_quotes add constraint svc_quotes_price_check CHECK ((price > (0)::numeric));

alter table public.svc_quotes add constraint svc_quotes_status_check CHECK ((status = ANY (ARRAY['sent'::text, 'accepted'::text, 'rejected'::text, 'countered'::text, 'withdrawn'::text, 'expired'::text])));

alter table public.svc_receipts add constraint svc_receipts_amount_check CHECK ((amount >= (0)::numeric));

alter table public.svc_receipts add constraint svc_receipts_order_id_key UNIQUE (order_id);

alter table public.svc_receipts add constraint svc_receipts_payment_method_check CHECK ((payment_method = ANY (ARRAY['direct'::text, 'cash'::text, 'instapay'::text, 'vodafone_cash'::text, 'other'::text])));

alter table public.svc_receipts add constraint svc_receipts_pkey PRIMARY KEY (id);

alter table public.svc_receipts add constraint svc_receipts_receipt_no_key UNIQUE (receipt_no);

alter table public.svc_referrals add constraint svc_referrals_code_key UNIQUE (code);

alter table public.svc_referrals add constraint svc_referrals_pkey PRIMARY KEY (id);

alter table public.svc_referrals add constraint svc_referrals_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'joined'::text, 'credited'::text])));

alter table public.svc_refunds add constraint svc_refunds_amount_check CHECK ((amount > (0)::numeric));

alter table public.svc_refunds add constraint svc_refunds_pkey PRIMARY KEY (id);

alter table public.svc_refunds add constraint svc_refunds_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text, 'paid'::text])));

alter table public.svc_reports add constraint svc_reports_pkey PRIMARY KEY (id);

alter table public.svc_reports add constraint svc_reports_reason_code_check CHECK ((reason_code = ANY (ARRAY['fake'::text, 'abuse'::text, 'spam'::text, 'wrong_info'::text, 'no_show'::text, 'price'::text, 'other'::text])));

alter table public.svc_reports add constraint svc_reports_status_check CHECK ((status = ANY (ARRAY['open'::text, 'in_review'::text, 'reviewing'::text, 'escalated'::text, 'resolved'::text, 'dismissed'::text])));

alter table public.svc_reports add constraint svc_reports_target_type_check CHECK ((target_type = ANY (ARRAY['provider'::text, 'order'::text, 'job'::text, 'review'::text, 'post'::text, 'comment'::text, 'user'::text, 'message'::text, 'job_listing'::text])));

alter table public.svc_reviews add constraint svc_reviews_order_id_key UNIQUE (order_id);

alter table public.svc_reviews add constraint svc_reviews_pkey PRIMARY KEY (id);

alter table public.svc_reviews add constraint svc_reviews_stars_check CHECK (((stars >= 1) AND (stars <= 5)));

alter table public.svc_role_permissions add constraint svc_role_permissions_pkey PRIMARY KEY (role_id, permission_code);

alter table public.svc_roles add constraint svc_roles_code_key UNIQUE (code);

alter table public.svc_roles add constraint svc_roles_pkey PRIMARY KEY (id);

alter table public.svc_roles add constraint svc_roles_scope_check CHECK ((scope = ANY (ARRAY['app'::text, 'admin'::text])));

alter table public.svc_service_areas add constraint svc_service_areas_pkey PRIMARY KEY (id);

alter table public.svc_service_areas add constraint svc_service_areas_service_id_village_id_key UNIQUE (service_id, village_id);

alter table public.svc_service_areas add constraint svc_service_areas_state_check CHECK ((state = ANY (ARRAY['available'::text, 'no_provider'::text, 'coming_soon'::text, 'disabled'::text, 'needs_verified_provider'::text, 'other_areas_only'::text])));

alter table public.svc_service_requirements add constraint svc_service_requirements_pkey PRIMARY KEY (id);

alter table public.svc_service_requirements add constraint svc_service_requirements_service_id_doc_kind_key UNIQUE (service_id, doc_kind);

alter table public.svc_service_watch add constraint svc_service_watch_pkey PRIMARY KEY (id);

alter table public.svc_service_watch add constraint svc_service_watch_user_id_service_id_key UNIQUE (user_id, service_id);

alter table public.svc_services add constraint svc_services_category_id_slug_key UNIQUE (category_id, slug);

alter table public.svc_services add constraint svc_services_pkey PRIMARY KEY (id);

alter table public.svc_settings add constraint svc_settings_id_check CHECK ((id = 1));

alter table public.svc_settings add constraint svc_settings_max_orders_per_day_chk CHECK (((max_orders_per_day >= 1) AND (max_orders_per_day <= 100)));

alter table public.svc_settings add constraint svc_settings_pkey PRIMARY KEY (id);

alter table public.svc_specializations add constraint svc_specializations_pkey PRIMARY KEY (id);

alter table public.svc_specializations add constraint svc_specializations_service_id_slug_key UNIQUE (service_id, slug);

alter table public.svc_sports_matches add constraint svc_sports_matches_pkey PRIMARY KEY (id);

alter table public.svc_sports_matches add constraint svc_sports_matches_status_check CHECK ((status = ANY (ARRAY['scheduled'::text, 'live'::text, 'finished'::text, 'postponed'::text])));

alter table public.svc_sports_teams add constraint svc_sports_teams_pkey PRIMARY KEY (id);

alter table public.svc_transactions add constraint svc_transactions_direction_check CHECK ((direction = ANY (ARRAY['in'::text, 'out'::text])));

alter table public.svc_transactions add constraint svc_transactions_idempotency_key_key UNIQUE (idempotency_key);

alter table public.svc_transactions add constraint svc_transactions_kind_check CHECK ((kind = ANY (ARRAY['job_value'::text, 'commission'::text, 'payout'::text, 'refund'::text, 'adjustment'::text])));

alter table public.svc_transactions add constraint svc_transactions_pkey PRIMARY KEY (id);

alter table public.svc_transactions add constraint svc_transactions_status_check CHECK ((status = ANY (ARRAY['posted'::text, 'void'::text])));

alter table public.svc_user_roles add constraint svc_user_roles_pkey PRIMARY KEY (user_id, role_id);

alter table public.svc_villages add constraint svc_villages_area_id_slug_key UNIQUE (area_id, slug);

alter table public.svc_villages add constraint svc_villages_kind_check CHECK ((kind = ANY (ARRAY['village'::text, 'izba'::text, 'hamlet'::text])));

alter table public.svc_villages add constraint svc_villages_pkey PRIMARY KEY (id);

alter table public.svc_admins add constraint svc_admins_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.svc_areas add constraint svc_areas_governorate_id_fkey FOREIGN KEY (governorate_id) REFERENCES svc_governorates(id) ON DELETE CASCADE;

alter table public.svc_areas add constraint svc_areas_parent_area_id_fkey FOREIGN KEY (parent_area_id) REFERENCES svc_areas(id) ON DELETE SET NULL;

alter table public.svc_categories add constraint svc_categories_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES svc_categories(id) ON DELETE SET NULL;

alter table public.svc_category_fields add constraint svc_category_fields_category_id_fkey FOREIGN KEY (category_id) REFERENCES svc_categories(id) ON DELETE CASCADE;

alter table public.svc_category_fields add constraint svc_category_fields_service_id_fkey FOREIGN KEY (service_id) REFERENCES svc_services(id) ON DELETE CASCADE;

alter table public.svc_collections add constraint svc_collections_commission_id_fkey FOREIGN KEY (commission_id) REFERENCES svc_commissions(id) ON DELETE SET NULL;

alter table public.svc_collections add constraint svc_collections_job_id_fkey FOREIGN KEY (job_id) REFERENCES svc_jobs(id) ON DELETE RESTRICT;

alter table public.svc_collections add constraint svc_collections_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE RESTRICT;

alter table public.svc_collections add constraint svc_collections_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE RESTRICT;

alter table public.svc_commission_adjustments add constraint svc_commission_adjustments_commission_id_fkey FOREIGN KEY (commission_id) REFERENCES svc_commissions(id) ON DELETE CASCADE;

alter table public.svc_commissions add constraint svc_commissions_job_id_fkey FOREIGN KEY (job_id) REFERENCES svc_jobs(id) ON DELETE RESTRICT;

alter table public.svc_commissions add constraint svc_commissions_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE RESTRICT;

alter table public.svc_commissions add constraint svc_commissions_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE RESTRICT;

alter table public.svc_conversations add constraint svc_conversations_job_id_fkey FOREIGN KEY (job_id) REFERENCES svc_jobs(id) ON DELETE CASCADE;

alter table public.svc_conversations add constraint svc_conversations_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE CASCADE;

alter table public.svc_conversations add constraint svc_conversations_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE SET NULL;

alter table public.svc_discipline_events add constraint svc_discipline_events_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_disputes add constraint svc_disputes_job_id_fkey FOREIGN KEY (job_id) REFERENCES svc_jobs(id) ON DELETE SET NULL;

alter table public.svc_disputes add constraint svc_disputes_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE CASCADE;

alter table public.svc_fair_prices add constraint svc_fair_prices_area_id_fkey FOREIGN KEY (area_id) REFERENCES svc_areas(id) ON DELETE CASCADE;

alter table public.svc_fair_prices add constraint svc_fair_prices_service_id_fkey FOREIGN KEY (service_id) REFERENCES svc_services(id) ON DELETE CASCADE;

alter table public.svc_favorites add constraint svc_favorites_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_favorites add constraint svc_favorites_resident_id_fkey FOREIGN KEY (resident_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.svc_job_agreements add constraint svc_job_agreements_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE CASCADE;

alter table public.svc_job_agreements add constraint svc_job_agreements_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE RESTRICT;

alter table public.svc_job_agreements add constraint svc_job_agreements_quote_id_fkey FOREIGN KEY (quote_id) REFERENCES svc_quotes(id) ON DELETE SET NULL;

alter table public.svc_job_events add constraint svc_job_events_job_id_fkey FOREIGN KEY (job_id) REFERENCES svc_jobs(id) ON DELETE CASCADE;

alter table public.svc_job_listings add constraint svc_job_listings_area_id_fkey FOREIGN KEY (area_id) REFERENCES svc_areas(id) ON DELETE SET NULL;

alter table public.svc_job_listings add constraint svc_job_listings_governorate_id_fkey FOREIGN KEY (governorate_id) REFERENCES svc_governorates(id) ON DELETE SET NULL;

alter table public.svc_job_listings add constraint svc_job_listings_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id) ON DELETE SET NULL;

alter table public.svc_jobs add constraint svc_jobs_agreement_id_fkey FOREIGN KEY (agreement_id) REFERENCES svc_job_agreements(id) ON DELETE SET NULL;

alter table public.svc_jobs add constraint svc_jobs_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE CASCADE;

alter table public.svc_jobs add constraint svc_jobs_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE RESTRICT;

alter table public.svc_jobs add constraint svc_jobs_service_id_fkey FOREIGN KEY (service_id) REFERENCES svc_services(id) ON DELETE SET NULL;

alter table public.svc_jobs add constraint svc_jobs_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id) ON DELETE SET NULL;

alter table public.svc_local_posts add constraint svc_local_posts_area_id_fkey FOREIGN KEY (area_id) REFERENCES svc_areas(id) ON DELETE SET NULL;

alter table public.svc_local_posts add constraint svc_local_posts_governorate_id_fkey FOREIGN KEY (governorate_id) REFERENCES svc_governorates(id) ON DELETE SET NULL;

alter table public.svc_local_posts add constraint svc_local_posts_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id) ON DELETE SET NULL;

alter table public.svc_message_reads add constraint svc_message_reads_conversation_id_fkey FOREIGN KEY (conversation_id) REFERENCES svc_conversations(id) ON DELETE CASCADE;

alter table public.svc_messages add constraint svc_messages_conversation_id_fkey FOREIGN KEY (conversation_id) REFERENCES svc_conversations(id) ON DELETE CASCADE;

alter table public.svc_messages add constraint svc_messages_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE CASCADE;

alter table public.svc_notifications add constraint svc_notifications_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE CASCADE;

alter table public.svc_notifications add constraint svc_notifications_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.svc_offers add constraint svc_offers_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_offers add constraint svc_offers_service_id_fkey FOREIGN KEY (service_id) REFERENCES svc_services(id) ON DELETE CASCADE;

alter table public.svc_order_media add constraint svc_order_media_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE CASCADE;

alter table public.svc_order_targets add constraint svc_order_targets_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE CASCADE;

alter table public.svc_order_targets add constraint svc_order_targets_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_orders add constraint svc_orders_category_id_fkey FOREIGN KEY (category_id) REFERENCES svc_categories(id);

alter table public.svc_orders add constraint svc_orders_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id);

alter table public.svc_orders add constraint svc_orders_resident_id_fkey FOREIGN KEY (resident_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.svc_orders add constraint svc_orders_service_id_fkey FOREIGN KEY (service_id) REFERENCES svc_services(id);

alter table public.svc_orders add constraint svc_orders_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id);

alter table public.svc_payout_items add constraint svc_payout_items_commission_id_fkey FOREIGN KEY (commission_id) REFERENCES svc_commissions(id) ON DELETE RESTRICT;

alter table public.svc_payout_items add constraint svc_payout_items_payout_id_fkey FOREIGN KEY (payout_id) REFERENCES svc_payouts(id) ON DELETE CASCADE;

alter table public.svc_payouts add constraint svc_payouts_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE RESTRICT;

alter table public.svc_post_comments add constraint svc_post_comments_post_id_fkey FOREIGN KEY (post_id) REFERENCES svc_local_posts(id) ON DELETE CASCADE;

alter table public.svc_profiles add constraint svc_profiles_area_id_fkey FOREIGN KEY (area_id) REFERENCES svc_areas(id);

alter table public.svc_profiles add constraint svc_profiles_governorate_id_fkey FOREIGN KEY (governorate_id) REFERENCES svc_governorates(id);

alter table public.svc_profiles add constraint svc_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.svc_profiles add constraint svc_profiles_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id);

alter table public.svc_provider_areas add constraint svc_provider_areas_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_provider_areas add constraint svc_provider_areas_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id) ON DELETE CASCADE;

alter table public.svc_provider_categories add constraint svc_provider_categories_category_id_fkey FOREIGN KEY (category_id) REFERENCES svc_categories(id) ON DELETE CASCADE;

alter table public.svc_provider_categories add constraint svc_provider_categories_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_provider_docs add constraint svc_provider_docs_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_provider_hours add constraint svc_provider_hours_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_provider_portfolio add constraint svc_provider_portfolio_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_provider_services add constraint svc_provider_services_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_provider_services add constraint svc_provider_services_service_id_fkey FOREIGN KEY (service_id) REFERENCES svc_services(id) ON DELETE CASCADE;

alter table public.svc_provider_specializations add constraint svc_provider_specializations_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_provider_specializations add constraint svc_provider_specializations_specialization_id_fkey FOREIGN KEY (specialization_id) REFERENCES svc_specializations(id) ON DELETE CASCADE;

alter table public.svc_provider_timeoff add constraint svc_provider_timeoff_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_providers add constraint svc_providers_area_id_fkey FOREIGN KEY (area_id) REFERENCES svc_areas(id);

alter table public.svc_providers add constraint svc_providers_category_id_fkey FOREIGN KEY (category_id) REFERENCES svc_categories(id);

alter table public.svc_providers add constraint svc_providers_governorate_id_fkey FOREIGN KEY (governorate_id) REFERENCES svc_governorates(id);

alter table public.svc_providers add constraint svc_providers_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table public.svc_providers add constraint svc_providers_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id);

alter table public.svc_quote_events add constraint svc_quote_events_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE CASCADE;

alter table public.svc_quote_events add constraint svc_quote_events_quote_id_fkey FOREIGN KEY (quote_id) REFERENCES svc_quotes(id) ON DELETE CASCADE;

alter table public.svc_quotes add constraint svc_quotes_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE CASCADE;

alter table public.svc_quotes add constraint svc_quotes_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_receipts add constraint svc_receipts_collection_id_fkey FOREIGN KEY (collection_id) REFERENCES svc_collections(id) ON DELETE SET NULL;

alter table public.svc_receipts add constraint svc_receipts_job_id_fkey FOREIGN KEY (job_id) REFERENCES svc_jobs(id) ON DELETE SET NULL;

alter table public.svc_receipts add constraint svc_receipts_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE RESTRICT;

alter table public.svc_receipts add constraint svc_receipts_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id);

alter table public.svc_receipts add constraint svc_receipts_resident_id_fkey FOREIGN KEY (resident_id) REFERENCES auth.users(id);

alter table public.svc_referrals add constraint svc_referrals_invitee_id_fkey FOREIGN KEY (invitee_id) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table public.svc_referrals add constraint svc_referrals_referrer_id_fkey FOREIGN KEY (referrer_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.svc_refunds add constraint svc_refunds_dispute_id_fkey FOREIGN KEY (dispute_id) REFERENCES svc_disputes(id) ON DELETE SET NULL;

alter table public.svc_refunds add constraint svc_refunds_job_id_fkey FOREIGN KEY (job_id) REFERENCES svc_jobs(id) ON DELETE SET NULL;

alter table public.svc_refunds add constraint svc_refunds_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE RESTRICT;

alter table public.svc_reviews add constraint svc_reviews_job_id_fkey FOREIGN KEY (job_id) REFERENCES svc_jobs(id) ON DELETE SET NULL;

alter table public.svc_reviews add constraint svc_reviews_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE CASCADE;

alter table public.svc_reviews add constraint svc_reviews_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE CASCADE;

alter table public.svc_role_permissions add constraint svc_role_permissions_permission_code_fkey FOREIGN KEY (permission_code) REFERENCES svc_permissions(code) ON DELETE CASCADE;

alter table public.svc_role_permissions add constraint svc_role_permissions_role_id_fkey FOREIGN KEY (role_id) REFERENCES svc_roles(id) ON DELETE CASCADE;

alter table public.svc_service_areas add constraint svc_service_areas_service_id_fkey FOREIGN KEY (service_id) REFERENCES svc_services(id) ON DELETE CASCADE;

alter table public.svc_service_areas add constraint svc_service_areas_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id) ON DELETE CASCADE;

alter table public.svc_service_requirements add constraint svc_service_requirements_service_id_fkey FOREIGN KEY (service_id) REFERENCES svc_services(id) ON DELETE CASCADE;

alter table public.svc_service_watch add constraint svc_service_watch_service_id_fkey FOREIGN KEY (service_id) REFERENCES svc_services(id) ON DELETE CASCADE;

alter table public.svc_service_watch add constraint svc_service_watch_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.svc_services add constraint svc_services_category_id_fkey FOREIGN KEY (category_id) REFERENCES svc_categories(id) ON DELETE CASCADE;

alter table public.svc_specializations add constraint svc_specializations_service_id_fkey FOREIGN KEY (service_id) REFERENCES svc_services(id) ON DELETE CASCADE;

alter table public.svc_sports_matches add constraint svc_sports_matches_away_team_id_fkey FOREIGN KEY (away_team_id) REFERENCES svc_sports_teams(id) ON DELETE CASCADE;

alter table public.svc_sports_matches add constraint svc_sports_matches_home_team_id_fkey FOREIGN KEY (home_team_id) REFERENCES svc_sports_teams(id) ON DELETE CASCADE;

alter table public.svc_sports_matches add constraint svc_sports_matches_post_id_fkey FOREIGN KEY (post_id) REFERENCES svc_local_posts(id) ON DELETE SET NULL;

alter table public.svc_sports_matches add constraint svc_sports_matches_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id) ON DELETE SET NULL;

alter table public.svc_sports_teams add constraint svc_sports_teams_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id) ON DELETE SET NULL;

alter table public.svc_transactions add constraint svc_transactions_job_id_fkey FOREIGN KEY (job_id) REFERENCES svc_jobs(id) ON DELETE RESTRICT;

alter table public.svc_transactions add constraint svc_transactions_order_id_fkey FOREIGN KEY (order_id) REFERENCES svc_orders(id) ON DELETE RESTRICT;

alter table public.svc_transactions add constraint svc_transactions_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id) ON DELETE RESTRICT;

alter table public.svc_user_roles add constraint svc_user_roles_role_id_fkey FOREIGN KEY (role_id) REFERENCES svc_roles(id) ON DELETE CASCADE;

alter table public.svc_user_roles add constraint svc_user_roles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

alter table public.svc_villages add constraint svc_villages_area_id_fkey FOREIGN KEY (area_id) REFERENCES svc_areas(id) ON DELETE CASCADE;

alter table public.svc_villages add constraint svc_villages_parent_village_id_fkey FOREIGN KEY (parent_village_id) REFERENCES svc_villages(id) ON DELETE SET NULL;

;

;

;

commit;

CREATE OR REPLACE FUNCTION public.svc_accept_quote(p_quote uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); q public.svc_quotes; o public.svc_orders;
begin
  select * into q from public.svc_quotes where id = p_quote;
  if q.id is null then raise exception 'العرض مش موجود' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = q.order_id;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  return public.svc_agree(o.id, q.id, q.price);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_audit(p_entity text DEFAULT NULL::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('audit.read');
  return coalesce((select jsonb_agg(t) from (
    select a.id, a.actor, a.action, a.entity, a.entity_id, a.meta, a.created_at, pf.full_name as actor_name
      from svc_audit a left join svc_profiles pf on pf.user_id = a.actor
     where (p_entity is null or a.entity = p_entity) order by a.created_at desc limit p_limit) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_categories()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('catalog.read');
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', c.id, 'slug', c.slug, 'name_ar', c.name_ar, 'icon', c.icon, 'color', c.color,
      'sort', c.sort, 'is_active', c.is_active, 'status', c.status, 'parent_id', c.parent_id,
      'level', c.level, 'is_hidden', c.is_hidden,
      'description_ar', c.description_ar, 'image_url', c.image_url,
      'requires_verification', c.requires_verification, 'is_test', c.is_test,
      'services_count', (select count(*) from public.svc_services s
                          where s.category_id = c.id
                             or s.category_id in (select x.id from public.svc_categories x where x.parent_id = c.id)),
      'providers_count', (select count(distinct ps.provider_id) from public.svc_provider_services ps
                           where ps.is_active
                             and (ps.service_id in (select s.id from public.svc_services s where s.category_id = c.id)
                               or ps.service_id in (select s.id from public.svc_services s
                                                     where s.category_id in (select x.id from public.svc_categories x where x.parent_id = c.id)))),
      'orders_count', (select count(*) from public.svc_orders o
                        where o.category_id = c.id
                           or o.category_id in (select x.id from public.svc_categories x where x.parent_id = c.id)),
      'services', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'slug', s.slug, 'name_ar', s.name_ar,
           'icon', s.icon, 'sort', s.sort, 'is_active', s.is_active, 'needs_license', s.needs_license,
           'description_ar', s.description_ar,
           'specializations_count', (select count(*) from public.svc_specializations sp where sp.service_id = s.id and sp.is_active),
           'providers_count', (select count(distinct ps.provider_id) from public.svc_provider_services ps where ps.service_id = s.id and ps.is_active),
           'orders_count', (select count(*) from public.svc_orders o where o.service_id = s.id)
         ) order by s.sort, s.name_ar)
         from public.svc_services s where s.category_id = c.id), '[]'::jsonb),
      'subs', coalesce((select jsonb_agg(jsonb_build_object(
           'id', sb.id, 'slug', sb.slug, 'name_ar', sb.name_ar, 'icon', sb.icon, 'sort', sb.sort,
           'is_active', sb.is_active, 'status', sb.status, 'is_hidden', sb.is_hidden, 'level', sb.level,
           'services_count', (select count(*) from public.svc_services s where s.category_id = sb.id),
           'providers_count', (select count(distinct ps.provider_id) from public.svc_provider_services ps
                                join public.svc_services s on s.id = ps.service_id
                               where s.category_id = sb.id and ps.is_active),
           'orders_count', (select count(*) from public.svc_orders o where o.category_id = sb.id),
           'services', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'slug', s.slug, 'name_ar', s.name_ar,
                'sort', s.sort, 'is_active', s.is_active, 'needs_license', s.needs_license,
                'specializations_count', (select count(*) from public.svc_specializations sp where sp.service_id = s.id and sp.is_active),
                'providers_count', (select count(distinct ps.provider_id) from public.svc_provider_services ps where ps.service_id = s.id and ps.is_active),
                'orders_count', (select count(*) from public.svc_orders o where o.service_id = s.id)
              ) order by s.sort, s.name_ar)
              from public.svc_services s where s.category_id = sb.id), '[]'::jsonb)
         ) order by sb.sort, sb.name_ar)
         from public.svc_categories sb where sb.parent_id = c.id), '[]'::jsonb),
      'fields', coalesce((select jsonb_agg(to_jsonb(f) order by f.sort) from public.svc_category_fields f where f.category_id = c.id), '[]'::jsonb)
    ) order by c.sort, c.name_ar)
    from public.svc_categories c where c.parent_id is null), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_category_field_delete(p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('catalog.write');
  delete from svc_category_fields where id = p_id;
  return jsonb_build_object('ok', true);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_category_field_save(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare fid uuid;
begin
  perform svc_require_permission('catalog.write');
  if (p->>'id') is null then
    insert into svc_category_fields(category_id, service_id, code, label_ar, field_type, options, is_required, sort, is_active, help_ar, applies_to)
    values (nullif(p->>'category_id','')::uuid, nullif(p->>'service_id','')::uuid, p->>'code', p->>'label_ar',
            coalesce(p->>'field_type','text'), coalesce(p->'options','[]'::jsonb), coalesce((p->>'is_required')::boolean,false),
            coalesce((p->>'sort')::int,0), coalesce((p->>'is_active')::boolean,true), p->>'help_ar', coalesce(p->>'applies_to','order'))
    returning id into fid;
  else
    update svc_category_fields set
      label_ar = coalesce(p->>'label_ar', label_ar), field_type = coalesce(p->>'field_type', field_type),
      options = coalesce(p->'options', options), is_required = coalesce((p->>'is_required')::boolean, is_required),
      sort = coalesce((p->>'sort')::int, sort), is_active = coalesce((p->>'is_active')::boolean, is_active),
      help_ar = coalesce(p->>'help_ar', help_ar)
    where id = (p->>'id')::uuid returning id into fid;
  end if;
  return jsonb_build_object('ok', true, 'id', fid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_category_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c public.svc_categories;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if coalesce(p->>'id','') <> '' then
    update public.svc_categories set
      name_ar = coalesce(p->>'name', name_ar),
      icon = coalesce(p->>'icon', icon),
      color = coalesce(p->>'color', color),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active),
      status = coalesce(p->>'status', status),
      description_ar = coalesce(p->>'description', description_ar),
      image_url = coalesce(p->>'image_url', image_url),
      is_hidden = coalesce((p->>'is_hidden')::boolean, is_hidden),
      requires_verification = coalesce((p->>'requires_verification')::boolean, requires_verification),
      parent_id = case when p ? 'parent_id' then nullif(p->>'parent_id','')::uuid else parent_id end
     where id = (p->>'id')::uuid returning * into c;
  else
    insert into public.svc_categories(slug, name_ar, icon, color, sort, status, parent_id, description_ar, image_url)
    values (coalesce(p->>'slug','cat-'||substr(gen_random_uuid()::text,1,6)), p->>'name', p->>'icon', p->>'color',
            coalesce((p->>'sort')::int,100), coalesce(p->>'status','coming_soon'),
            nullif(p->>'parent_id','')::uuid, p->>'description', p->>'image_url')
    returning * into c;
  end if;
  if c.id is null then raise exception 'القسم مش موجود' using errcode='P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'category_save','category',c.id::text,p);
  return to_jsonb(c);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_category_stats()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', c.id, 'slug', c.slug, 'name', c.name_ar, 'level', c.level,
      'parent', p.name_ar, 'status', c.status, 'is_active', c.is_active, 'is_hidden', c.is_hidden,
      'services', (select count(*) from public.svc_services s where s.category_id = c.id or s.category_id in (select id from public.svc_categories x where x.parent_id = c.id)),
      'providers', (select count(distinct ps.provider_id) from public.svc_provider_services ps
                     join public.svc_services s on s.id = ps.service_id
                    where s.category_id = c.id or s.category_id in (select id from public.svc_categories x where x.parent_id = c.id)),
      'orders', (select count(*) from public.svc_orders o where o.category_id = c.id or o.category_id in (select id from public.svc_categories x where x.parent_id = c.id))
    ) order by c.level, c.sort), '[]'::jsonb)
  from public.svc_categories c left join public.svc_categories p on p.id = c.parent_id;
$function$;

CREATE OR REPLACE FUNCTION public.svc_admin_collection_review(p_id uuid, p_approve boolean, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c svc_collections;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('finance.collect_review');
  select * into c from svc_collections where id = p_id for update;
  if c.id is null then raise exception 'التحصيل مش موجود' using errcode = 'P0001'; end if;
  if c.status <> 'pending' then raise exception 'التحصيل ده اتراجع قبل كده (%)', c.status using errcode = 'P0001'; end if;
  if p_approve and public.svc_dispute_open_for(c.job_id, c.order_id) then
    raise exception 'فيه نزاع مفتوح على الشغلانة — اعتماد التحصيل موقوف لحد قرار الإدارة' using errcode = 'P0001';
  end if;
  if p_approve then
    update svc_collections set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now(), review_note = p_note where id = c.id;
    update svc_commissions set status = 'collected', collected_at = now()
     where id = c.commission_id and status <> 'collected';
    insert into svc_transactions(kind, job_id, order_id, provider_id, amount, direction, method, reference, idempotency_key, created_by)
    values ('commission', c.job_id, c.order_id, c.provider_id, c.amount, 'in', c.method, c.reference,
            'collection:' || c.id, auth.uid())
    on conflict (idempotency_key) do nothing;
    perform svc_notify(c.submitted_by, 'finance', 'تم اعتماد تحصيل العمولة', 'التحصيل بقيمة ' || c.amount || ' جنيه اتعتمد.', c.order_id);
  else
    update svc_collections set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(), review_note = p_note where id = c.id;
    perform svc_notify(c.submitted_by, 'finance', 'التحصيل اترفض', coalesce(p_note, 'راجع الإدارة.'), c.order_id);
  end if;
  return jsonb_build_object('ok', true, 'status', case when p_approve then 'approved' else 'rejected' end);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_commission_adjust(p_commission uuid, p_base numeric, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
begin
  perform public.svc_require_permission('finance.settings');
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  return public.svc_commission_adjust(p_commission, p_base, p_reason);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_commission_set(p_rate numeric, p_after numeric DEFAULT NULL::numeric, p_promo_until timestamp with time zone DEFAULT NULL::timestamp with time zone, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('finance.settings');
  if p_rate is null or p_rate < 0 or p_rate > 1 then raise exception 'نسبة العمولة لازم تكون بين 0 و 1' using errcode = 'P0001'; end if;
  if p_after is not null and (p_after < 0 or p_after > 1) then raise exception 'نسبة ما بعد الفترة لازم بين 0 و 1' using errcode = 'P0001'; end if;
  update svc_settings set commission_rate = p_rate,
    commission_rate_after = coalesce(p_after, commission_rate_after),
    commission_promo_until = coalesce(p_promo_until, commission_promo_until), updated_at = now()
   where id = 1;
  return jsonb_build_object('ok', true, 'rate', svc_commission_rate());
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_commission_waive(p_commission uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare c public.svc_commissions;
begin
  perform public.svc_require_permission('finance.settings');
  if p_reason is null or btrim(p_reason) = '' then raise exception 'السبب مطلوب' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_reason, true);
  select * into c from public.svc_commissions where id = p_commission for update;
  if c.id is null then raise exception 'العمولة مش موجودة' using errcode = 'P0001'; end if;
  if c.status = 'collected' then raise exception 'العمولة اتحصلت — اعمل قيد عكسي' using errcode = 'P0001'; end if;
  update public.svc_commissions set status = 'waived' where id = c.id;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'commission_waive', 'commission', c.id::text,
          jsonb_build_object('before', jsonb_build_object('status', c.status, 'amount', c.amount),
                             'after', jsonb_build_object('status', 'waived')));
  return jsonb_build_object('ok', true, 'status', 'waived');
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_commissions(p_status text DEFAULT 'all'::text, p_limit integer DEFAULT 100, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('finance.read');
  return coalesce((select jsonb_agg(t) from (
    select c.id, c.base_amount, c.rate, c.amount, c.status, c.created_at, c.collected_at, c.due_at,
           j.code as job_code, pr.display_name as provider_name, pr.phone as provider_phone
      from svc_commissions c join svc_jobs j on j.id = c.job_id left join svc_providers pr on pr.id = c.provider_id
     where (p_status = 'all' or c.status = p_status) order by c.created_at desc limit p_limit offset p_offset) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_dashboard()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare out jsonb;
begin
  perform svc_require_permission('dashboard.read');
  select jsonb_build_object(
    'users', (select count(*) from svc_profiles where not is_test),
    'residents', (select count(*) from svc_profiles where role = 'resident' and not is_test),
    'providers', (select count(*) from svc_providers where not is_test),
    'providers_pending', (select count(*) from svc_providers where verification_status = 'pending' and not is_test),
    'orders', (select count(*) from svc_orders where not is_test),
    'orders_open', (select count(*) from svc_orders where status in ('sent','quoted','agreed','on_way','arrived','started','provider_done') and not is_test),
    'jobs', (select count(*) from svc_jobs where not is_test),
    'jobs_completed', (select count(*) from svc_jobs where status = 'completed' and not is_test),
    'completion_rate', coalesce((select round(100.0 * count(*) filter (where status = 'completed') / greatest(count(*),1), 1) from svc_jobs where not is_test), 0),
    'gmv', (select coalesce(sum(amount),0) from svc_transactions where kind = 'job_value' and status = 'posted'),
    'commission_accrued', (select coalesce(sum(amount),0) from svc_commissions where status <> 'waived'),
    'commission_collected', (select coalesce(sum(amount),0) from svc_commissions where status = 'collected'),
    'commission_pending', (select coalesce(sum(amount),0) from svc_commissions where status in ('pending','invoiced')),
    'collections_pending', (select count(*) from svc_collections where status = 'pending'),
    'refunds_pending', (select count(*) from svc_refunds where status = 'pending'),
    'disputes_open', (select count(*) from svc_disputes where status = 'open'),
    'reports_open', (select count(*) from svc_reports where status in ('open','in_review')),
    'posts_pending', (select count(*) from svc_local_posts where status = 'pending_review'),
    'listings_pending', (select count(*) from svc_job_listings where status = 'pending_review'),
    'commission_rate', svc_commission_rate(),
    'hide_test_data', (select hide_test_data from svc_settings where id = 1),
    'top_areas', (select coalesce(jsonb_agg(t),'[]'::jsonb) from (
        select coalesce(v.name_ar, a.name_ar, 'غير محدد') as name, count(o.id) as orders
          from svc_orders o left join svc_villages v on v.id = o.village_id left join svc_areas a on a.id = v.area_id
         group by 1 order by 2 desc limit 5) t)
  ) into out;
  return out;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_dispute_resolve(p_id uuid, p_status text, p_decision text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare d public.svc_disputes; o public.svc_orders; jid2 uuid;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform public.svc_require_admin();
  if p_status not in ('resolved_refund','resolved_repair','resolved_reject') then
    raise exception 'قرار غير معروف' using errcode = 'P0001';
  end if;
  select * into d from public.svc_disputes where id = p_id for update;
  if d.id is null then raise exception 'النزاع مش موجود' using errcode = 'P0001'; end if;
  if d.status <> 'open' then
    raise exception 'النزاع ده محسوم قبل كده (%)', d.status using errcode = 'P0001';
  end if;
  select * into o from public.svc_orders where id = d.order_id for update;
  -- النواة: القرار بيغيّر حالة الطلب بس. أي تسوية فلوس بتتحدد بعد مراجعة موديل الدفع.
  if p_status = 'resolved_refund' then
    update public.svc_orders set status = 'cancelled', cancelled_by = 'admin',
           cancel_reason = 'قرار الإدارة: إلغاء', updated_at = now() where id = o.id;
  elsif p_status = 'resolved_reject' then
    update public.svc_orders set status = 'completed', updated_at = now() where id = o.id;
  else
    update public.svc_orders set status = 'agreed', updated_at = now() where id = o.id;
  end if;
  if p_status = 'resolved_repair' then
    update public.svc_jobs set status = 'in_progress', updated_at = now()
     where order_id = o.id and status = 'scheduled' and started_at is not null
     returning id into jid2;
    if jid2 is not null then
      insert into public.svc_job_events(job_id, status, actor, actor_id, note)
      values (jid2, 'in_progress', 'admin', auth.uid(), 'رجوع للتنفيذ بعد قرار النزاع');
    end if;
  end if;
  update public.svc_disputes set status = p_status, decision = p_decision,
         decided_by = auth.uid(), decided_at = now() where id = d.id returning * into d;
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, auth.uid(), 'admin', 'قرار الإدارة: ' || coalesce(p_decision, p_status), 'system');
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'dispute_resolve', 'dispute', p_id::text, jsonb_build_object('status', p_status, 'decision', p_decision));
  return to_jsonb(d);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_disputes(p_status text DEFAULT 'open'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select coalesce(jsonb_agg(x order by x.created_at), '[]'::jsonb) into res from (
    select d.*, o.code, o.status as order_status, o.agreed_price, o.final_price, o.description,
           pr.display_name as provider_name, rr.full_name as resident_name,
           coalesce((select jsonb_agg(jsonb_build_object('role',m.sender_role,'body',m.body,'created_at',m.created_at) order by m.created_at)
              from public.svc_messages m where m.order_id = d.order_id), '[]'::jsonb) as messages
      from public.svc_disputes d
      join public.svc_orders o on o.id = d.order_id
      left join public.svc_providers pr on pr.id = o.provider_id
      left join public.svc_profiles rr on rr.user_id = o.resident_id
     where p_status = 'all' or d.status = p_status
     order by d.created_at limit 200) x;
  return res;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_doc_review(p_doc uuid, p_ok boolean, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare d public.svc_provider_docs;
begin
  perform public.svc_require_permission('users.verify');
  perform set_config('app.reason', coalesce(p_reason, p_note, ''), true);
  select * into d from public.svc_provider_docs where id = p_doc for update;
  if d.id is null then raise exception 'المستند مش موجود' using errcode = 'P0001'; end if;
  if p_ok is null then raise exception 'حدد القبول أو الرفض' using errcode = 'P0001'; end if;
  update public.svc_provider_docs
     set status = case when p_ok then 'approved' else 'rejected' end,
         note = coalesce(p_note, note),
         reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_doc returning * into d;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), case when p_ok then 'provider_doc_approve' else 'provider_doc_reject' end,
          'provider_doc', p_doc::text,
          jsonb_build_object('provider_id', d.provider_id, 'kind', d.kind, 'status', d.status, 'note', p_note));
  return jsonb_build_object('ok', true, 'doc_id', d.id, 'status', d.status);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_field_delete(p_id uuid, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  update public.svc_category_fields set is_active = false where id = p_id;
  if not found then raise exception 'الحقل مش موجود' using errcode='P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'field_delete','field',p_id::text,jsonb_build_object('reason',p_reason));
  return jsonb_build_object('ok', true, 'id', p_id, 'is_active', false);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_field_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare f public.svc_category_fields; ft text := p->>'field_type';
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if ft is not null and ft not in ('text','number','select','multiselect','boolean','date','photo','location','textarea') then
    raise exception 'نوع الحقل غير معروف: %', ft using errcode='P0001';
  end if;
  if coalesce(p->>'id','') <> '' then
    update public.svc_category_fields set
      label_ar = coalesce(p->>'label', label_ar),
      field_type = coalesce(ft, field_type),
      options = coalesce(p->'options', options),
      is_required = coalesce((p->>'is_required')::boolean, is_required),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active),
      help_ar = coalesce(p->>'help', help_ar),
      applies_to = coalesce(p->>'applies_to', applies_to)
     where id = (p->>'id')::uuid returning * into f;
  else
    insert into public.svc_category_fields(category_id, service_id, code, label_ar, field_type, options,
                                           is_required, sort, help_ar, applies_to)
    values (nullif(p->>'category_id','')::uuid, nullif(p->>'service_id','')::uuid, p->>'code', p->>'label',
            coalesce(ft,'text'), coalesce(p->'options','[]'::jsonb), coalesce((p->>'is_required')::boolean,false),
            coalesce((p->>'sort')::int,100), p->>'help', coalesce(p->>'applies_to','order'))
    returning * into f;
  end if;
  if f.id is null then raise exception 'الحقل مش موجود' using errcode='P0001'; end if;
  if f.field_type in ('select','multiselect') and jsonb_array_length(f.options) = 0 then
    raise exception 'حقل الاختيار لازم يكون له اختيارات' using errcode='P0001';
  end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'field_save','field',f.id::text,p);
  return to_jsonb(f);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_finance_summary()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('finance.read');
  return jsonb_build_object(
    'gmv', (select coalesce(sum(amount),0) from svc_transactions where kind = 'job_value' and status = 'posted'),
    'commission_total', (select coalesce(sum(amount),0) from svc_commissions where status <> 'waived'),
    'commission_collected', (select coalesce(sum(amount),0) from svc_commissions where status = 'collected'),
    'commission_pending', (select coalesce(sum(amount),0) from svc_commissions where status in ('pending','invoiced')),
    'commission_waived', (select coalesce(sum(amount),0) from svc_commissions where status = 'waived'),
    'refunds_paid', (select coalesce(sum(amount),0) from svc_refunds where status = 'paid'),
    'payouts_paid', (select coalesce(sum(net),0) from svc_payouts where status = 'paid'),
    'collections_pending_count', (select count(*) from svc_collections where status = 'pending'),
    'collections_pending_amount', (select coalesce(sum(amount),0) from svc_collections where status = 'pending'),
    'commission_rate_now', svc_commission_rate(),
    'by_method', coalesce((select jsonb_agg(t) from (
        select method, count(*) as cnt, coalesce(sum(amount),0) as amount
          from svc_collections where status = 'approved' group by method order by 3 desc) t), '[]'::jsonb),
    'monthly', coalesce((select jsonb_agg(t) from (
        select to_char(date_trunc('month', created_at), 'YYYY-MM') as month,
               coalesce(sum(amount) filter (where kind = 'job_value'),0) as gmv,
               coalesce(sum(amount) filter (where kind = 'commission'),0) as commission
          from svc_transactions where status = 'posted' group by 1 order by 1 desc limit 12) t), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_job_listing_save(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare lid uuid;
begin
  perform svc_require_permission('community.write');
  if (p->>'id') is null or p->>'id' = '' then
    insert into svc_job_listings(title, employer_name, phone, description, wage, wage_unit, governorate_id, area_id,
        village_id, work_date, seats, status, posted_by, expires_at)
    values (p->>'title', p->>'employer_name', p->>'phone', p->>'description', (p->>'wage')::numeric, p->>'wage_unit',
            nullif(p->>'governorate_id','')::uuid, nullif(p->>'area_id','')::uuid, nullif(p->>'village_id','')::uuid,
            nullif(p->>'work_date','')::date, coalesce((p->>'seats')::int,1), coalesce(p->>'status','pending_review'),
            auth.uid(), nullif(p->>'expires_at','')::timestamptz)
    returning id into lid;
  else
    update svc_job_listings set
      title = coalesce(p->>'title', title), employer_name = coalesce(p->>'employer_name', employer_name),
      phone = coalesce(p->>'phone', phone), description = coalesce(p->>'description', description),
      wage = coalesce((p->>'wage')::numeric, wage), wage_unit = coalesce(p->>'wage_unit', wage_unit),
      work_date = coalesce(nullif(p->>'work_date','')::date, work_date),
      seats = coalesce((p->>'seats')::int, seats), status = coalesce(p->>'status', status)
    where id = (p->>'id')::uuid returning id into lid;
  end if;
  return jsonb_build_object('ok', true, 'id', lid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_job_listing_set_status(p_id uuid, p_status text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('community.publish');
  if p_status not in ('published','rejected','closed','expired','pending_review') then raise exception 'حالة غير مسموحة' using errcode='P0001'; end if;
  update svc_job_listings set status = p_status, reviewed_by = auth.uid(), reviewed_at = now(), review_note = p_note where id = p_id;
  return jsonb_build_object('ok', true, 'status', p_status);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_job_listings(p_status text DEFAULT 'all'::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('community.read');
  return coalesce((select jsonb_agg(t) from (
    select l.*, v.name_ar as village_name, a.name_ar as area_name
      from svc_job_listings l left join svc_villages v on v.id = l.village_id left join svc_areas a on a.id = l.area_id
     where (p_status = 'all' or l.status = p_status) order by l.created_at desc limit p_limit) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_jobs(p_status text DEFAULT 'all'::text, p_limit integer DEFAULT 100, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('jobs.read');
  return coalesce((select jsonb_agg(t) from (
    select j.id, j.code, j.status, j.agreed_price, j.final_price, j.created_at, j.completed_at,
           o.code as order_code, o.description, o.address_text,
           pr.display_name as provider_name, pf.full_name as resident_name, pf.phone as resident_phone,
           (select c.amount from svc_commissions c where c.job_id = j.id) as commission,
           (select c.status from svc_commissions c where c.job_id = j.id) as commission_status
      from svc_jobs j
      join svc_orders o on o.id = j.order_id
      left join svc_providers pr on pr.id = j.provider_id
      left join svc_profiles pf on pf.user_id = j.resident_id
     where (p_status = 'all' or j.status = p_status) and not j.is_test
     order by j.created_at desc limit p_limit offset p_offset) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_ledger_reverse(p_transaction uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare t public.svc_transactions; rid uuid;
begin
  perform public.svc_require_permission('finance.settings');
  if p_reason is null or btrim(p_reason) = '' then raise exception 'سبب العكس مطلوب' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_reason, true);
  select * into t from public.svc_transactions where id = p_transaction for update;
  if t.id is null then raise exception 'القيد مش موجود' using errcode = 'P0001'; end if;
  if t.idempotency_key like 'reversal:%' then raise exception 'مينفعش تعكس قيد عكسي' using errcode = 'P0001'; end if;
  insert into public.svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, status, method,
      reference, idempotency_key, created_by)
  values (t.kind, t.job_id, t.order_id, t.provider_id, t.user_id, t.amount,
          case when t.direction = 'in' then 'out' else 'in' end, 'posted', 'reversal',
          'عكس القيد ' || t.id, 'reversal:' || t.id, auth.uid())
  on conflict (idempotency_key) do nothing
  returning id into rid;
  if rid is null then raise exception 'القيد ده اتعكس قبل كده' using errcode = 'P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'ledger_reverse', 'transaction', rid::text,
          jsonb_build_object('before', jsonb_build_object('id', t.id, 'kind', t.kind, 'amount', t.amount, 'direction', t.direction),
                             'after', jsonb_build_object('id', rid, 'kind', t.kind, 'amount', t.amount,
                                'direction', case when t.direction = 'in' then 'out' else 'in' end)));
  return jsonb_build_object('ok', true, 'reversal_id', rid, 'amount', t.amount);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_level()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select level from public.svc_admins where user_id = auth.uid();
$function$;

CREATE OR REPLACE FUNCTION public.svc_admin_local_post_save(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid;
begin
  perform svc_require_permission('community.write');
  if (p->>'id') is null or p->>'id' = '' then
    insert into svc_local_posts(kind, title, body, media, governorate_id, area_id, village_id, audience_scope,
        status, publish_at, expires_at, is_pinned, comments_enabled, created_by, author_id)
    values (coalesce(p->>'kind','news'), p->>'title', p->>'body', coalesce(p->'media','[]'::jsonb),
            nullif(p->>'governorate_id','')::uuid, nullif(p->>'area_id','')::uuid, nullif(p->>'village_id','')::uuid,
            coalesce(p->>'audience_scope','area'), coalesce(p->>'status','draft'),
            nullif(p->>'publish_at','')::timestamptz, nullif(p->>'expires_at','')::timestamptz,
            coalesce((p->>'is_pinned')::boolean,false), coalesce((p->>'comments_enabled')::boolean,false), auth.uid(), auth.uid())
    returning id into pid;
  else
    update svc_local_posts set
      kind = coalesce(p->>'kind', kind), title = coalesce(p->>'title', title), body = coalesce(p->>'body', body),
      media = coalesce(p->'media', media), governorate_id = coalesce(nullif(p->>'governorate_id','')::uuid, governorate_id),
      area_id = coalesce(nullif(p->>'area_id','')::uuid, area_id), village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
      audience_scope = coalesce(p->>'audience_scope', audience_scope), status = coalesce(p->>'status', status),
      publish_at = coalesce(nullif(p->>'publish_at','')::timestamptz, publish_at),
      expires_at = coalesce(nullif(p->>'expires_at','')::timestamptz, expires_at),
      is_pinned = coalesce((p->>'is_pinned')::boolean, is_pinned),
      comments_enabled = coalesce((p->>'comments_enabled')::boolean, comments_enabled), updated_at = now()
    where id = (p->>'id')::uuid returning id into pid;
  end if;
  return jsonb_build_object('ok', true, 'id', pid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_local_post_set_status(p_id uuid, p_status text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('community.publish');
  if p_status not in ('pending_review','published','rejected','archived') then raise exception 'حالة غير مسموحة' using errcode='P0001'; end if;
  update svc_local_posts set status = p_status, reviewed_by = auth.uid(), reviewed_at = now(), review_note = p_note,
    publish_at = case when p_status = 'published' then coalesce(publish_at, now()) else publish_at end, updated_at = now()
   where id = p_id;
  return jsonb_build_object('ok', true, 'status', p_status);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_notify(p_audience jsonb, p_title text, p_body text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare ids uuid[] := '{}'; n int := 0; a jsonb := coalesce(p_audience, '{}'::jsonb);
begin
  perform public.svc_require_permission('notifications.send');
  if coalesce(btrim(p_title), '') = '' or coalesce(btrim(p_body), '') = '' then
    raise exception 'العنوان ونص الرسالة مطلوبين' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);

  if a ? 'user_ids' then
    select coalesce(array_agg(distinct x::uuid), '{}') into ids from jsonb_array_elements_text(a -> 'user_ids') x;
  elsif a ? 'role' then
    if (a ->> 'role') not in ('resident', 'provider', 'admin') then
      raise exception 'دور غير معروف: %', a ->> 'role' using errcode = 'P0001';
    end if;
    select coalesce(array_agg(user_id), '{}') into ids from public.svc_profiles where role = a ->> 'role';
  elsif a ? 'category_id' then
    select coalesce(array_agg(distinct p.user_id), '{}') into ids
      from public.svc_providers p
     where p.category_id = (a ->> 'category_id')::uuid and p.verification_status = 'approved';
  elsif a ? 'village_id' then
    select coalesce(array_agg(user_id), '{}') into ids
      from public.svc_profiles where village_id = (a ->> 'village_id')::uuid;
  elsif coalesce((a ->> 'all')::boolean, false) then
    select coalesce(array_agg(user_id), '{}') into ids from public.svc_profiles where role <> 'admin';
  else
    raise exception 'حدد الفئة: user_ids أو role أو category_id أو village_id أو all' using errcode = 'P0001';
  end if;

  if coalesce(array_length(ids, 1), 0) = 0 then
    raise exception 'مفيش مستخدمين مطابقين للفئة المطلوبة' using errcode = 'P0001';
  end if;

  insert into public.svc_notifications(user_id, kind, title, body, link)
  select u, 'admin', p_title, p_body, a ->> 'link' from unnest(ids) u;
  get diagnostics n = row_count;

  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'notify_send', 'notification', null,
          jsonb_build_object('audience', a, 'sent', n, 'title', p_title));
  return jsonb_build_object('ok', true, 'sent', n, 'audience', a);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_overview()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select jsonb_build_object(
    'providers_pending', (select count(*) from public.svc_providers where verification_status = 'pending'),
    'providers_approved', (select count(*) from public.svc_providers where verification_status = 'approved'),
    'providers_rejected', (select count(*) from public.svc_providers where verification_status = 'rejected'),
    'disputes_open', (select count(*) from public.svc_disputes where status = 'open'),
    'orders_today', (select count(*) from public.svc_orders where created_at > now() - interval '1 day'),
    'orders_open', (select count(*) from public.svc_orders where status in ('sent','quoted','agreed','on_way','arrived','started','provider_done')),
    'orders_completed', (select count(*) from public.svc_orders where status = 'completed'),
    'users_total', (select count(*) from public.svc_profiles),
    'receipts_issued', (select count(*) from public.svc_receipts),
    'receipts_total_amount', (select coalesce(sum(amount),0) from public.svc_receipts),
    'commission_month', (select coalesce(sum(commission_amount),0) from public.svc_receipts where issued_at > date_trunc('month', now())),
    'hide_test_data', (select hide_test_data from public.svc_settings where id = 1)
  ) into res;
  return res;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_payout_create(p_provider uuid, p_from date DEFAULT NULL::date, p_to date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid; gross numeric; comm numeric; cnt int; blocked int;
begin
  perform svc_require_permission('finance.payouts');
  select coalesce(sum(c.base_amount),0), coalesce(sum(c.amount),0), count(*)
    into gross, comm, cnt
    from svc_commissions c
   where c.provider_id = p_provider and c.status = 'collected'
     and (p_from is null or c.created_at::date >= p_from)
     and (p_to is null or c.created_at::date <= p_to)
     and not exists (select 1 from svc_payout_items pi where pi.commission_id = c.id)
     and not exists (select 1 from public.svc_disputes d where d.status = 'open' and (d.job_id = c.job_id or d.order_id = c.order_id));
  if cnt = 0 then
    select count(*) into blocked from svc_commissions c
     where c.provider_id = p_provider and c.status = 'collected'
       and (p_from is null or c.created_at::date >= p_from)
       and (p_to is null or c.created_at::date <= p_to)
       and not exists (select 1 from svc_payout_items pi where pi.commission_id = c.id)
       and exists (select 1 from public.svc_disputes d where d.status = 'open' and (d.job_id = c.job_id or d.order_id = c.order_id));
    if blocked > 0 then
      raise exception 'فيه % عمولة محصّلة موقوفة بسبب نزاع مفتوح — الصرف بيتفك بعد قرار الإدارة', blocked using errcode = 'P0001';
    end if;
    raise exception 'مفيش عمولات محصّلة مستحقة للمزوّد ده' using errcode = 'P0001';
  end if;
  insert into svc_payouts(payout_no, provider_id, period_start, period_end, gross, commission, net, created_by)
  values ('PO-' || to_char(now(),'YYMMDD') || '-' || substr(md5(random()::text),1,6), p_provider, p_from, p_to,
          gross, comm, gross - comm, auth.uid())
  returning id into pid;
  insert into svc_payout_items(payout_id, commission_id, amount)
  select pid, c.id, c.base_amount - c.amount from svc_commissions c
   where c.provider_id = p_provider and c.status = 'collected'
     and (p_from is null or c.created_at::date >= p_from)
     and (p_to is null or c.created_at::date <= p_to)
     and not exists (select 1 from svc_payout_items pi where pi.commission_id = c.id)
     and not exists (select 1 from public.svc_disputes d where d.status = 'open' and (d.job_id = c.job_id or d.order_id = c.order_id));
  return jsonb_build_object('ok', true, 'payout_id', pid, 'gross', gross, 'commission', comm, 'net', gross - comm, 'items', cnt);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_payout_set(p_id uuid, p_status text, p_reference text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare po svc_payouts;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('finance.payouts');
  select * into po from svc_payouts where id = p_id for update;
  if po.id is null then raise exception 'التسوية مش موجودة' using errcode = 'P0001'; end if;
  if p_status not in ('approved','paid','cancelled') then raise exception 'حالة غير مسموحة' using errcode = 'P0001'; end if;
  update svc_payouts set status = p_status,
    approved_by = case when p_status = 'approved' then auth.uid() else approved_by end,
    approved_at = case when p_status = 'approved' then now() else approved_at end,
    paid_at = case when p_status = 'paid' then now() else paid_at end,
    reference = coalesce(p_reference, reference)
   where id = p_id;
  if p_status = 'paid' then
    insert into svc_transactions(kind, provider_id, amount, direction, method, reference, idempotency_key, created_by)
    values ('payout', po.provider_id, po.net, 'out', coalesce(po.method,'transfer'), p_reference,
            'payout:' || po.id, auth.uid()) on conflict (idempotency_key) do nothing;
  end if;
  return jsonb_build_object('ok', true, 'status', p_status);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_payouts(p_status text DEFAULT 'all'::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('finance.read');
  return coalesce((select jsonb_agg(t) from (
    select po.*, pr.display_name as provider_name, pr.phone as provider_phone
      from svc_payouts po left join svc_providers pr on pr.id = po.provider_id
     where (p_status = 'all' or po.status = p_status) order by po.created_at desc limit p_limit) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_place_save(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare lvl text := p->>'level'; rid uuid;
begin
  perform svc_require_permission('places.write');
  if lvl = 'governorate' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_governorates(slug, name_ar, is_active, sort)
      values (p->>'slug', p->>'name_ar', coalesce((p->>'is_active')::boolean,true), coalesce((p->>'sort')::int,0)) returning id into rid;
    else
      update svc_governorates set name_ar = coalesce(p->>'name_ar', name_ar), slug = coalesce(p->>'slug', slug),
        is_active = coalesce((p->>'is_active')::boolean, is_active), sort = coalesce((p->>'sort')::int, sort)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
  elsif lvl = 'area' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_areas(governorate_id, kind, slug, name_ar, parent_area_id, lat, lng, is_active, is_open, sort)
      values ((p->>'governorate_id')::uuid, coalesce(p->>'kind','city'), p->>'slug', p->>'name_ar',
              nullif(p->>'parent_area_id','')::uuid, (p->>'lat')::numeric, (p->>'lng')::numeric,
              coalesce((p->>'is_active')::boolean,true), coalesce((p->>'is_open')::boolean,true), coalesce((p->>'sort')::int,0)) returning id into rid;
    else
      update svc_areas set name_ar = coalesce(p->>'name_ar', name_ar), kind = coalesce(p->>'kind', kind),
        parent_area_id = coalesce(nullif(p->>'parent_area_id','')::uuid, parent_area_id),
        is_active = coalesce((p->>'is_active')::boolean, is_active), is_open = coalesce((p->>'is_open')::boolean, is_open),
        sort = coalesce((p->>'sort')::int, sort), lat = coalesce((p->>'lat')::numeric, lat), lng = coalesce((p->>'lng')::numeric, lng)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
  elsif lvl = 'village' then
    if (p->>'id') is null or p->>'id' = '' then
      insert into svc_villages(area_id, kind, slug, name_ar, parent_village_id, lat, lng, is_active, is_open, sort)
      values ((p->>'area_id')::uuid, coalesce(p->>'kind','village'), p->>'slug', p->>'name_ar',
              nullif(p->>'parent_village_id','')::uuid, (p->>'lat')::numeric, (p->>'lng')::numeric,
              coalesce((p->>'is_active')::boolean,true), coalesce((p->>'is_open')::boolean,true), coalesce((p->>'sort')::int,0)) returning id into rid;
    else
      update svc_villages set name_ar = coalesce(p->>'name_ar', name_ar), kind = coalesce(p->>'kind', kind),
        parent_village_id = coalesce(nullif(p->>'parent_village_id','')::uuid, parent_village_id),
        is_active = coalesce((p->>'is_active')::boolean, is_active), is_open = coalesce((p->>'is_open')::boolean, is_open),
        sort = coalesce((p->>'sort')::int, sort), lat = coalesce((p->>'lat')::numeric, lat), lng = coalesce((p->>'lng')::numeric, lng)
      where id = (p->>'id')::uuid returning id into rid;
    end if;
  else
    raise exception 'مستوى غير معروف: %', lvl using errcode = 'P0001';
  end if;
  return jsonb_build_object('ok', true, 'id', rid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_places()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('places.read');
  return coalesce((select jsonb_agg(jsonb_build_object('id', g.id, 'slug', g.slug, 'name_ar', g.name_ar,
      'is_active', g.is_active, 'sort', g.sort,
      'areas', coalesce((select jsonb_agg(jsonb_build_object('id', a.id, 'slug', a.slug, 'name_ar', a.name_ar, 'kind', a.kind,
          'parent_area_id', a.parent_area_id, 'is_active', a.is_active, 'is_open', a.is_open, 'sort', a.sort,
          'villages', coalesce((select jsonb_agg(jsonb_build_object('id', v.id, 'slug', v.slug, 'name_ar', v.name_ar,
              'kind', v.kind, 'lat', v.lat, 'lng', v.lng, 'is_active', v.is_active, 'is_open', v.is_open,
              'parent_village_id', v.parent_village_id) order by v.sort, v.name_ar)
            from svc_villages v where v.area_id = a.id), '[]'::jsonb))
        order by a.sort, a.name_ar) from svc_areas a where a.governorate_id = g.id), '[]'::jsonb))
    order by g.sort, g.name_ar) from svc_governorates g), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_points(p_provider uuid, p_points integer, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p public.svc_providers;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform public.svc_require_admin();
  perform public.svc_discipline(p_provider, 'manual', p_points, null, p_note, auth.uid());
  select * into p from public.svc_providers where id = p_provider;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'points_manual', 'provider', p_provider::text, jsonb_build_object('points', p_points, 'note', p_note));
  return to_jsonb(p);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_provider_review(p_provider uuid, p_ok boolean, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p public.svc_providers;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform public.svc_require_admin();
  if p_ok then
    if not coalesce((public.svc_provider_requirements_status(p_provider) ->> 'ok')::boolean, true) then
      raise exception 'مستندات ناقصة: %',
        (select string_agg(distinct (x->>'doc_kind') || ' (' || (x->>'service') || ')', '، ')
           from jsonb_array_elements(public.svc_provider_requirements_status(p_provider) -> 'missing') x)
        using errcode = 'P0001';
    end if;
  end if;

  update public.svc_providers
     set verification_status = case when p_ok then 'approved' else 'rejected' end,
         verification_note = p_note,
         verified_at = now(), verified_by = auth.uid(), updated_at = now()
   where id = p_provider returning * into p;
  if p.id is null then raise exception 'المزّود مش موجود' using errcode = 'P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), case when p_ok then 'provider_approve' else 'provider_reject' end, 'provider', p_provider::text,
          jsonb_build_object('note', p_note));
  return to_jsonb(p);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_provider_specializations(p_provider uuid, p_ids uuid[], p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare n int;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  delete from public.svc_provider_specializations where provider_id = p_provider;
  insert into public.svc_provider_specializations(provider_id, specialization_id)
  select p_provider, t from unnest(coalesce(p_ids,'{}'::uuid[])) t
   where exists (select 1 from public.svc_specializations s where s.id = t);
  get diagnostics n = row_count;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'provider_specializations','provider',p_provider::text,
          jsonb_build_object('count', n, 'ids', p_ids));
  return jsonb_build_object('ok', true, 'count', n);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_provider_specializations_get(p_provider uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('catalog.read');
  return coalesce((select jsonb_agg(jsonb_build_object('id', sp.id, 'name_ar', sp.name_ar, 'service', s.name_ar)
                    order by s.name_ar, sp.sort)
    from public.svc_provider_specializations x
    join public.svc_specializations sp on sp.id = x.specialization_id
    join public.svc_services s on s.id = sp.service_id
   where x.provider_id = p_provider), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_providers(p_status text DEFAULT 'pending'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select coalesce(jsonb_agg(x order by x.created_at desc), '[]'::jsonb) into res from (
    select p.id, p.display_name, p.headline, p.years_experience, p.verification_status, p.phone,
           p.discipline_points, p.rating_avg, p.rating_count, p.completed_orders, p.is_test, p.created_at,
           p.verification_note, p.user_id,
           (select name_ar from public.svc_categories where id = p.category_id) as category_name,
           (select name_ar from public.svc_villages where id = p.village_id) as village_name,
           coalesce((select jsonb_agg(jsonb_build_object('kind',d.kind,'path',d.file_path,'status',d.status))
              from public.svc_provider_docs d where d.provider_id = p.id), '[]'::jsonb) as docs
      from public.svc_providers p
     where p_status = 'all' or p.verification_status = p_status
     order by p.created_at desc limit 200) x;
  return res;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_refund_decide(p_id uuid, p_approve boolean, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r svc_refunds;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('finance.refunds');
  select * into r from svc_refunds where id = p_id for update;
  if r.id is null then raise exception 'طلب الاسترداد مش موجود' using errcode = 'P0001'; end if;
  if r.status <> 'pending' then raise exception 'الطلب اتراجع قبل كده' using errcode = 'P0001'; end if;
  if p_approve then
    update svc_refunds set status = 'approved', approved_by = auth.uid(), approved_at = now(), note = coalesce(p_note, note) where id = r.id;
    insert into svc_transactions(kind, job_id, order_id, amount, direction, method, idempotency_key, created_by)
    values ('refund', r.job_id, r.order_id, r.amount, 'out', 'refund', 'refund:' || r.id, auth.uid())
    on conflict (idempotency_key) do nothing;
    update svc_commissions set status = 'refunded' where order_id = r.order_id and status in ('pending','invoiced');
  else
    update svc_refunds set status = 'rejected', approved_by = auth.uid(), approved_at = now(), note = coalesce(p_note, note) where id = r.id;
  end if;
  return jsonb_build_object('ok', true, 'status', case when p_approve then 'approved' else 'rejected' end);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_refunds(p_status text DEFAULT 'all'::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('finance.read');
  return coalesce((select jsonb_agg(t) from (
    select r.*, o.code as order_code, pf.full_name as resident_name
      from svc_refunds r join svc_orders o on o.id = r.order_id left join svc_profiles pf on pf.user_id = o.resident_id
     where (p_status = 'all' or r.status = p_status) order by r.created_at desc limit p_limit) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_reports()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare res jsonb;
begin
  perform public.svc_require_admin();
  select jsonb_build_object(
    'orders_by_month', coalesce((select jsonb_agg(jsonb_build_object('month', m, 'orders', n) order by m)
        from (select date_trunc('month', created_at)::date as m, count(*) n
                from public.svc_orders where status = 'completed' group by 1) r), '[]'::jsonb),
    'by_category', coalesce((select jsonb_agg(jsonb_build_object('category', cname, 'orders', n, 'gmv', gmv) order by n desc)
        from (select cat.name_ar as cname, count(*) n, coalesce(sum(o.final_price),0) gmv
                from public.svc_orders o join public.svc_categories cat on cat.id = o.category_id
               where o.status = 'completed' group by 1) c), '[]'::jsonb),
    'top_providers', coalesce((select jsonb_agg(jsonb_build_object('name', display_name, 'completed', completed_orders,
        'rating', rating_avg, 'points', discipline_points) order by completed_orders desc)
        from (select * from public.svc_providers order by completed_orders desc limit 10) p), '[]'::jsonb)
  ) into res;
  return res;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_reports_list(p_status text DEFAULT 'open'::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('moderation.reports');
  return coalesce((select jsonb_agg(t) from (
    select r.*, pf.full_name as reporter_name, pf.phone as reporter_phone
      from svc_reports r left join svc_profiles pf on pf.user_id = r.reporter_id
     where (p_status = 'all' or r.status = p_status) order by r.created_at desc limit p_limit) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_roles_list()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('users.roles');
  return jsonb_build_object(
    'roles', coalesce((select jsonb_agg(jsonb_build_object('code', r.code, 'name_ar', r.name_ar, 'scope', r.scope,
        'permissions', coalesce((select jsonb_agg(rp.permission_code order by rp.permission_code) from svc_role_permissions rp where rp.role_id = r.id), '[]'::jsonb))
      order by r.scope, r.code) from svc_roles r), '[]'::jsonb),
    'permissions', coalesce((select jsonb_agg(jsonb_build_object('code', p.code, 'name_ar', p.name_ar, 'group_ar', p.group_ar) order by p.group_ar, p.code) from svc_permissions p), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_service_area_set(p_service uuid, p_village uuid, p_state text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if p_state is null or btrim(p_state) = '' then
    delete from public.svc_service_areas where service_id = p_service and village_id = p_village;
    insert into public.svc_audit(actor, action, entity, entity_id, meta)
    values (auth.uid(),'service_area_clear','service',p_service::text,jsonb_build_object('village_id',p_village));
    return jsonb_build_object('ok', true, 'state', null);
  end if;
  if p_state not in ('available','no_provider','coming_soon','disabled','needs_verified_provider','other_areas_only') then
    raise exception 'حالة غير معروفة: %', p_state using errcode='P0001';
  end if;
  insert into public.svc_service_areas(service_id, village_id, state, note, updated_by, updated_at)
  values (p_service, p_village, p_state, p_note, auth.uid(), now())
  on conflict (service_id, village_id) do update
     set state = excluded.state, note = excluded.note, updated_by = auth.uid(), updated_at = now();
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'service_area_set','service',p_service::text,
          jsonb_build_object('village_id',p_village,'state',p_state,'note',p_note));
  return jsonb_build_object('ok', true, 'state', p_state);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_service_areas(p_service uuid DEFAULT NULL::uuid, p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('catalog.read');
  return coalesce((select jsonb_agg(jsonb_build_object(
      'service_id', sa.service_id, 'service', s.name_ar, 'village_id', sa.village_id, 'village', v.name_ar,
      'state', sa.state, 'note', sa.note, 'updated_at', sa.updated_at, 'updated_by', sa.updated_by,
      'computed', public.svc_service_availability(sa.service_id, sa.village_id)
    ) order by v.name_ar, s.name_ar)
    from public.svc_service_areas sa
    join public.svc_services s on s.id = sa.service_id
    join public.svc_villages v on v.id = sa.village_id
   where (p_service is null or sa.service_id = p_service)
     and (p_village is null or sa.village_id = p_village)), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_service_requirement_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_service_requirements;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if coalesce(p->>'service_id','') = '' or coalesce(p->>'doc_kind','') = '' then
    raise exception 'الخدمة ونوع المستند مطلوبين' using errcode='P0001';
  end if;
  insert into public.svc_service_requirements(service_id, doc_kind, is_required, needs_review, note)
  values ((p->>'service_id')::uuid, p->>'doc_kind', coalesce((p->>'is_required')::boolean,true),
          coalesce((p->>'needs_review')::boolean,true), p->>'note')
  on conflict (service_id, doc_kind) do update
     set is_required = excluded.is_required, needs_review = excluded.needs_review, note = excluded.note
  returning * into r;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'service_requirement_save','service',r.service_id::text,p);
  return to_jsonb(r);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_service_requirements(p_service uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('catalog.read');
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', r.id, 'service_id', r.service_id, 'service', s.name_ar, 'doc_kind', r.doc_kind,
      'is_required', r.is_required, 'needs_review', r.needs_review, 'note', r.note
    ) order by s.name_ar, r.doc_kind)
    from public.svc_service_requirements r
    join public.svc_services s on s.id = r.service_id
   where p_service is null or r.service_id = p_service), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_service_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_services;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if coalesce(p->>'id','') <> '' then
    update public.svc_services set
      name_ar = coalesce(p->>'name', name_ar),
      icon = coalesce(p->>'icon', icon),
      needs_license = coalesce((p->>'needs_license')::boolean, needs_license),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active),
      category_id = coalesce((p->>'category_id')::uuid, category_id),
      description_ar = coalesce(p->>'description', description_ar),
      image_url = coalesce(p->>'image_url', image_url)
     where id = (p->>'id')::uuid returning * into s;
  else
    insert into public.svc_services(category_id, slug, name_ar, icon, needs_license, sort, description_ar, image_url)
    values ((p->>'category_id')::uuid, coalesce(p->>'slug','svc-'||substr(gen_random_uuid()::text,1,6)),
            p->>'name', p->>'icon', coalesce((p->>'needs_license')::boolean,false), coalesce((p->>'sort')::int,100),
            p->>'description', p->>'image_url')
    returning * into s;
  end if;
  if s.id is null then raise exception 'الخدمة مش موجودة' using errcode='P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'service_save','service',s.id::text,p);
  return to_jsonb(s);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_set_test_mode(p_hide boolean, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform public.svc_require_admin();
  update public.svc_settings set hide_test_data = p_hide, updated_at = now() where id = 1;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'test_mode', 'settings', '1', jsonb_build_object('hide', p_hide));
  return jsonb_build_object('ok', true, 'hide_test_data', p_hide);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_settings_get()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_admin();
  return (select to_jsonb(s) from public.svc_settings s where id = 1);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_settings_patch(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('settings.write');
  update svc_settings set
    provider_response_min = coalesce((p->>'provider_response_min')::int, provider_response_min),
    max_quote_targets = coalesce((p->>'max_quote_targets')::int, max_quote_targets),
    max_counters = coalesce((p->>'max_counters')::int, max_counters),
    max_orders_per_day = coalesce((p->>'max_orders_per_day')::int, max_orders_per_day),
    auto_review_hours = coalesce((p->>'auto_review_hours')::int, auto_review_hours),
    min_order_amount = coalesce((p->>'min_order_amount')::numeric, min_order_amount),
    hide_test_data = coalesce((p->>'hide_test_data')::boolean, hide_test_data),
    support_phone = coalesce(p->>'support_phone', support_phone),
    updated_at = now()
  where id = 1;
  return to_jsonb((select s from svc_settings s where s.id = 1));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_settings_set(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_settings;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform public.svc_require_admin();
  update public.svc_settings set
    min_topup              = coalesce((p->>'min_topup')::numeric, min_topup),
    min_payout             = coalesce((p->>'min_payout')::numeric, min_payout),
    daily_topup_limit      = coalesce((p->>'daily_topup_limit')::numeric, daily_topup_limit),
    max_balance            = coalesce((p->>'max_balance')::numeric, max_balance),
    provider_response_min  = coalesce((p->>'provider_response_min')::int, provider_response_min),
    max_quote_targets      = coalesce((p->>'max_quote_targets')::int, max_quote_targets),
    max_counters           = coalesce((p->>'max_counters')::int, max_counters),
    auto_review_hours      = coalesce((p->>'auto_review_hours')::int, auto_review_hours),
    hide_test_data         = coalesce((p->>'hide_test_data')::boolean, hide_test_data),
    app_instapay           = coalesce(p->>'app_instapay', app_instapay),
    support_phone          = coalesce(p->>'support_phone', support_phone),
    updated_at = now()
  where id = 1 returning * into s;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'settings_update', 'settings', '1', p);
  return to_jsonb(s);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_specialization_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_specializations;
begin
  perform set_config('app.reason', coalesce(p_reason,''), true);
  perform public.svc_require_admin();
  if coalesce(p->>'id','') <> '' then
    update public.svc_specializations set
      name_ar = coalesce(p->>'name', name_ar),
      description_ar = coalesce(p->>'description', description_ar),
      icon = coalesce(p->>'icon', icon),
      sort = coalesce((p->>'sort')::int, sort),
      is_active = coalesce((p->>'is_active')::boolean, is_active)
     where id = (p->>'id')::uuid returning * into s;
  else
    insert into public.svc_specializations(service_id, slug, name_ar, description_ar, icon, sort)
    values ((p->>'service_id')::uuid, coalesce(p->>'slug','sp-'||substr(gen_random_uuid()::text,1,6)),
            p->>'name', p->>'description', p->>'icon', coalesce((p->>'sort')::int,100))
    returning * into s;
  end if;
  if s.id is null then raise exception 'التخصص مش موجود' using errcode='P0001'; end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(),'specialization_save','specialization',s.id::text,p);
  return to_jsonb(s);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_specializations(p_service uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('catalog.read');
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', sp.id, 'service_id', sp.service_id, 'service', s.name_ar, 'slug', sp.slug, 'name_ar', sp.name_ar,
      'description_ar', sp.description_ar, 'icon', sp.icon, 'sort', sp.sort, 'is_active', sp.is_active,
      'providers_count', (select count(*) from public.svc_provider_specializations x where x.specialization_id = sp.id)
    ) order by s.name_ar, sp.sort)
    from public.svc_specializations sp
    join public.svc_services s on s.id = sp.service_id
   where p_service is null or sp.service_id = p_service), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_user_roles_set(p_user uuid, p_codes text[], p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('users.roles');
  delete from svc_user_roles ur using svc_roles r
   where ur.role_id = r.id and ur.user_id = p_user and r.scope = 'admin';
  insert into svc_user_roles(user_id, role_id, granted_by)
  select p_user, r.id, auth.uid() from svc_roles r where r.code = any(p_codes) and r.scope = 'admin'
  on conflict do nothing;
  return jsonb_build_object('ok', true, 'roles', coalesce((select jsonb_agg(r.code) from svc_user_roles ur join svc_roles r on r.id = ur.role_id where ur.user_id = p_user), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_user_set(p_user uuid, p_block boolean DEFAULT NULL::boolean, p_role text DEFAULT NULL::text, p_admin_level text DEFAULT NULL::text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  if p_block is not null or p_role is not null then perform svc_require_permission('users.block'); end if;
  if p_admin_level is not null then perform svc_require_permission('users.roles'); end if;
  if p_block is not null then
    update svc_profiles set is_blocked = p_block, updated_at = now() where user_id = p_user;
  end if;
  if p_role is not null then
    update svc_profiles set role = p_role, updated_at = now() where user_id = p_user;
  end if;
  if p_admin_level is not null then
    if p_admin_level = 'none' then
      delete from svc_admins where user_id = p_user;
      update svc_profiles set role = 'resident' where user_id = p_user and role = 'admin';
    else
      insert into svc_admins(user_id, level, created_by) values (p_user, p_admin_level, auth.uid())
      on conflict (user_id) do update set level = excluded.level;
      update svc_profiles set role = 'admin', updated_at = now() where user_id = p_user;
    end if;
  end if;
  insert into svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), 'admin:user_set', 'svc_profiles', p_user::text,
          jsonb_build_object('block', p_block, 'role', p_role, 'admin_level', p_admin_level, 'note', p_note));
  return jsonb_build_object('ok', true, 'user_id', p_user,
    'is_blocked', (select is_blocked from svc_profiles where user_id = p_user),
    'role', (select role from svc_profiles where user_id = p_user),
    'admin_level', (select level from svc_admins where user_id = p_user));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_user_update(p_user uuid, p_patch jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare prov uuid;
begin
  perform set_config('app.reason', coalesce(p_reason, ''), true);  perform svc_require_permission('users.roles');
  perform svc_admin_user_set(p_user,
    (p_patch->>'is_blocked')::boolean,
    nullif(p_patch->>'role',''),
    nullif(p_patch->>'admin_level',''),
    p_patch->>'note');
  if (p_patch->>'provider_id') is not null and (p_patch->>'verification_status') is not null then
    prov := (p_patch->>'provider_id')::uuid;
    perform svc_admin_provider_review(prov, (p_patch->>'verification_status') = 'approved', p_patch->>'note');
  end if;
  return jsonb_build_object('ok', true, 'user_id', p_user);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_users(p_q text DEFAULT NULL::text, p_role text DEFAULT NULL::text, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform svc_require_permission('users.read');
  return coalesce((select jsonb_agg(t) from (
    select p.user_id, p.full_name, p.phone, p.role, p.is_blocked, p.is_test, p.created_at,
           coalesce((select jsonb_agg(r.code order by r.code) from svc_user_roles ur join svc_roles r on r.id = ur.role_id where ur.user_id = p.user_id), '[]'::jsonb) as roles,
           (select a.level from svc_admins a where a.user_id = p.user_id) as admin_level,
           (select count(*) from svc_orders o where o.resident_id = p.user_id) as orders_as_resident,
           (select count(*) from svc_providers pv where pv.user_id = p.user_id) as provider_profiles
      from svc_profiles p
     where (p_q is null or p_q = '' or p.full_name ilike '%' || p_q || '%' or p.phone like '%' || p_q || '%')
       and (p_role is null or p_role = '' or p.role = p_role)
     order by p.created_at desc limit p_limit offset p_offset) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_agree(p_order uuid, p_quote uuid, p_price numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; q public.svc_quotes;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.status not in ('sent','quoted') then raise exception 'الطلب مش في مرحلة الاتفاق' using errcode = 'P0001'; end if;
  if p_price < (select min_order_amount from public.svc_settings where id = 1) then
    raise exception 'أقل مبلغ للطلب % ج.', (select min_order_amount from public.svc_settings where id = 1) using errcode = 'P0001';
  end if;
  select * into q from public.svc_quotes where id = p_quote;
  if q.id is null or q.order_id <> o.id then raise exception 'العرض مش تابع للطلب' using errcode = 'P0001'; end if;
  update public.svc_orders set provider_id = q.provider_id, agreed_price = p_price,
         status = 'agreed', updated_at = now() where id = o.id;
  update public.svc_quotes set status = 'accepted', updated_at = now() where id = q.id;
  update public.svc_quotes set status = 'rejected', updated_at = now()
   where order_id = o.id and id <> q.id and status in ('sent','countered');
  update public.svc_order_targets
     set status = case when provider_id = q.provider_id then 'accepted' else 'declined' end,
         responded_at = coalesce(responded_at, now())
   where order_id = o.id;
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (o.id, q.id, 'resident', uid, 'accept', p_price, 'تم الاتفاق');
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, uid, 'resident', 'تم الاتفاق على السعر. الطلب اتأكد.', 'system');
  perform public.svc_notify((select user_id from public.svc_providers where id = q.provider_id), 'order',
    'تم قبول عرضك', 'الطلب ' || o.code || ' اتفق على ' || p_price || ' ج.', o.id);
  return jsonb_build_object('ok', true, 'order_id', o.id, 'agreed_price', p_price);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_audit_enrich()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare reason text := nullif(current_setting('app.reason', true), '');
begin
  if reason is not null then
    new.meta := coalesce(new.meta, '{}'::jsonb) || jsonb_build_object('reason', reason);
  end if;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_audit_immutable()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin raise exception 'سجل التدقيق مقفول: التعديل أو الحذف ممنوع' using errcode = 'P0001'; end $function$;

CREATE OR REPLACE FUNCTION public.svc_cancel_order(p_order uuid, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); o public.svc_orders;
        is_resident boolean; is_provider boolean;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  is_resident := o.resident_id = uid;
  is_provider := pid is not null and o.provider_id = pid;
  if not (is_resident or is_provider or public.svc_is_admin()) then
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  if o.status in ('completed','cancelled') then raise exception 'الطلب مقفول' using errcode = 'P0001'; end if;
  if o.status in ('on_way','arrived','started','provider_done') and is_resident then
    raise exception 'مينفعش تلغي بعد ما المزّود وصل. كلّم الدعم.' using errcode = 'P0001';
  end if;
  if is_provider and o.status = 'agreed' then
    perform public.svc_discipline(pid, 'cancel_after_accept', -5, o.id, 'إلغاء بعد القبول');
    update public.svc_providers set cancelled_orders = cancelled_orders + 1, updated_at = now() where id = pid;
  end if;
  update public.svc_orders set status = 'cancelled', cancel_reason = p_reason,
         cancelled_by = case when is_resident then 'resident' when is_provider then 'provider' else 'admin' end,
         updated_at = now() where id = o.id;
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, uid, case when is_provider then 'provider' else 'resident' end,
          'الطلب اتلغى. ' || coalesce(p_reason,''), 'system');
  return jsonb_build_object('ok', true, 'status', 'cancelled');
end $function$;

CREATE OR REPLACE FUNCTION public.svc_catalog(p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select public.svc_catalog_v2(false, p_village);
$function$;

CREATE OR REPLACE FUNCTION public.svc_catalog_full(p_include_inactive boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  return jsonb_build_object(
    'categories', coalesce((select jsonb_agg(jsonb_build_object(
        'id', c.id, 'slug', c.slug, 'name_ar', c.name_ar, 'icon', c.icon, 'color', c.color, 'sort', c.sort,
        'is_active', c.is_active, 'status', c.status, 'parent_id', c.parent_id, 'description_ar', c.description_ar,
        'image_url', c.image_url, 'requires_verification', c.requires_verification,
        'services', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'slug', s.slug, 'name_ar', s.name_ar,
             'icon', s.icon, 'sort', s.sort, 'is_active', s.is_active, 'needs_license', s.needs_license,
             'description_ar', s.description_ar, 'base_price', s.base_price) order by s.sort, s.name_ar)
           from svc_services s where s.category_id = c.id and (p_include_inactive or s.is_active)), '[]'::jsonb),
        'fields', coalesce((select jsonb_agg(to_jsonb(f) order by f.sort) from svc_category_fields f
           where f.category_id = c.id and (p_include_inactive or f.is_active)), '[]'::jsonb)
      ) order by c.sort, c.name_ar)
      from svc_categories c where (p_include_inactive or c.is_active)), '[]'::jsonb),
    'services_total', (select count(*) from svc_services),
    'categories_total', (select count(*) from svc_categories));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_catalog_summary(p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  with stats as (select * from public.svc_service_stats(p_village)),
  svc as (
    select s.id, coalesce(sc.parent_id, s.category_id) as category_id, s.is_active,
           coalesce(st.providers_total,0) total, coalesce(st.providers_area,0) area,
           sa.state as override_state,
           case
             when not s.is_active then 'disabled'
             when sa.state is not null then sa.state
             when coalesce(st.providers_area,0) > 0 then 'available'
             when s.needs_license and coalesce(st.providers_total,0) = 0 then 'needs_verified_provider'
             when coalesce(st.providers_total,0) > 0 then 'other_areas_only'
             else 'no_provider'
           end as state
      from public.svc_services s
      left join public.svc_categories sc on sc.id = s.category_id
      left join stats st on st.service_id = s.id
      left join public.svc_service_areas sa on sa.service_id = s.id and sa.village_id = p_village
  ),
  agg as (
    select category_id, count(*) svc_count,
           count(*) filter (where state = 'available') available_count,
           count(*) filter (where state in ('no_provider','needs_verified_provider','other_areas_only')) empty_count,
           coalesce(sum(area),0) prov_area
      from svc group by 1
  ),
  ord as (
    select coalesce(c.parent_id, c.id) main_id, count(*) cnt
      from public.svc_orders o join public.svc_categories c on c.id = o.category_id
     where o.created_at > now() - interval '90 days'
       and (p_village is null or o.village_id = p_village)
     group by 1
  )
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', c.id, 'slug', c.slug, 'name_ar', c.name_ar, 'icon', c.icon, 'color', c.color,
      'status', c.status, 'is_active', c.is_active, 'sort', c.sort,
      'services_count', coalesce(a.svc_count,0),
      'available_count', coalesce(a.available_count,0),
      'empty_count', coalesce(a.empty_count,0),
      'providers_count', coalesce(a.prov_area,0),
      'orders_count', coalesce(o.cnt,0)
    ) order by c.sort), '[]'::jsonb)
    from public.svc_categories c
    left join agg a on a.category_id = c.id
    left join ord o on o.main_id = c.id
   where c.parent_id is null and c.is_active;
$function$;

CREATE OR REPLACE FUNCTION public.svc_catalog_v2(p_include_inactive boolean DEFAULT false, p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  with mains as (
    select * from public.svc_categories c
     where c.parent_id is null and (p_include_inactive or (c.is_active and not c.is_hidden))
  ), subs as (
    select c.* from public.svc_categories c
     join mains m on m.id = c.parent_id
     where p_include_inactive or (c.is_active and not c.is_hidden)
  ), leaves as (
    select c.* from public.svc_categories c
     join subs s on s.id = c.parent_id
     where p_include_inactive or (c.is_active and not c.is_hidden)
  )
  select coalesce(jsonb_agg(main_obj order by main_sort), '[]'::jsonb) from (
    select m.sort as main_sort, jsonb_build_object(
      'id', m.id, 'slug', m.slug, 'name', m.name_ar, 'icon', m.icon, 'color', m.color,
      'sort', m.sort, 'status', m.status, 'level', m.level, 'description', m.description_ar,
      'subs', coalesce((
         select jsonb_agg(jsonb_build_object(
            'id', s.id, 'slug', s.slug, 'name', s.name_ar, 'icon', s.icon, 'sort', s.sort,
            'status', s.status, 'level', s.level,
            'services', coalesce((
               select jsonb_agg(jsonb_build_object(
                  'id', sv.id, 'slug', sv.slug, 'name', sv.name_ar, 'icon', sv.icon, 'sort', sv.sort,
                  'needs_license', sv.needs_license,
                  'specializations', (select count(*) from public.svc_specializations sp
                                       where sp.service_id = sv.id and sp.is_active),
                  'availability', case when p_village is null then null
                                       else public.svc_service_availability(sv.id, p_village) end
               ) order by sv.sort, sv.name_ar)
               from public.svc_services sv
               where sv.category_id = s.id and (p_include_inactive or sv.is_active)
            ), '[]'::jsonb)
         ) order by s.sort, s.name_ar)
         from subs s where s.parent_id = m.id
      ), '[]'::jsonb),
      'direct_services', coalesce((
         select jsonb_agg(jsonb_build_object('id', sv.id, 'slug', sv.slug, 'name', sv.name_ar,
                  'availability', case when p_village is null then null
                                       else public.svc_service_availability(sv.id, p_village) end)
                order by sv.sort, sv.name_ar)
           from public.svc_services sv
          where sv.category_id = m.id and (p_include_inactive or sv.is_active)
      ), '[]'::jsonb)
    ) as main_obj
    from mains m
  ) t;
$function$;

CREATE OR REPLACE FUNCTION public.svc_category(p_slug text, p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c public.svc_categories; res jsonb;
begin
  select * into c from public.svc_categories where slug = p_slug;
  if c.id is null then raise exception 'القسم مش موجود' using errcode = 'P0001'; end if;
  select jsonb_build_object(
    'category', to_jsonb(c),
    'subcategories', coalesce((
      select jsonb_agg(jsonb_build_object('id', s.id, 'slug', s.slug, 'name_ar', s.name_ar,
        'status', s.status, 'services_count', (select count(*) from public.svc_services v where v.category_id = s.id and v.is_active))
        order by s.sort)
      from public.svc_categories s where s.parent_id = c.id and s.is_active), '[]'::jsonb),
    'services', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', v.id, 'slug', v.slug, 'name_ar', v.name_ar, 'category_id', v.category_id,
        'state', case
          when c.status = 'coming_soon' then 'soon'
          when not v.is_active then 'disabled'
          when coalesce(st.providers_area,0) > 0 then 'available'
          when v.needs_license and coalesce(st.providers_total,0) = 0 then 'needs_verified'
          when coalesce(st.providers_total,0) > 0 then 'other_areas'
          else 'no_provider' end,
        'providers_area', coalesce(st.providers_area,0),
        'providers_total', coalesce(st.providers_total,0)
      ) order by v.sort)
      from public.svc_services v
      left join public.svc_service_stats(p_village) st on st.service_id = v.id
      where (v.category_id = c.id
             or v.category_id in (select s2.id from public.svc_categories s2 where s2.parent_id = c.id))
        and v.is_active), '[]'::jsonb)
  ) into res;
  return res;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_category_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare lvl int := 1; p uuid;
begin
  if new.parent_id is not null and new.parent_id = new.id then
    raise exception 'القسم مينفعش يكون أب لنفسه' using errcode = 'P0001';
  end if;
  p := new.parent_id;
  while p is not null loop
    lvl := lvl + 1;
    if lvl > 3 then
      raise exception 'أقصى عمق لشجرة الأقسام 3 مستويات (رئيسي ← فرعي ← فرعي)' using errcode = 'P0001';
    end if;
    if p = new.id then
      raise exception 'فيه دوران في شجرة الأقسام' using errcode = 'P0001';
    end if;
    select parent_id into p from public.svc_categories where id = p;
  end loop;
  new.level := lvl;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_collection_method_ok(p text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select case when p in ('cash','instapay','wallet','vodafone_cash','bank') then p else 'cash' end
$function$;

CREATE OR REPLACE FUNCTION public.svc_collection_submit(p_job uuid, p_amount numeric, p_method text, p_reference text DEFAULT NULL::text, p_proof_path text DEFAULT NULL::text, p_note text DEFAULT NULL::text, p_collected_amount numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs; cid uuid; cidc uuid; adj jsonb; amt numeric;
begin
  select * into j from svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة' using errcode = 'P0001'; end if;
  if not svc_is_admin() then
    if svc_my_provider_id() is distinct from j.provider_id then raise exception 'المزوّد بس اللي يسجل التحصيل' using errcode = 'P0001'; end if;
  end if;
  if public.svc_dispute_open_for(j.id, j.order_id) then
    raise exception 'فيه نزاع مفتوح على الشغلانة — التحصيل موقوف لحد قرار الإدارة' using errcode = 'P0001';
  end if;
  if j.status <> 'completed' then raise exception 'التحصيل بيتسجل بعد إتمام الشغلانة' using errcode = 'P0001'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'المبلغ لازم يكون أكبر من صفر' using errcode = 'P0001'; end if;
  if p_method not in ('cash','instapay','vodafone_cash','bank_transfer','wallet','other') then raise exception 'طريقة دفع غير معروفة' using errcode = 'P0001'; end if;
  if p_proof_path is null or p_proof_path = '' then raise exception 'إثبات التحصيل مطلوب (صورة أو ملف)' using errcode = 'P0001'; end if;
  select id into cidc from svc_commissions where job_id = j.id;
  if p_collected_amount is not null then
    if p_collected_amount <= 0 then raise exception 'المبلغ المحصل لازم يكون أكبر من صفر' using errcode = 'P0001'; end if;
    if cidc is null then raise exception 'مفيش عمولة مسجلة على الشغلانة دي' using errcode = 'P0001'; end if;
    adj := public.svc_commission_adjust(cidc, p_collected_amount, 'المبلغ المحصل فعلاً من العميل');
    amt := (adj ->> 'amount')::numeric;
  else
    amt := p_amount;
  end if;
  insert into svc_collections(job_id, order_id, provider_id, commission_id, amount, method, reference, proof_path,
      proof_note, submitted_by, is_test, collected_amount)
  values (j.id, j.order_id, j.provider_id, cidc, amt, p_method, p_reference, p_proof_path, p_note, auth.uid(), j.is_test, p_collected_amount)
  returning id into cid;
  perform svc_notify(j.resident_id, 'finance', 'تم تسجيل تحصيل', 'المزوّد سجل تحصيل عمولة ' || amt || ' جنيه في انتظار مراجعة الإدارة.', j.order_id);
  return jsonb_build_object('ok', true, 'collection_id', cid, 'status', 'pending', 'amount', amt, 'collected_amount', p_collected_amount);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_commission_adjust(p_commission uuid, p_base numeric, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare c public.svc_commissions; amt numeric; delta numeric; dir text;
begin
  if p_reason is null or btrim(p_reason) = '' then
    raise exception 'سبب التصحيح مطلوب' using errcode = 'P0001';
  end if;
  if p_base is null or p_base < 0 then
    raise exception 'المبلغ غير صحيح' using errcode = 'P0001';
  end if;
  select * into c from public.svc_commissions where id = p_commission for update;
  if c.id is null then raise exception 'العمولة مش موجودة' using errcode = 'P0001'; end if;
  if c.status = 'collected' then
    raise exception 'العمولة اتحصلت بالفعل — التصحيح بقيد عكسي مش بتعديل' using errcode = 'P0001';
  end if;
  amt := round(p_base * c.rate, 2);
  if amt = c.amount and p_base = c.base_amount then
    return jsonb_build_object('ok', true, 'changed', false, 'amount', c.amount, 'base', c.base_amount);
  end if;
  perform set_config('app.commission_adjust', 'on', true);
  perform set_config('app.reason', p_reason, true);
  update public.svc_commissions set base_amount = p_base, amount = amt where id = c.id;
  insert into public.svc_commission_adjustments(commission_id, old_base, new_base, old_amount, new_amount, reason)
  values (c.id, c.base_amount, p_base, c.amount, amt, p_reason);
  delta := round(amt - c.amount, 2);
  if delta <> 0 then
    dir := case when delta > 0 then 'out' else 'in' end;
    insert into public.svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, reference, idempotency_key, created_by)
    values ('commission', c.job_id, c.order_id, c.provider_id, c.provider_id, abs(delta), dir, 'adjustment', p_reason,
            'commission_adjust:' || c.id || ':' || to_char(clock_timestamp(), 'YYYYMMDDHH24MISSUS'), auth.uid());
  end if;
  return jsonb_build_object('ok', true, 'changed', true, 'old_amount', c.amount, 'amount', amt, 'base', p_base, 'rate', c.rate, 'ledger_delta', delta);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_commission_immutable()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
begin
  if coalesce(current_setting('app.commission_adjust', true), '') = 'on' then
    return new;
  end if;
  if new.base_amount <> old.base_amount or new.rate <> old.rate or new.amount <> old.amount then
    raise exception 'قيمة العمولة محسوبة ومقفولة: مينفعش تتعدل' using errcode = 'P0001';
  end if;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_commission_rate()
 RETURNS numeric
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select case when now() < s.commission_promo_until then s.commission_rate else s.commission_rate_after end
  from public.svc_settings s where s.id = 1;
$function$;

CREATE OR REPLACE FUNCTION public.svc_confirm_completion(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; final numeric; coll numeric;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status not in ('provider_done','agreed','on_way','arrived','started') then
    raise exception 'الطلب مش جاهز للتأكيد (الحالة: %)', o.status using errcode = 'P0001';
  end if;
  final := coalesce(o.final_price, o.agreed_price);
  coll := coalesce(o.collected_amount, final);
  update public.svc_orders set status = 'completed', resident_confirmed_at = now(),
         final_price = final, collected_amount = coll, updated_at = now() where id = o.id;
  update public.svc_providers set completed_orders = completed_orders + 1, updated_at = now()
   where id = o.provider_id;
  if not exists (select 1 from public.svc_discipline_events d where d.order_id = o.id and d.event = 'late') then
    perform public.svc_discipline(o.provider_id, 'on_time', 1, o.id, 'وصول في الميعاد');
  end if;
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (o.id, uid, 'resident', 'تم تأكيد إتمام الخدمة بمبلغ محصّل ' || coll || ' ج.', 'system');
  perform public.svc_issue_receipt(o.id);
  perform public.svc_notify((select user_id from public.svc_providers where id = o.provider_id), 'order',
    'العميل أكد الإتمام', 'الطلب ' || o.code || ' خلص بمبلغ ' || coll || ' ج.', o.id);
  return jsonb_build_object('ok', true, 'final_price', final, 'collected_amount', coll,
    'receipt', (select to_jsonb(r) from public.svc_receipts r where r.order_id = o.id));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_conversation_for_order(p_order uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o svc_orders; cid uuid;
begin
  select * into o from svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  insert into svc_conversations(order_id, job_id, resident_id, provider_id, kind)
  values (o.id, (select id from svc_jobs where order_id = o.id), o.resident_id, o.provider_id, 'order')
  on conflict (order_id) do nothing;
  select id into cid from svc_conversations where order_id = o.id;
  update svc_messages set conversation_id = cid where order_id = o.id and conversation_id is null;
  return cid;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_conversation_messages(p_conversation uuid, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c svc_conversations; pid uuid := svc_my_provider_id();
begin
  select * into c from svc_conversations where id = p_conversation;
  if c.id is null then raise exception 'المحادثة مش موجودة' using errcode = 'P0001'; end if;
  if not (c.resident_id = auth.uid() or (pid is not null and c.provider_id = pid) or svc_is_admin()) then
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  return coalesce((select jsonb_agg(t) from (
    select m.id, m.sender_id, m.sender_role, m.body, m.kind, m.media_path, m.created_at
      from svc_messages m where m.conversation_id = c.id order by m.created_at desc limit p_limit) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_conversation_read(p_conversation uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  insert into svc_message_reads(conversation_id, user_id, last_read_at)
  values (p_conversation, auth.uid(), now())
  on conflict (conversation_id, user_id) do update set last_read_at = now();
  return jsonb_build_object('ok', true);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_conversation_send(p_conversation uuid, p_body text, p_media_path text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c svc_conversations; pid uuid := svc_my_provider_id(); role text; mid uuid;
begin
  select * into c from svc_conversations where id = p_conversation;
  if c.id is null then raise exception 'المحادثة مش موجودة' using errcode = 'P0001'; end if;
  if c.resident_id = auth.uid() then role := 'resident';
  elsif pid is not null and c.provider_id = pid then role := 'provider';
  elsif svc_is_admin() then role := 'admin';
  else raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  if coalesce(trim(p_body),'') = '' and p_media_path is null then raise exception 'الرسالة فاضية' using errcode = 'P0001'; end if;
  insert into svc_messages(order_id, conversation_id, sender_id, sender_role, body, kind, media_path)
  values (c.order_id, c.id, auth.uid(), role, coalesce(p_body,''), case when p_media_path is null then 'text' else 'photo' end, p_media_path)
  returning id into mid;
  update svc_conversations set last_message_at = now() where id = c.id;
  return jsonb_build_object('ok', true, 'message_id', mid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_conversations_list(p_limit integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := svc_my_provider_id();
begin
  return coalesce((select jsonb_agg(t) from (
    select c.id, c.order_id, c.kind, c.last_message_at, o.code as order_code,
           (select m.body from svc_messages m where m.conversation_id = c.id order by m.created_at desc limit 1) as last_message,
           (select count(*) from svc_messages m where m.conversation_id = c.id) as messages_count,
           (select r.last_read_at from svc_message_reads r where r.conversation_id = c.id and r.user_id = auth.uid()) as last_read_at
      from svc_conversations c left join svc_orders o on o.id = c.order_id
     where c.resident_id = auth.uid() or (pid is not null and c.provider_id = pid)
     order by coalesce(c.last_message_at, c.created_at) desc limit p_limit) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_counter_offer(p_quote uuid, p_price numeric, p_body text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); q public.svc_quotes; o public.svc_orders; s public.svc_settings; used int;
begin
  s := public.svc_setting();
  select * into q from public.svc_quotes where id = p_quote for update;
  if q.id is null then raise exception 'العرض مش موجود' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = q.order_id for update;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status not in ('sent','quoted') then raise exception 'الطلب مابقاش في مرحلة التفاوض' using errcode = 'P0001'; end if;
  if p_price is null or p_price <= 0 then raise exception 'اكتب سعر صحيح' using errcode = 'P0001'; end if;
  select count(*) into used from public.svc_quote_events e
   where e.order_id = o.id and e.kind = 'counter' and e.actor = 'resident';
  if used >= s.max_counters then
    raise exception 'وصلت للحد الأقصى للتفاوض (%) في الطلب ده', s.max_counters using errcode = 'P0001';
  end if;
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (o.id, q.id, 'resident', uid, 'counter', p_price, p_body);
  update public.svc_quotes set status = 'countered', updated_at = now() where id = q.id;
  perform public.svc_notify((select user_id from public.svc_providers where id = q.provider_id), 'order',
    'عرض مقابل من العميل', 'العميل اقترح ' || p_price || ' ج على الطلب ' || o.code, o.id);
  return jsonb_build_object('ok', true, 'counters_used', used + 1, 'max', s.max_counters);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_create_order(p_service uuid, p_description text, p_village uuid DEFAULT NULL::uuid, p_address text DEFAULT NULL::text, p_lat numeric DEFAULT NULL::numeric, p_lng numeric DEFAULT NULL::numeric, p_scheduled timestamp with time zone DEFAULT NULL::timestamp with time zone, p_targets uuid[] DEFAULT '{}'::uuid[], p_estimate numeric DEFAULT NULL::numeric, p_mode text DEFAULT 'quotes'::text, p_photos jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); s public.svc_settings; cat uuid; o public.svc_orders; n int; tgt uuid; vid uuid;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  s := public.svc_setting();
  -- حد يومي لعدد الطلبات لكل مستخدم (rate limiting). العدّ بيبدأ من نص الليل بتوقيت القاهرة.
  if (select count(*) from public.svc_orders o2
        where o2.resident_id = uid
          and o2.status <> 'draft'
          and o2.created_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
     ) >= coalesce(s.max_orders_per_day, 10) then
    raise exception 'وصلت للحد اليومي لعدد الطلبات (%). جرّب تاني بكرة.', coalesce(s.max_orders_per_day, 10) using errcode = 'P0001';
  end if;
  select sv.category_id into cat from public.svc_services sv where sv.id = p_service and sv.is_active;
  if cat is null then raise exception 'الخدمة مش موجودة' using errcode = 'P0001'; end if;
  if (select status from public.svc_categories where id = cat) <> 'active' then
    raise exception 'القسم ده لسه قريبًا ومش متاح للطلب دلوقتي' using errcode = 'P0001';
  end if;
  if p_estimate is not null and p_estimate < s.min_order_amount then
    raise exception 'أقل مبلغ للطلب % ج.', s.min_order_amount using errcode = 'P0001';
  end if;
  if coalesce(p_mode,'quotes') not in ('direct','quotes') then raise exception 'نوع الطلب غير معروف' using errcode = 'P0001'; end if;
  vid := coalesce(p_village, (select village_id from public.svc_profiles where user_id = uid));
  n := coalesce(array_length(p_targets, 1), 0);
  if p_mode = 'direct' and n <> 1 then raise exception 'اختار مزّود واحد للطلب المباشر' using errcode = 'P0001'; end if;
  if p_mode = 'quotes' and n > s.max_quote_targets then
    raise exception 'أقصى عدد مزّودين للعرض %', s.max_quote_targets using errcode = 'P0001';
  end if;
  insert into public.svc_orders(code, resident_id, service_id, category_id, village_id, description, photos,
         address_text, lat, lng, scheduled_at, mode, status, estimate_max, response_deadline)
  values (public.svc_order_code(), uid, p_service, cat, vid, coalesce(p_description,''), coalesce(p_photos,'[]'::jsonb),
          p_address, p_lat, p_lng, p_scheduled, coalesce(p_mode,'quotes'), 'sent', p_estimate,
          now() + make_interval(mins => s.provider_response_min))
  returning * into o;
  foreach tgt in array coalesce(p_targets, '{}') loop
    insert into public.svc_order_targets(order_id, provider_id)
    select o.id, tgt where exists (select 1 from public.svc_providers p
       where p.id = tgt and p.verification_status = 'approved');
  end loop;
  insert into public.svc_quote_events(order_id, actor, actor_id, kind, price, body)
  values (o.id, 'resident', uid, 'offer', p_estimate,
          case when p_mode = 'direct' then 'طلب مباشر' else 'طلب عروض سعر' end);
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_create_order_draft(p_service uuid, p_description text, p_village uuid DEFAULT NULL::uuid, p_address text DEFAULT NULL::text, p_lat numeric DEFAULT NULL::numeric, p_lng numeric DEFAULT NULL::numeric, p_scheduled timestamp with time zone DEFAULT NULL::timestamp with time zone, p_targets uuid[] DEFAULT '{}'::uuid[], p_estimate numeric DEFAULT NULL::numeric, p_mode text DEFAULT 'quotes'::text, p_photos jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); s public.svc_settings; cat uuid; o public.svc_orders; vid uuid;
        tgt uuid; n int; tgts uuid[] := '{}';
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  s := public.svc_setting();
  select sv.category_id into cat from public.svc_services sv where sv.id = p_service and sv.is_active;
  if cat is null then raise exception 'الخدمة مش موجودة' using errcode = 'P0001'; end if;
  if (select status from public.svc_categories where id = cat) <> 'active' then
    raise exception 'القسم ده لسه قريبًا ومش متاح للطلب دلوقتي' using errcode = 'P0001';
  end if;
  if p_estimate is not null and p_estimate < s.min_order_amount then
    raise exception 'أقل مبلغ للطلب % ج.', s.min_order_amount using errcode = 'P0001';
  end if;
  if coalesce(p_mode,'quotes') not in ('direct','quotes') then raise exception 'نوع الطلب غير معروف' using errcode = 'P0001'; end if;
  n := coalesce(array_length(p_targets, 1), 0);
  if p_mode = 'direct' and n > 1 then raise exception 'الطلب المباشر مزّود واحد بس' using errcode = 'P0001'; end if;
  if p_mode = 'quotes' and n > s.max_quote_targets then
    raise exception 'أقصى عدد مزّودين للعرض %', s.max_quote_targets using errcode = 'P0001';
  end if;
  vid := coalesce(p_village, (select village_id from public.svc_profiles where user_id = uid));
  foreach tgt in array coalesce(p_targets, '{}') loop
    if exists (select 1 from public.svc_providers p where p.id = tgt and p.verification_status = 'approved') then
      tgts := tgts || tgt;
    end if;
  end loop;
  insert into public.svc_orders(code, resident_id, service_id, category_id, village_id, description, photos,
         address_text, lat, lng, scheduled_at, mode, status, estimate_max, draft_targets)
  values (public.svc_order_code(), uid, p_service, cat, vid, coalesce(p_description,''), coalesce(p_photos,'[]'::jsonb),
          p_address, p_lat, p_lng, p_scheduled, coalesce(p_mode,'quotes'), 'draft', p_estimate, tgts)
  returning * into o;
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_discard_order_draft(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status <> 'draft' then raise exception 'ده مش مسودة (%)', o.status using errcode = 'P0001'; end if;
  delete from public.svc_order_media where order_id = o.id;
  delete from public.svc_order_targets where order_id = o.id;
  delete from public.svc_quote_events where order_id = o.id;
  delete from public.svc_orders where id = o.id;
  return jsonb_build_object('ok', true, 'discarded', o.id);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_discipline(p_provider uuid, p_event text, p_points integer, p_order uuid DEFAULT NULL::uuid, p_note text DEFAULT NULL::text, p_by uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if p_provider is null then return; end if;
  insert into public.svc_discipline_events(provider_id, event, points, order_id, note, created_by)
  values (p_provider, p_event, p_points, p_order, p_note, p_by);
  update public.svc_providers
     set discipline_points = greatest(0, least(150, discipline_points + p_points)), updated_at = now()
   where id = p_provider;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_dispute_attach_evidence(p_dispute uuid, p_files jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare d public.svc_disputes; o public.svc_orders; uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id();
        item jsonb; norm jsonb := '[]'::jsonb; n int := 0;
begin
  select * into d from public.svc_disputes where id = p_dispute for update;
  if d.id is null then raise exception 'النزاع مش موجود' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = d.order_id;
  if not (public.svc_is_admin() or d.opened_by = uid or o.resident_id = uid
          or (pid is not null and o.provider_id = pid)) then
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  if d.status <> 'open' then
    raise exception 'النزاع مقفول — مينفعش تضيف أدلة' using errcode = 'P0001';
  end if;
  if p_files is null or jsonb_typeof(p_files) <> 'array' or jsonb_array_length(p_files) = 0 then
    raise exception 'لازم مرفق واحد على الأقل' using errcode = 'P0001';
  end if;
  for item in select * from jsonb_array_elements(p_files) loop
    if jsonb_typeof(item) = 'string' then
      norm := norm || jsonb_build_object('path', btrim(item #>> '{}'), 'by', uid, 'at', now());
    elsif jsonb_typeof(item) = 'object' then
      norm := norm || (item || jsonb_build_object('by', uid, 'at', now()));
    else
      raise exception 'صيغة المرفق غير صحيحة' using errcode = 'P0001';
    end if;
    n := n + 1;
  end loop;
  update public.svc_disputes set evidence = coalesce(evidence, '[]'::jsonb) || norm where id = d.id;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (uid, 'dispute_evidence', 'dispute', d.id::text, jsonb_build_object('count', n));
  return jsonb_build_object('ok', true, 'added', n,
    'evidence_count', jsonb_array_length(coalesce((select evidence from public.svc_disputes where id = d.id), '[]'::jsonb)));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_dispute_detail(p_dispute uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare d public.svc_disputes; o public.svc_orders; j public.svc_jobs; pid uuid := public.svc_my_provider_id();
begin
  select * into d from public.svc_disputes where id = p_dispute;
  if d.id is null then raise exception 'النزاع مش موجود' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = d.order_id;
  if not (public.svc_is_admin() or o.resident_id = auth.uid() or (pid is not null and o.provider_id = pid)) then
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  select * into j from public.svc_jobs where id = d.job_id;
  return jsonb_build_object(
    'dispute', to_jsonb(d),
    'order', jsonb_build_object('id', o.id, 'status', o.status),
    'job', case when j.id is null then null else jsonb_build_object('id', j.id, 'status', j.status) end,
    'timeline', coalesce((select jsonb_agg(t order by t.at) from (
        select 'opened'::text as kind, d.created_at as at, d.reason as note
        union all
        select 'decided'::text, d.decided_at, d.decision where d.decided_at is not null) t), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_dispute_open_for(p_job uuid, p_order uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select exists (
    select 1 from public.svc_disputes d
     where d.status = 'open'
       and (d.order_id = p_order or (p_job is not null and d.job_id = p_job))
  );
$function$;

CREATE OR REPLACE FUNCTION public.svc_ensure_profile(p_name text DEFAULT NULL::text, p_phone text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); p public.svc_profiles;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  insert into public.svc_profiles(user_id, full_name, phone) values (uid, coalesce(p_name,''), p_phone)
  on conflict (user_id) do update
    set full_name = case when coalesce(p_name,'') <> '' then p_name else public.svc_profiles.full_name end,
        phone = coalesce(p_phone, public.svc_profiles.phone), updated_at = now();
  select * into p from public.svc_profiles where user_id = uid;
  return to_jsonb(p);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_fair_price(p_service uuid, p_area uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select coalesce(
    (select jsonb_build_object('ok', true, 'p05', f.p05, 'p50', f.p50, 'p95', f.p95,
             'sample_count', f.sample_count, 'updated_at', f.updated_at)
       from public.svc_fair_prices f where f.service_id = p_service and f.area_id = p_area and f.sample_count >= 20),
    jsonb_build_object('ok', false, 'message', 'لسه مفيش بيانات كفاية في منطقتك'));
$function$;

CREATE OR REPLACE FUNCTION public.svc_favorite_toggle(p_provider uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); has boolean;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select exists(select 1 from public.svc_favorites f where f.resident_id = uid and f.provider_id = p_provider) into has;
  if has then
    delete from public.svc_favorites f where f.resident_id = uid and f.provider_id = p_provider;
    return false;
  else
    insert into public.svc_favorites(resident_id, provider_id) values (uid, p_provider) on conflict do nothing;
    return true;
  end if;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_has_permission(p_code text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select coalesce((
    select true from svc_user_roles ur
      join svc_role_permissions rp on rp.role_id = ur.role_id
     where ur.user_id = auth.uid() and rp.permission_code = p_code limit 1
  ), false)
  or coalesce((select true from svc_admins a where a.user_id = auth.uid() and a.level = 'super'), false)
  or coalesce((
    select true from svc_admins a
      join svc_roles r on r.code = 'admin_' || a.level
      join svc_role_permissions rp on rp.role_id = r.id
     where a.user_id = auth.uid() and rp.permission_code = p_code limit 1
  ), false);
$function$;

CREATE OR REPLACE FUNCTION public.svc_is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select exists (select 1 from public.svc_admins a where a.user_id = auth.uid());
$function$;

CREATE OR REPLACE FUNCTION public.svc_is_favorite(p_provider uuid)
 RETURNS boolean
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select exists(select 1 from public.svc_favorites f where f.resident_id = auth.uid() and f.provider_id = p_provider)
$function$;

CREATE OR REPLACE FUNCTION public.svc_issue_receipt(p_order uuid)
 RETURNS svc_receipts
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; r public.svc_receipts; rate numeric; amt numeric; jid uuid; meth text;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.status <> 'completed' then raise exception 'الإيصال بيتصدر بعد إتمام الطلب' using errcode = 'P0001'; end if;
  select * into r from public.svc_receipts where order_id = o.id;
  if r.id is not null then return r; end if;
  select id into jid from public.svc_jobs where order_id = o.id;
  amt := coalesce(o.collected_amount, o.final_price, o.agreed_price, 0);
  meth := public.svc_collection_method_ok(coalesce(o.collection_method, 'cash'));
  rate := public.svc_commission_rate();
  insert into public.svc_receipts(receipt_no, order_id, job_id, resident_id, provider_id, amount,
         commission_rate, commission_amount, payment_method, note, is_test)
  values (public.svc_receipt_no(), o.id, jid, o.resident_id, o.provider_id, amt, rate, round(amt * rate, 2),
          meth, 'المبلغ المحصّل المؤكد — العمولة على المبلغ المحصّل فقط', o.is_test)
  returning * into r;
  return r;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_job_detail(p_job uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs;
begin
  select * into j from svc_jobs where id = p_job;
  if j.id is null or not svc_job_visible(p_job) then raise exception 'الشغلانة مش متاحة' using errcode = 'P0001'; end if;
  return jsonb_build_object(
    'job', to_jsonb(j),
    'agreement', (select to_jsonb(a) from svc_job_agreements a where a.id = j.agreement_id),
    'order', (select jsonb_build_object('id', o.id, 'code', o.code, 'description', o.description, 'address_text', o.address_text,
         'photos', o.photos, 'answers', o.answers, 'scheduled_at', o.scheduled_at) from svc_orders o where o.id = j.order_id),
    'events', coalesce((select jsonb_agg(to_jsonb(e) order by e.created_at) from svc_job_events e where e.job_id = j.id), '[]'::jsonb),
    'commission', (select to_jsonb(c) from svc_commissions c where c.job_id = j.id),
    'collections', coalesce((select jsonb_agg(to_jsonb(c) order by c.submitted_at) from svc_collections c where c.job_id = j.id), '[]'::jsonb),
    'review', (select to_jsonb(r) from svc_reviews r where r.job_id = j.id));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_job_listings_feed(p_limit integer DEFAULT 30, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare me svc_profiles;
begin
  select * into me from svc_profiles where user_id = auth.uid();
  return coalesce((select jsonb_agg(t) from (
    select l.id, l.title, l.employer_name, l.wage, l.wage_unit, l.work_date, l.seats, l.description,
           v.name_ar as village_name, a.name_ar as area_name, l.phone
      from svc_job_listings l
      left join svc_villages v on v.id = l.village_id left join svc_areas a on a.id = l.area_id
     where l.status = 'published' and (not coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false) or not l.is_test) and (l.expires_at is null or l.expires_at > now())
       and (l.village_id is null or me.village_id is null or l.village_id = me.village_id or l.area_id = me.area_id or l.governorate_id = me.governorate_id)
     order by coalesce(l.work_date, l.created_at::date) desc limit p_limit offset p_offset) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_job_open(p_order uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o svc_orders; q svc_quotes; a svc_job_agreements; j svc_jobs; price numeric;
begin
  select * into o from svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.provider_id is null then return null; end if;
  price := coalesce(o.agreed_price, o.final_price, o.estimate_max, 0);
  select * into q from svc_quotes
   where order_id = o.id and provider_id = o.provider_id and status = 'accepted'
   order by updated_at desc limit 1;
  insert into svc_job_agreements(order_id, quote_id, resident_id, provider_id, price,
      resident_accepted_at, provider_accepted_at, fingerprint)
  values (o.id, q.id, o.resident_id, o.provider_id, greatest(price, 1), now(), now(),
      md5(o.id::text || ':' || o.provider_id::text || ':' || greatest(price,1)::text))
  on conflict (order_id) do nothing;
  select * into a from svc_job_agreements where order_id = o.id;
  insert into svc_jobs(code, order_id, agreement_id, resident_id, provider_id, service_id,
      village_id, agreed_price, scheduled_at, is_test)
  values ('J-' || o.code, o.id, a.id, o.resident_id, o.provider_id, o.service_id,
      o.village_id, greatest(price, 0), o.scheduled_at, o.is_test)
  on conflict (order_id) do nothing;
  select * into j from svc_jobs where order_id = o.id;
  if not exists (select 1 from svc_job_events e where e.job_id = j.id) then
    insert into svc_job_events(job_id, status, actor, note)
    values (j.id, j.status, 'system', 'اتفاق شغلانة موثق');
  end if;
  return j.id;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_job_set_final(p_job uuid, p_final numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs; pid uuid;
begin
  select * into j from svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة' using errcode = 'P0001'; end if;
  pid := svc_my_provider_id();
  if not (pid is not null and pid = j.provider_id) and not svc_is_admin() then raise exception 'المزوّد بس اللي يسجل القيمة النهائية' using errcode = 'P0001'; end if;
  if p_final is null or p_final < 0 then raise exception 'قيمة غير صحيحة' using errcode = 'P0001'; end if;
  if j.status in ('completed','cancelled') then raise exception 'الشغلانة مقفولة' using errcode = 'P0001'; end if;
  update svc_jobs set final_price = p_final, updated_at = now() where id = j.id;
  update svc_orders set final_price = p_final, updated_at = now() where id = j.order_id;
  insert into svc_job_events(job_id, status, actor, actor_id, note)
  values (j.id, j.status, 'provider', auth.uid(), 'القيمة النهائية: ' || p_final);
  perform svc_notify(j.resident_id, 'order', 'القيمة النهائية للشغلانة', 'المزوّد سجل ' || p_final || ' جنيه.', j.order_id);
  return jsonb_build_object('ok', true, 'final_price', p_final);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_job_set_status(p_job uuid, p_status text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs; pid uuid; is_prov boolean; is_res boolean; new_order_status text;
begin
  select * into j from svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة' using errcode = 'P0001'; end if;
  pid := svc_my_provider_id();
  is_prov := (pid is not null and pid = j.provider_id);
  is_res := (j.resident_id = auth.uid());
  if not (is_prov or is_res or svc_is_admin()) then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if public.svc_dispute_open_for(j.id, j.order_id) then
    raise exception 'الشغلانة متجمدة بسبب نزاع مفتوح — لازم قرار الإدارة الأول' using errcode = 'P0001';
  end if;
  if p_status not in ('in_progress','provider_done','completed','cancelled') then
    raise exception 'حالة غير مسموحة' using errcode = 'P0001';
  end if;
  if p_status = 'in_progress' and not (is_prov or svc_is_admin()) then raise exception 'المزوّد بس اللي يبدأ' using errcode = 'P0001'; end if;
  if p_status = 'provider_done' and not (is_prov or svc_is_admin()) then raise exception 'المزوّد بس اللي يعلن الخلاص' using errcode = 'P0001'; end if;
  if p_status = 'completed' and not (is_res or svc_is_admin()) then raise exception 'العميل بس اللي يأكد الإتمام' using errcode = 'P0001'; end if;
  if j.status in ('completed','cancelled') then raise exception 'الشغلانة مقفولة (%)', j.status using errcode = 'P0001'; end if;

  update svc_jobs set status = p_status,
    started_at = case when p_status = 'in_progress' then coalesce(started_at, now()) else started_at end,
    provider_done_at = case when p_status = 'provider_done' then now() else provider_done_at end,
    completed_at = case when p_status = 'completed' then now() else completed_at end,
    cancelled_at = case when p_status = 'cancelled' then now() else cancelled_at end,
    cancel_reason = case when p_status = 'cancelled' then p_note else cancel_reason end,
    cancelled_by = case when p_status = 'cancelled' then (case when is_prov then 'provider' when is_res then 'resident' else 'admin' end) else cancelled_by end
   where id = j.id;
  insert into svc_job_events(job_id, status, actor, actor_id, note)
  values (j.id, p_status, case when is_prov then 'provider' when is_res then 'resident' else 'admin' end, auth.uid(), p_note);
  if p_status = 'completed' then perform svc_job_settle(j.id); end if;

  new_order_status := case p_status when 'in_progress' then 'started' when 'provider_done' then 'provider_done'
                      when 'completed' then 'completed' when 'cancelled' then 'cancelled' end;
  update svc_orders set status = new_order_status, updated_at = now(),
    cancel_reason = case when p_status = 'cancelled' then coalesce(p_note, cancel_reason) else cancel_reason end,
    cancelled_by = case when p_status = 'cancelled' then (case when is_prov then 'provider' when is_res then 'resident' else 'admin' end) else cancelled_by end
   where id = j.order_id and status is distinct from new_order_status;
  return jsonb_build_object('ok', true, 'status', p_status);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_job_settle(p_job uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j svc_jobs; base numeric; rate numeric; amt numeric;
begin
  select * into j from svc_jobs where id = p_job;
  if j.id is null then return null; end if;
  base := coalesce(j.collected_amount, j.final_price, j.agreed_price, 0);
  rate := svc_commission_rate();
  amt := round(base * rate, 2);
  insert into svc_commissions(job_id, order_id, provider_id, base_amount, rate, amount, status, due_at)
  values (j.id, j.order_id, j.provider_id, base, rate, amt, 'pending', now() + interval '14 days')
  on conflict (job_id) do update set base_amount = excluded.base_amount, rate = excluded.rate, amount = excluded.amount
    where svc_commissions.status = 'pending' and svc_commissions.amount <> excluded.amount;
  insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
  values ('job_value', j.id, j.order_id, j.provider_id, j.resident_id, base, 'in', 'direct', 'job:' || j.id || ':value', auth.uid())
  on conflict (idempotency_key) do nothing;
  insert into svc_transactions(kind, job_id, order_id, provider_id, user_id, amount, direction, method, idempotency_key, created_by)
  values ('commission', j.id, j.order_id, j.provider_id, j.provider_id, amt, 'out', 'accrual', 'job:' || j.id || ':commission', auth.uid())
  on conflict (idempotency_key) do nothing;
  return (select id from svc_commissions where job_id = j.id);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_job_visible(p_job uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select exists (
    select 1 from svc_jobs j
     where j.id = p_job
       and (j.resident_id = auth.uid()
            or exists (select 1 from svc_providers p where p.id = j.provider_id and p.user_id = auth.uid()))
  ) or svc_is_admin();
$function$;

CREATE OR REPLACE FUNCTION public.svc_jobs_touch()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin new.updated_at := now(); return new; end $function$;

CREATE OR REPLACE FUNCTION public.svc_ledger_immutable()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  raise exception 'السجل المالي مقفول: التعديل أو الحذف ممنوع (سجّل قيد عكسي بدل التعديل)' using errcode = 'P0001';
end $function$;

CREATE OR REPLACE FUNCTION public.svc_local_feed(p_kind text DEFAULT NULL::text, p_limit integer DEFAULT 20, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare me svc_profiles;
begin
  select * into me from svc_profiles where user_id = auth.uid();
  return coalesce((select jsonb_agg(t) from (
    select p.id, p.kind, p.title, left(coalesce(p.body,''), 220) as excerpt, p.media, p.is_pinned, p.publish_at,
           p.village_id, v.name_ar as village_name, a.name_ar as area_name
      from svc_local_posts p
      left join svc_villages v on v.id = p.village_id
      left join svc_areas a on a.id = p.area_id
     where p.status = 'published' and (not coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false) or not p.is_test)
       and coalesce(p.publish_at, p.created_at) <= now()
       and (p.expires_at is null or p.expires_at > now())
       and (p_kind is null or p.kind = p_kind)
       and (p.village_id is null or me.village_id is null or p.village_id = me.village_id
            or p.area_id = me.area_id or p.governorate_id = me.governorate_id or p.audience_scope = 'country')
     order by p.is_pinned desc, coalesce(p.publish_at, p.created_at) desc limit p_limit offset p_offset) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_local_post_get(p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p svc_local_posts;
begin
  select * into p from svc_local_posts where id = p_id;
  if p.id is null then raise exception 'الخبر مش موجود' using errcode = 'P0001'; end if;
  if p.status <> 'published' and not svc_is_admin() then raise exception 'المحتوى مش منشور' using errcode = 'P0001'; end if;
  update svc_local_posts set views = views + 1 where id = p.id;
  return jsonb_build_object('post', to_jsonb(p),
    'comments', case when p.comments_enabled then coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'body', c.body,
        'created_at', c.created_at, 'user_name', pf.full_name) order by c.created_at)
      from svc_post_comments c left join svc_profiles pf on pf.user_id = c.user_id
      where c.post_id = p.id and c.status = 'visible'), '[]'::jsonb) else '[]'::jsonb end);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_my_favorites()
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select coalesce(jsonb_agg(to_jsonb(p) order by p.display_name), '[]'::jsonb)
  from public.svc_public_providers p
  join public.svc_favorites f on f.provider_id = p.id
  where f.resident_id = auth.uid()
$function$;

CREATE OR REPLACE FUNCTION public.svc_my_jobs(p_role text DEFAULT 'provider'::text, p_limit integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid;
begin
  if p_role = 'provider' then
    pid := svc_my_provider_id();
    return coalesce((select jsonb_agg(t) from (
      select j.id, j.code, j.status, j.agreed_price, j.final_price, j.created_at, j.completed_at, j.scheduled_at,
             o.code as order_code, o.description, o.address_text, pf.full_name as resident_name, pf.phone as resident_phone,
             (select c.amount from svc_commissions c where c.job_id = j.id) as commission_amount,
             (select c.status from svc_commissions c where c.job_id = j.id) as commission_status
        from svc_jobs j join svc_orders o on o.id = j.order_id
        left join svc_profiles pf on pf.user_id = j.resident_id
       where j.provider_id = pid order by j.created_at desc limit p_limit) t), '[]'::jsonb);
  else
    return coalesce((select jsonb_agg(t) from (
      select j.id, j.code, j.status, j.agreed_price, j.final_price, j.created_at, j.completed_at, j.scheduled_at,
             o.code as order_code, o.description, pr.display_name as provider_name, pr.phone as provider_phone
        from svc_jobs j join svc_orders o on o.id = j.order_id
        left join svc_providers pr on pr.id = j.provider_id
       where j.resident_id = auth.uid() order by j.created_at desc limit p_limit) t), '[]'::jsonb);
  end if;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_my_orders(p_role text DEFAULT 'resident'::text, p_limit integer DEFAULT 30)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); pid uuid; res jsonb;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  pid := public.svc_my_provider_id();
  select coalesce(jsonb_agg(x order by x.created_at desc), '[]'::jsonb) into res from (
    select o.id, o.code, o.status, o.mode, o.description, o.address_text, o.scheduled_at,
           o.agreed_price, o.final_price, o.estimate_max, o.created_at, o.is_test,
           c.name_ar as category_name, s.name_ar as service_name,
           pr.display_name as provider_name, pr.id as provider_id, rr.full_name as resident_name,
           (select count(*) from public.svc_quotes q where q.order_id = o.id and q.status in ('sent','countered')) as quotes_count,
           (select r.stars from public.svc_reviews r where r.order_id = o.id) as my_review_stars,
           mq.id as my_quote_id, mq.status as my_quote_status
    from public.svc_orders o
    join public.svc_categories c on c.id = o.category_id
    join public.svc_services s on s.id = o.service_id
    left join public.svc_providers pr on pr.id = o.provider_id
    left join public.svc_profiles rr on rr.user_id = o.resident_id
    left join lateral (
      select q.id, q.status from public.svc_quotes q
      where p_role = 'provider' and q.order_id = o.id and q.provider_id = pid
      order by (q.status in ('sent','countered')) desc, q.created_at desc
      limit 1
    ) mq on true
    where (p_role = 'provider' and (o.provider_id = pid
            or exists (select 1 from public.svc_order_targets t where t.order_id = o.id and t.provider_id = pid)))
       or (p_role <> 'provider' and o.resident_id = uid)
    order by o.created_at desc limit greatest(1, least(100, p_limit))) x;
  return res;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_my_payouts(p_limit integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := svc_my_provider_id();
begin
  if pid is null then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(to_jsonb(p) order by p.created_at desc) from (
    select * from svc_payouts where provider_id = pid order by created_at desc limit p_limit) p), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_my_provider_id()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select id from public.svc_providers where user_id = auth.uid();
$function$;

CREATE OR REPLACE FUNCTION public.svc_my_receipts(p_limit integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select coalesce(jsonb_agg(x order by x->>'issued_at' desc), '[]'::jsonb) from (
    select jsonb_build_object(
      'id', r.id, 'receipt_no', r.receipt_no, 'order_id', r.order_id,
      'order_code', (select code from public.svc_orders where id = r.order_id),
      'amount', r.amount, 'commission_rate', r.commission_rate,
      'commission_amount', r.commission_amount, 'payment_method', r.payment_method,
      'service', (select s.name_ar from public.svc_orders o join public.svc_services s on s.id = o.service_id
                   where o.id = r.order_id),
      'provider_name', (select display_name from public.svc_providers where id = r.provider_id),
      'resident_name', (select full_name from public.svc_profiles where user_id = r.resident_id),
      'issued_at', r.issued_at) as x
    from public.svc_receipts r
    where r.resident_id = auth.uid()
       or r.provider_id = public.svc_my_provider_id()
       or public.svc_is_admin()
    limit greatest(coalesce(p_limit,50),1)
  ) t;
$function$;

CREATE OR REPLACE FUNCTION public.svc_notification_prefs_get()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p svc_notification_prefs;
begin
  select * into p from svc_notification_prefs where user_id = auth.uid();
  if p.user_id is null then
    insert into svc_notification_prefs(user_id) values (auth.uid()) on conflict do nothing;
    select * into p from svc_notification_prefs where user_id = auth.uid();
  end if;
  return to_jsonb(p);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_notification_prefs_set(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  insert into svc_notification_prefs(user_id, orders, offers, messages, community, marketing)
  values (auth.uid(), coalesce((p->>'orders')::boolean,true), coalesce((p->>'offers')::boolean,true),
          coalesce((p->>'messages')::boolean,true), coalesce((p->>'community')::boolean,true),
          coalesce((p->>'marketing')::boolean,false))
  on conflict (user_id) do update set
    orders = coalesce((p->>'orders')::boolean, svc_notification_prefs.orders),
    offers = coalesce((p->>'offers')::boolean, svc_notification_prefs.offers),
    messages = coalesce((p->>'messages')::boolean, svc_notification_prefs.messages),
    community = coalesce((p->>'community')::boolean, svc_notification_prefs.community),
    marketing = coalesce((p->>'marketing')::boolean, svc_notification_prefs.marketing),
    updated_at = now();
  return svc_notification_prefs_get();
end $function$;

CREATE OR REPLACE FUNCTION public.svc_notifications_list(p_limit integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id',n.id,'kind',n.kind,'title',n.title,'body',n.body,
      'order_id',n.order_id,'read_at',n.read_at,'created_at',n.created_at) order by n.created_at desc)
    from (select * from public.svc_notifications where user_id = uid
           order by created_at desc limit greatest(1,least(200,p_limit))) n), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_notifications_read(p_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  if p_id is null then
    update public.svc_notifications set read_at = now() where user_id = uid and read_at is null;
  else
    update public.svc_notifications set read_at = now() where id = p_id and user_id = uid;
  end if;
  return jsonb_build_object('ok', true);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_notify(p_user uuid, p_kind text, p_title text, p_body text DEFAULT NULL::text, p_order uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if p_user is null then return; end if;
  insert into public.svc_notifications(user_id, kind, title, body, order_id)
  values (p_user, p_kind, p_title, p_body, p_order);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_open_dispute(p_order uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); o public.svc_orders; d public.svc_disputes; jid uuid; other uuid;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if not (o.resident_id = uid or (pid is not null and o.provider_id = pid)) then
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  if p_reason is null or btrim(p_reason) = '' then
    raise exception 'سبب الشكوى مطلوب' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.svc_disputes where order_id = o.id and status = 'open') then
    raise exception 'فيه نزاع مفتوح على الطلب ده بالفعل' using errcode = 'P0001';
  end if;
  select id into jid from public.svc_jobs where order_id = o.id limit 1;
  insert into public.svc_disputes(order_id, job_id, opened_by, reason)
  values (o.id, jid, uid, p_reason) returning * into d;
  update public.svc_orders set status = 'disputed', updated_at = now() where id = o.id;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (uid, 'dispute_open', 'dispute', d.id::text,
          jsonb_build_object('order_id', o.id, 'job_id', jid, 'reason', p_reason));
  other := case when uid = o.resident_id then (select user_id from public.svc_providers where id = o.provider_id) else o.resident_id end;
  if other is not null then
    perform public.svc_notify(other, 'order', 'نزاع مفتوح',
      'اتفتح نزاع على الطلب — الخطوات متجمدة لحد قرار الإدارة.', o.id);
  end if;
  return to_jsonb(d);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_open_job_dispute(p_job uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j public.svc_jobs;
begin
  select * into j from public.svc_jobs where id = p_job;
  if j.id is null then raise exception 'الشغلانة مش موجودة' using errcode = 'P0001'; end if;
  return public.svc_open_dispute(j.order_id, p_reason);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_order_code()
 RETURNS text
 LANGUAGE sql
AS $function$
  select 'SHB-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 5));
$function$;

CREATE OR REPLACE FUNCTION public.svc_order_detail(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; pid uuid; pr public.svc_providers;
        rr public.svc_profiles; reveal boolean; res jsonb;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  pid := public.svc_my_provider_id();
  if not (o.resident_id = uid or (pid is not null and (o.provider_id = pid
          or exists (select 1 from public.svc_order_targets t where t.order_id = o.id and t.provider_id = pid)))
          or public.svc_is_admin()) then
    raise exception 'مالكش صلاحية على الطلب ده' using errcode = 'P0001';
  end if;
  select * into pr from public.svc_providers where id = o.provider_id;
  select * into rr from public.svc_profiles where user_id = o.resident_id;
  reveal := o.status in ('agreed','on_way','arrived','started','provider_done','completed');
  select jsonb_build_object(
    'order', to_jsonb(o),
    'category', (select name_ar from public.svc_categories where id = o.category_id),
    'service', (select name_ar from public.svc_services where id = o.service_id),
    'village', (select name_ar from public.svc_villages where id = o.village_id),
    'resident', jsonb_build_object('name', rr.full_name, 'phone', case when reveal then rr.phone else null end),
    'provider', case when pr.id is null then null else jsonb_build_object(
        'id', pr.id, 'name', pr.display_name, 'headline', pr.headline, 'rating_avg', pr.rating_avg,
        'rating_count', pr.rating_count, 'discipline_points', pr.discipline_points,
        'phone', case when reveal then pr.phone else null end) end,
    'quotes', coalesce((select jsonb_agg(jsonb_build_object('id',q.id,'provider_id',q.provider_id,
        'provider_name',(select display_name from public.svc_providers where id = q.provider_id),
        'rating_avg',(select rating_avg from public.svc_providers where id = q.provider_id),
        'discipline_points',(select discipline_points from public.svc_providers where id = q.provider_id),
        'price',q.price,'note',q.note,'eta_minutes',q.eta_minutes,'status',q.status,'created_at',q.created_at)
        order by q.price) from public.svc_quotes q where q.order_id = o.id), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object('id',e.id,'actor',e.actor,'kind',e.kind,
        'price',e.price,'body',e.body,'created_at',e.created_at) order by e.created_at)
        from public.svc_quote_events e where e.order_id = o.id), '[]'::jsonb),
    'messages', coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'sender_id',m.sender_id,
        'role',m.sender_role,'body',m.body,'kind',m.kind,'created_at',m.created_at) order by m.created_at)
        from public.svc_messages m where m.order_id = o.id), '[]'::jsonb),
    'review', (select jsonb_build_object('id',r.id,'stars',r.stars,'tags',r.tags,'comment',r.comment,
        'reply',r.provider_reply,'created_at',r.created_at) from public.svc_reviews r where r.order_id = o.id),
    'dispute', (select jsonb_build_object('id',d.id,'status',d.status,'reason',d.reason,'decision',d.decision)
        from public.svc_disputes d where d.order_id = o.id order by d.created_at desc limit 1),
    'receipt', (select jsonb_build_object('receipt_no',r.receipt_no,'amount',r.amount,
        'commission_rate',r.commission_rate,'commission_amount',r.commission_amount,
        'payment_method',r.payment_method,'issued_at',r.issued_at)
        from public.svc_receipts r where r.order_id = o.id),
    'fair_price', public.svc_fair_price(o.service_id, (select area_id from public.svc_villages where id = o.village_id)),
    'counters_used', (select count(*) from public.svc_quote_events e where e.order_id = o.id and e.kind = 'counter' and e.actor = 'resident')
  ) into res;
  return res;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_order_disputes(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o public.svc_orders; pid uuid := public.svc_my_provider_id();
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if not (public.svc_is_admin() or o.resident_id = auth.uid() or (pid is not null and o.provider_id = pid)) then
    raise exception 'مالكش صلاحية' using errcode = 'P0001';
  end if;
  return coalesce((select jsonb_agg(to_jsonb(d) order by d.created_at) from public.svc_disputes d
                    where d.order_id = o.id), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_order_media_add(p_order uuid, p_path text, p_mime text DEFAULT NULL::text, p_bytes bigint DEFAULT NULL::bigint, p_kind text DEFAULT 'photo'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o svc_orders; n int; rid uuid; maxn int := 6;
begin
  select * into o from svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> auth.uid() then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if p_kind not in ('photo','video','doc') then raise exception 'نوع ميديا غير معروف' using errcode = 'P0001'; end if;
  if p_bytes is not null and p_bytes > 8388608 then raise exception 'أقصى حجم للملف 8 ميجا' using errcode = 'P0001'; end if;
  select count(*) into n from svc_order_media where order_id = o.id and kind = p_kind;
  if n >= maxn then raise exception 'أقصى عدد ملفات % لكل طلب', maxn using errcode = 'P0001'; end if;
  insert into svc_order_media(order_id, uploader_id, file_path, mime_type, byte_size, kind)
  values (o.id, auth.uid(), p_path, p_mime, p_bytes, p_kind) returning id into rid;
  update svc_orders set photos = coalesce(photos,'[]'::jsonb) || to_jsonb(p_path), updated_at = now() where id = o.id;
  return jsonb_build_object('ok', true, 'id', rid, 'count', n + 1);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_order_media_list(p_order uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if not svc_order_visible(p_order) then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  return coalesce((select jsonb_agg(to_jsonb(m) order by m.created_at) from svc_order_media m where m.order_id = p_order), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_order_media_remove(p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare m svc_order_media;
begin
  select * into m from svc_order_media where id = p_id;
  if m.id is null then raise exception 'الملف مش موجود' using errcode = 'P0001'; end if;
  if m.uploader_id <> auth.uid() and not svc_is_admin() then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  delete from svc_order_media where id = p_id;
  update svc_orders set photos = coalesce((select jsonb_agg(x) from jsonb_array_elements(photos) x where x <> to_jsonb(m.file_path)), '[]'::jsonb)
   where id = m.order_id;
  return jsonb_build_object('ok', true);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_order_set_answers(p_order uuid, p_answers jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o svc_orders; f record; v text;
begin
  select * into o from svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> auth.uid() then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status not in ('draft','sent','quoted') then raise exception 'مينفعش تعدل أسئلة الطلب بعد الاتفاق' using errcode = 'P0001'; end if;
  for f in select * from svc_category_fields
            where is_active and applies_to = 'order' and (service_id = o.service_id or category_id = o.category_id)
  loop
    v := p_answers ->> f.code;
    if f.is_required and (v is null or v = '') then
      raise exception 'السؤال "%" مطلوب', f.label_ar using errcode = 'P0001';
    end if;
    if v is not null and f.field_type = 'number' and (v !~ '^-?[0-9]+(\.[0-9]+)?$') then
      raise exception 'السؤال "%" لازم يكون رقم', f.label_ar using errcode = 'P0001';
    end if;
  end loop;
  update svc_orders set answers = coalesce(p_answers,'{}'::jsonb), updated_at = now() where id = o.id;
  return jsonb_build_object('ok', true, 'answers', coalesce(p_answers,'{}'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_order_visible(p_order uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select exists (
    select 1 from public.svc_orders o
     where o.id = p_order
       and (o.resident_id = auth.uid()
            or public.svc_is_admin()
            or exists (select 1 from public.svc_providers p
                        where p.id = o.provider_id and p.user_id = auth.uid())
            or exists (select 1 from public.svc_order_targets t
                        join public.svc_providers p2 on p2.id = t.provider_id
                       where t.order_id = o.id and p2.user_id = auth.uid()))
  );
$function$;

CREATE OR REPLACE FUNCTION public.svc_orders_flow_sync()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare jid uuid;
begin
  if new.status = 'agreed' then
    jid := svc_job_open(new.id);
    update svc_jobs set agreed_price = coalesce(new.agreed_price, agreed_price), status = 'scheduled', updated_at = now()
     where order_id = new.id;
  elsif new.status in ('on_way','arrived','started') then
    update svc_jobs set status = 'in_progress', started_at = coalesce(started_at, now()), updated_at = now()
     where order_id = new.id;
  elsif new.status = 'provider_done' then
    update svc_jobs set status = 'provider_done', provider_done_at = now(),
           final_price = coalesce(new.final_price, final_price),
           collected_amount = coalesce(new.collected_amount, collected_amount),
           collection_method = coalesce(new.collection_method, collection_method), updated_at = now()
     where order_id = new.id;
  elsif new.status = 'completed' then
    jid := svc_job_open(new.id);
    update svc_jobs set status = 'completed', completed_at = now(),
           final_price = coalesce(new.final_price, new.agreed_price, final_price),
           collected_amount = coalesce(new.collected_amount, new.final_price, new.agreed_price, collected_amount),
           collection_method = coalesce(new.collection_method, collection_method), updated_at = now()
     where order_id = new.id;
    perform svc_job_settle(jid);
  elsif new.status = 'cancelled' then
    update svc_jobs set status = 'cancelled', cancelled_at = now(),
           cancel_reason = new.cancel_reason, cancelled_by = coalesce(new.cancelled_by, 'system'), updated_at = now()
     where order_id = new.id;
  elsif new.status = 'disputed' then
    update svc_jobs set status = 'disputed', updated_at = now() where order_id = new.id;
  end if;
  if jid is not null then
    insert into svc_job_events(job_id, status, actor, actor_id, note)
    values (jid, new.status, case when auth.uid() is null then 'system' else 'resident' end, auth.uid(), 'تحديث حالة من الطلب');
  end if;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_orders_test_flag()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if not new.is_test then
    new.is_test := coalesce((select p.is_test from svc_profiles p where p.user_id = new.resident_id), false);
  end if;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_places()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select jsonb_build_object(
    'governorates', coalesce((select jsonb_agg(jsonb_build_object('id',g.id,'name',g.name_ar,'slug',g.slug) order by g.sort, g.name_ar)
                              from public.svc_governorates g where g.is_active), '[]'::jsonb),
    'areas', coalesce((select jsonb_agg(jsonb_build_object('id',a.id,'governorate_id',a.governorate_id,'kind',a.kind,
                              'name',a.name_ar,'is_open',a.is_open) order by a.sort, a.name_ar)
                       from public.svc_areas a where a.is_active), '[]'::jsonb),
    'villages', coalesce((select jsonb_agg(jsonb_build_object('id',v.id,'area_id',v.area_id,'name',v.name_ar,
                              'is_open',v.is_open,'lat',v.lat,'lng',v.lng) order by v.sort, v.name_ar)
                          from public.svc_villages v where v.is_active), '[]'::jsonb));
$function$;

CREATE OR REPLACE FUNCTION public.svc_popular_categories(p_village uuid DEFAULT NULL::uuid, p_limit integer DEFAULT 8)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select coalesce(jsonb_agg(x.obj order by x.orders_count desc, x.providers_count desc, x.sort), '[]'::jsonb)
  from (
    select (c->>'sort')::int sort, (c->>'orders_count')::int orders_count,
           (c->>'providers_count')::int providers_count, c as obj
      from jsonb_array_elements(public.svc_catalog_summary(p_village)) c
     where (c->>'status') = 'active'
     limit greatest(p_limit, 1)
  ) x;
$function$;

CREATE OR REPLACE FUNCTION public.svc_post_comment_add(p_post uuid, p_body text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p svc_local_posts; cid uuid;
begin
  select * into p from svc_local_posts where id = p_post;
  if p.id is null then raise exception 'الخبر مش موجود' using errcode = 'P0001'; end if;
  if not p.comments_enabled then raise exception 'التعليقات مقفولة على المحتوى ده' using errcode = 'P0001'; end if;
  if coalesce(trim(p_body),'') = '' then raise exception 'التعليق فاضي' using errcode = 'P0001'; end if;
  insert into svc_post_comments(post_id, user_id, body) values (p.id, auth.uid(), p_body) returning id into cid;
  return jsonb_build_object('ok', true, 'comment_id', cid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_provider_categories_set(p_category_ids uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := svc_my_provider_id();
begin
  if pid is null then raise exception 'مفيش ملف مزوّد' using errcode = 'P0001'; end if;
  delete from svc_provider_categories where provider_id = pid;
  insert into svc_provider_categories(provider_id, category_id)
  select pid, unnest(p_category_ids) on conflict do nothing;
  return jsonb_build_object('ok', true);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_provider_detail(p_provider uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare res jsonb; uid uuid := auth.uid(); agreed boolean;
begin
  select exists (select 1 from public.svc_orders o
                  where o.resident_id = uid and o.provider_id = p_provider
                    and o.status in ('agreed','on_way','arrived','started','provider_done','completed')) into agreed;
  select jsonb_build_object(
    'provider', to_jsonb(pp),
    'services', coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'name',s.name_ar,'price_min',ps.price_min,'price_max',ps.price_max))
                 from public.svc_provider_services ps join public.svc_services s on s.id = ps.service_id
                 where ps.provider_id = pp.id and ps.is_active), '[]'::jsonb),
    'hours', coalesce((select jsonb_agg(jsonb_build_object('weekday',h.weekday,'from',h.from_time,'to',h.to_time,'is_off',h.is_off) order by h.weekday)
                 from public.svc_provider_hours h where h.provider_id = pp.id), '[]'::jsonb),
    'reviews', coalesce((select jsonb_agg(jsonb_build_object('id',r.id,'stars',r.stars,'tags',r.tags,'comment',r.comment,
                 'reply',r.provider_reply,'created_at',r.created_at,'resident',r.resident_name) order by r.created_at desc)
                 from public.svc_public_reviews r where r.provider_id = pp.id limit 10), '[]'::jsonb),
    'offers', coalesce((select jsonb_agg(jsonb_build_object('id',of.id,'title',of.title,'body',of.body,'type',of.discount_type,'value',of.value,'ends_at',of.ends_at))
                 from public.svc_offers of where of.provider_id = pp.id and of.is_active
                   and (of.ends_at is null or of.ends_at > now())), '[]'::jsonb),
    'phone', case when agreed then (select phone from public.svc_providers where id = p_provider) else null end
  ) into res
  from public.svc_public_providers pp where pp.id = p_provider;
  if res is null then raise exception 'المزّود مش موجود أو لسه مش موثّق' using errcode = 'P0001'; end if;
  return res;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_provider_doc_add(p_kind text, p_path text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); d public.svc_provider_docs;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  if p_kind not in ('id_front','id_back','selfie','reference','license') then
    raise exception 'نوع المستند غير معروف' using errcode = 'P0001';
  end if;
  insert into public.svc_provider_docs(provider_id, kind, file_path) values (pid, p_kind, p_path) returning * into d;
  update public.svc_providers set verification_status = 'pending', updated_at = now()
   where id = pid and verification_status in ('draft','rejected');
  return to_jsonb(d);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_provider_portfolio_add(p_path text, p_caption text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := svc_my_provider_id(); rid uuid;
begin
  if pid is null then raise exception 'مفيش ملف مزوّد' using errcode = 'P0001'; end if;
  insert into svc_provider_portfolio(provider_id, file_path, caption) values (pid, p_path, p_caption) returning id into rid;
  return jsonb_build_object('ok', true, 'id', rid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_provider_portfolio_remove(p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := svc_my_provider_id();
begin
  delete from svc_provider_portfolio where id = p_id and (provider_id = pid or svc_is_admin());
  return jsonb_build_object('ok', true);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_provider_reply_review(p_review uuid, p_text text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); r public.svc_reviews;
begin
  select * into r from public.svc_reviews where id = p_review;
  if r.id is null then raise exception 'التقييم مش موجود' using errcode = 'P0001'; end if;
  if r.provider_id <> pid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  update public.svc_reviews set provider_reply = p_text, replied_at = now() where id = p_review returning * into r;
  return to_jsonb(r);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_provider_requirements_status(p_provider uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  with req as (
    select distinct r.doc_kind, s.name_ar as service_name
      from public.svc_provider_services ps
      join public.svc_services s on s.id = ps.service_id and ps.is_active
      join public.svc_service_requirements r on r.service_id = s.id and r.is_required
     where ps.provider_id = p_provider
  ), have as (
    select distinct d.kind from public.svc_provider_docs d
     where d.provider_id = p_provider and d.status = 'approved'
  )
  select jsonb_build_object(
    'ok', not exists (select 1 from req where req.doc_kind not in (select kind from have)),
    'required', coalesce((select jsonb_agg(distinct jsonb_build_object('doc_kind', doc_kind, 'service', service_name)) from req), '[]'::jsonb),
    'missing', coalesce((select jsonb_agg(distinct jsonb_build_object('doc_kind', doc_kind, 'service', service_name))
                          from req where req.doc_kind not in (select kind from have)), '[]'::jsonb));
$function$;

CREATE OR REPLACE FUNCTION public.svc_provider_set_availability(p_hours jsonb DEFAULT NULL::jsonb, p_travel_fee numeric DEFAULT NULL::numeric, p_available boolean DEFAULT NULL::boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); h jsonb;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  if p_hours is not null then
    delete from public.svc_provider_hours where provider_id = pid;
    for h in select * from jsonb_array_elements(p_hours) loop
      insert into public.svc_provider_hours(provider_id, weekday, from_time, to_time, is_off)
      values (pid, (h->>'weekday')::int, nullif(h->>'from','')::time, nullif(h->>'to','')::time,
              coalesce((h->>'is_off')::boolean, false))
      on conflict (provider_id, weekday) do update set from_time = excluded.from_time,
        to_time = excluded.to_time, is_off = excluded.is_off;
    end loop;
  end if;
  update public.svc_providers set travel_fee = coalesce(p_travel_fee, travel_fee),
         is_available = coalesce(p_available, is_available), updated_at = now() where id = pid;
  return (select to_jsonb(x) from public.svc_providers x where id = pid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_provider_status(p_order uuid, p_status text, p_final numeric DEFAULT NULL::numeric, p_collected numeric DEFAULT NULL::numeric, p_method text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); o public.svc_orders; coll numeric; meth text;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.provider_id <> pid then raise exception 'الطلب ده مش بتاعك' using errcode = 'P0001'; end if;
  if p_status = 'provider_done' then
    if o.status not in ('agreed','on_way','arrived','started') then
      raise exception 'الطلب مش في مرحلة التنفيذ' using errcode = 'P0001';
    end if;
    if p_final is null or p_final <= 0 then raise exception 'اكتب السعر النهائي' using errcode = 'P0001'; end if;
    coll := coalesce(p_collected, p_final);
    if coll <= 0 then raise exception 'اكتب المبلغ اللي حصّلته' using errcode = 'P0001'; end if;
    meth := public.svc_collection_method_ok(coalesce(p_method, 'cash'));
    update public.svc_orders set status = 'provider_done', final_price = p_final,
           collected_amount = coll, collection_method = meth,
           collected_at = now(), collected_by = auth.uid(),
           provider_confirmed_at = now(),
           increase_requested = case when p_final > coalesce(agreed_price,0) then p_final else null end,
           updated_at = now() where id = o.id;
    insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
    values (o.id, auth.uid(), 'provider',
      'المزّود أكد إن الشغل خلص. السعر النهائي ' || p_final || ' ج. والمبلغ اللي حصّله ' || coll || ' ج.', 'system');
    perform public.svc_notify(o.resident_id, 'order', 'المزوّد خلص الشغل',
      'أكد إتمام الطلب ' || o.code || '. المبلغ المحصّل ' || coll || ' ج — راجعه وأكد أو اعترض.', o.id);
  elsif p_status in ('on_way','arrived','started') then
    if o.status not in ('agreed','on_way','arrived','started') then
      raise exception 'الطلب مش في مرحلة التنفيذ' using errcode = 'P0001';
    end if;
    update public.svc_orders set status = p_status, updated_at = now() where id = o.id;
    insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
    values (o.id, auth.uid(), 'provider',
      case p_status when 'on_way' then 'المزّود في الطريق إليك'
                    when 'arrived' then 'المزّود وصل'
                    else 'المزّود بدأ الشغل' end, 'system');
    perform public.svc_notify(o.resident_id, 'order', 'تحديث على طلبك',
      case p_status when 'on_way' then 'المزّود في الطريق' when 'arrived' then 'المزّود وصل'
                    else 'المزّود بدأ الشغل' end, o.id);
  else
    raise exception 'حالة غير مسموحة' using errcode = 'P0001';
  end if;
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_publish_order(p_order uuid, p_targets uuid[] DEFAULT NULL::uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; s public.svc_settings; tgt uuid; tgts uuid[]; n int;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status <> 'draft' then raise exception 'الطلب ده مش مسودة (%)', o.status using errcode = 'P0001'; end if;
  s := public.svc_setting();
  -- الحقول المطلوبة في نموذج الخدمة لازم تكون مكتملة قبل النشر
  declare missing text;
  begin
    select string_agg(f.label_ar, '، ' order by f.sort) into missing
      from public.svc_category_fields f
     where f.is_active and f.is_required and f.applies_to = 'order'
       and (f.service_id = o.service_id
            or (f.service_id is null and f.category_id = o.category_id))
       and coalesce(btrim(coalesce(o.answers ->> f.code, '')), '') = '';
    if missing is not null then
      raise exception 'لازم تكمّل الحقول المطلوبة قبل النشر: %', missing using errcode = 'P0001';
    end if;
  end;
  if coalesce(btrim(o.description), '') = '' then
    raise exception 'اكتب وصف الطلب قبل النشر' using errcode = 'P0001';
  end if;
  if o.mode not in ('direct','quotes') then raise exception 'نوع الطلب غير معروف' using errcode = 'P0001'; end if;
  if o.estimate_max is not null and o.estimate_max < s.min_order_amount then
    raise exception 'أقل مبلغ للطلب % ج.', s.min_order_amount using errcode = 'P0001';
  end if;
  tgts := coalesce(p_targets, o.draft_targets, '{}');
  tgts := array(select t from unnest(tgts) t
                 where exists (select 1 from public.svc_providers p where p.id = t and p.verification_status = 'approved'));
  n := coalesce(array_length(tgts, 1), 0);
  if o.mode = 'direct' and n <> 1 then
    raise exception 'الطلب المباشر محتاج مزّود واحد معتمد' using errcode = 'P0001';
  end if;
  if o.mode = 'quotes' and n < 1 then
    raise exception 'اختار مزّود واحد على الأقل قبل النشر' using errcode = 'P0001';
  end if;
  if n > s.max_quote_targets then
    raise exception 'أقصى عدد مزّودين للعرض %', s.max_quote_targets using errcode = 'P0001';
  end if;
  if (select count(*) from public.svc_orders o2
        where o2.resident_id = uid
          and o2.status <> 'draft'
          and o2.created_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
     ) >= coalesce(s.max_orders_per_day, 10) then
    raise exception 'وصلت للحد اليومي لعدد الطلبات (%). جرّب تاني بكرة.', coalesce(s.max_orders_per_day, 10) using errcode = 'P0001';
  end if;
  delete from public.svc_order_targets where order_id = o.id;
  foreach tgt in array tgts loop
    insert into public.svc_order_targets(order_id, provider_id) values (o.id, tgt);
  end loop;
  update public.svc_orders set status = 'sent', draft_targets = null, updated_at = now(),
         response_deadline = now() + make_interval(mins => s.provider_response_min)
   where id = o.id;
  insert into public.svc_quote_events(order_id, actor, actor_id, kind, price, body)
  values (o.id, 'resident', uid, 'offer', o.estimate_max,
          case when o.mode = 'direct' then 'طلب مباشر' else 'طلب عروض سعر' end);
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_quote_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if old.status = 'accepted' and current_setting('app.quote_amend', true) is distinct from 'on' then
    if new.price is distinct from old.price or new.eta_minutes is distinct from old.eta_minutes then
      raise exception 'سعر العرض المقبول مقفول — أي تعديل بعرض جديد أو موافقة موثقة' using errcode = 'P0001';
    end if;
    if new.status is distinct from old.status and new.status <> 'accepted' then
      raise exception 'العرض المقبول ميتغيرش لـ«%» من غير قرار موثق', new.status using errcode = 'P0001';
    end if;
  end if;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_receipt_immutable()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  if new.amount <> old.amount or new.commission_amount <> old.commission_amount or new.commission_rate <> old.commission_rate then
    raise exception 'الإيصال مقفول: المبالغ مينفعش تتعدل' using errcode = 'P0001';
  end if;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_receipt_no()
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare d text := to_char(now(), 'YYMMDD'); n int;
begin
  select count(*) + 1 into n from public.svc_receipts where receipt_no like 'R' || d || '-%';
  return 'R' || d || '-' || lpad(n::text, 4, '0');
end $function$;

CREATE OR REPLACE FUNCTION public.svc_refresh_fair_prices()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare n int;
begin
  if not (public.svc_is_admin() or auth.uid() is null) then
    raise exception 'للإدارة بس' using errcode = 'P0001';
  end if;
  delete from public.svc_fair_prices;
  insert into public.svc_fair_prices(service_id, area_id, p05, p50, p95, sample_count, updated_at)
  select o.service_id, v.area_id,
         round(percentile_cont(0.05) within group (order by o.final_price)::numeric, 2),
         round(percentile_cont(0.50) within group (order by o.final_price)::numeric, 2),
         round(percentile_cont(0.95) within group (order by o.final_price)::numeric, 2),
         count(*), now()
    from public.svc_orders o join public.svc_villages v on v.id = o.village_id
   where o.status = 'completed' and o.final_price is not null and o.created_at > now() - interval '90 days'
   group by 1,2 having count(*) >= 20;
  get diagnostics n = row_count;
  return n;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_refund_request(p_order uuid, p_amount numeric, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare o svc_orders; rid uuid;
begin
  select * into o from svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> auth.uid() and not svc_is_admin() then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'المبلغ لازم يكون أكبر من صفر' using errcode = 'P0001'; end if;
  insert into svc_refunds(order_id, job_id, amount, reason, requested_by)
  values (o.id, (select id from svc_jobs where order_id = o.id), p_amount, p_reason, auth.uid())
  returning id into rid;
  return jsonb_build_object('ok', true, 'refund_id', rid, 'status', 'pending');
end $function$;

CREATE OR REPLACE FUNCTION public.svc_report_content(p_target_type text, p_target_id uuid, p_reason_code text, p_body text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare rid uuid;
begin
  if auth.uid() is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  if p_target_type not in ('provider','order','job','review','post','comment','user','message','job_listing') then
    raise exception 'نوع غير معروف' using errcode = 'P0001';
  end if;
  insert into svc_reports(reporter_id, target_type, target_id, reason_code, body)
  values (auth.uid(), p_target_type, p_target_id, p_reason_code, p_body) returning id into rid;
  return jsonb_build_object('ok', true, 'report_id', rid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_require_admin()
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if not public.svc_is_admin() then
    raise exception 'للإدارة بس' using errcode = 'P0001';
  end if;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_require_permission(p_code text)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if not svc_has_permission(p_code) then
    raise exception 'مش عندك صلاحية: %', p_code using errcode = 'P0001';
  end if;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_respond_counter(p_quote uuid, p_action text, p_price numeric DEFAULT NULL::numeric, p_body text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); q public.svc_quotes; o public.svc_orders; newprice numeric;
begin
  select * into q from public.svc_quotes where id = p_quote for update;
  if q.id is null then raise exception 'العرض مش موجود' using errcode = 'P0001'; end if;
  if q.provider_id <> pid then raise exception 'مالكش صلاحية على العرض ده' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = q.order_id for update;
  if o.status not in ('sent','quoted') then raise exception 'الطلب مابقاش في مرحلة التفاوض' using errcode = 'P0001'; end if;
  if p_action = 'reject' then
    update public.svc_quotes set status = 'rejected', updated_at = now() where id = q.id;
    insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, body)
    values (o.id, q.id, 'provider', auth.uid(), 'reject', coalesce(p_body,'تم رفض العرض'));
    return jsonb_build_object('ok', true, 'status', 'rejected');
  elsif p_action = 'counter' then
    if p_price is null or p_price <= 0 then raise exception 'اكتب سعر صحيح' using errcode = 'P0001'; end if;
    update public.svc_quotes set price = p_price, status = 'sent', updated_at = now() where id = q.id;
    insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
    values (o.id, q.id, 'provider', auth.uid(), 'offer', p_price, p_body);
    return jsonb_build_object('ok', true, 'status', 'sent', 'price', p_price);
  elsif p_action = 'accept' then
    newprice := coalesce((select price from public.svc_quote_events e
                           where e.order_id = o.id and e.kind = 'counter' and e.actor = 'resident'
                           order by e.created_at desc limit 1), q.price);
    update public.svc_quotes set price = newprice, updated_at = now() where id = q.id;
    return public.svc_agree(o.id, q.id, newprice);
  else
    raise exception 'الإجراء غير معروف' using errcode = 'P0001';
  end if;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_reviews_aggregate()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid;
begin
  pid := coalesce(new.provider_id, old.provider_id);
  update svc_providers p set
    rating_avg = coalesce((select round(avg(r.stars)::numeric, 2) from svc_reviews r where r.provider_id = pid and not r.is_hidden), 0),
    rating_count = (select count(*) from svc_reviews r where r.provider_id = pid and not r.is_hidden),
    updated_at = now()
  where p.id = pid;
  return null;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_search_providers(p_category uuid DEFAULT NULL::uuid, p_service uuid DEFAULT NULL::uuid, p_village uuid DEFAULT NULL::uuid, p_q text DEFAULT NULL::text, p_sort text DEFAULT 'best'::text, p_limit integer DEFAULT 20, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare res jsonb; hide boolean;
begin
  select hide_test_data into hide from public.svc_settings where id = 1;
  with base as (
    select pp.*,
      (select min(ps.price_min) from public.svc_provider_services ps
        where ps.provider_id = pp.id and ps.is_active and (p_service is null or ps.service_id = p_service)) as price_min
    from public.svc_public_providers pp
    where (p_category is null or pp.category_id = p_category)
      and (p_village is null or pp.village_id = p_village)
      and (p_q is null or p_q = '' or pp.display_name ilike '%'||p_q||'%'
           or coalesce(pp.headline,'') ilike '%'||p_q||'%' or coalesce(pp.bio,'') ilike '%'||p_q||'%')
      and (p_service is null or exists (select 1 from public.svc_provider_services ps2
             where ps2.provider_id = pp.id and ps2.service_id = p_service and ps2.is_active))
      and (not hide or pp.is_test = false)
  ), ordered as (
    select * from base
    order by is_featured desc,
             case when p_sort = 'rating' then rating_avg end desc nulls last,
             case when p_sort = 'price' then price_min end asc nulls last,
             discipline_points desc, rating_avg desc, completed_orders desc
    limit greatest(1, least(50, p_limit)) offset greatest(0, p_offset)
  )
  select coalesce(jsonb_agg(to_jsonb(ordered)), '[]'::jsonb) into res from ordered;
  return res;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_search_services(p_q text DEFAULT NULL::text, p_main uuid DEFAULT NULL::uuid, p_sub uuid DEFAULT NULL::uuid, p_village uuid DEFAULT NULL::uuid, p_limit integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  with svc as (
    select s.id, s.slug, s.name_ar, s.needs_license, s.is_active, s.category_id_path,
           sub.id as sub_id, sub.name_ar as sub_name,
           main.id as main_id, main.name_ar as main_name,
           case when p_village is null then null else public.svc_service_availability(s.id, p_village) end as av
      from public.svc_services s
      join public.svc_categories sub on sub.id = s.category_id
      left join public.svc_categories main on main.id = coalesce(sub.parent_id, sub.id)
     where s.is_active and sub.is_active and not sub.is_hidden
       and (p_main is null or main.id = p_main or main.parent_id = p_main)
       and (p_sub is null or sub.id = p_sub or sub.parent_id = p_sub)
  ), hit as (
    select * from svc
     where p_q is null or btrim(p_q) = ''
        or name_ar ilike '%' || btrim(p_q) || '%'
        or slug ilike '%' || btrim(p_q) || '%'
        or sub_name ilike '%' || btrim(p_q) || '%'
        or main_name ilike '%' || btrim(p_q) || '%'
     order by (name_ar ilike btrim(p_q) || '%') desc, length(name_ar), name_ar
     limit greatest(1, least(100, p_limit))
  )
  select jsonb_build_object(
    'services', coalesce((select jsonb_agg(jsonb_build_object(
        'id', h.id, 'slug', h.slug, 'name', h.name_ar, 'needs_license', h.needs_license,
        'main', jsonb_build_object('id', h.main_id, 'name', h.main_name),
        'sub', jsonb_build_object('id', h.sub_id, 'name', h.sub_name),
        'availability', h.av) order by h.main_name, h.sub_name, h.name_ar) from hit h), '[]'::jsonb),
    'categories', coalesce((
       select jsonb_agg(jsonb_build_object('id', c.id, 'slug', c.slug, 'name', c.name_ar, 'level', c.level,
                                           'parent', p.name_ar) order by c.level, c.sort)
         from public.svc_categories c left join public.svc_categories p on p.id = c.parent_id
        where c.is_active and not c.is_hidden
          and p_q is not null and btrim(p_q) <> ''
          and c.name_ar ilike '%' || btrim(p_q) || '%'
        limit 10), '[]'::jsonb));
$function$;

CREATE OR REPLACE FUNCTION public.svc_send_message(p_order uuid, p_body text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); pid uuid := public.svc_my_provider_id(); o public.svc_orders;
        m public.svc_messages; r text;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id = uid then r := 'resident';
  elsif pid is not null and o.provider_id = pid then r := 'provider';
  elsif public.svc_is_admin() then r := 'admin';
  else raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if coalesce(trim(p_body),'') = '' then raise exception 'اكتب رسالة' using errcode = 'P0001'; end if;
  insert into public.svc_messages(order_id, sender_id, sender_role, body)
  values (o.id, uid, r, trim(p_body)) returning * into m;
  return to_jsonb(m);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_service_availability(p_service uuid, p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_services; c public.svc_categories; v public.svc_villages;
        provs int := 0; elsewhere int := 0; unverified int := 0; st text; note text;
        hide_test boolean := coalesce((select hide_test_data from public.svc_settings where id = 1), false);
        others jsonb;
begin
  select * into s from public.svc_services where id = p_service;
  if s.id is null then
    return jsonb_build_object('service_id', p_service, 'state', 'disabled',
      'message', 'الخدمة مش موجودة', 'providers_count', 0, 'can_request_notify', false);
  end if;
  select * into c from public.svc_categories where id = s.category_id;
  if p_village is not null then select * into v from public.svc_villages where id = p_village; end if;

  select count(*) into provs from public.svc_provider_services ps
    join public.svc_providers p on p.id = ps.provider_id
   where ps.service_id = s.id and ps.is_active and p.verification_status = 'approved'
     and (p_village is null or exists (select 1 from public.svc_provider_areas pa
                                        where pa.provider_id = p.id and pa.village_id = p_village))
     and (not hide_test or p.is_test = false);

  select count(*) into unverified from public.svc_provider_services ps
    join public.svc_providers p on p.id = ps.provider_id
   where ps.service_id = s.id and ps.is_active and p.verification_status <> 'approved'
     and (p_village is null or exists (select 1 from public.svc_provider_areas pa
                                        where pa.provider_id = p.id and pa.village_id = p_village))
     and (not hide_test or p.is_test = false);

  select count(*) into elsewhere from public.svc_provider_services ps
    join public.svc_providers p on p.id = ps.provider_id
   where ps.service_id = s.id and ps.is_active and p.verification_status = 'approved'
     and (not hide_test or p.is_test = false)
     and (p_village is null or not exists (select 1 from public.svc_provider_areas pa
                                            where pa.provider_id = p.id and pa.village_id = p_village));

  select coalesce(jsonb_agg(jsonb_build_object('id', vv.id, 'name', vv.name_ar) order by vv.name_ar), '[]'::jsonb)
    into others
    from public.svc_villages vv
   where vv.is_active and vv.id <> coalesce(p_village, '00000000-0000-0000-0000-000000000000'::uuid)
     and exists (select 1 from public.svc_provider_services ps
                   join public.svc_providers p on p.id = ps.provider_id
                   join public.svc_provider_areas pa on pa.provider_id = p.id
                  where ps.service_id = s.id and ps.is_active and p.verification_status = 'approved'
                    and pa.village_id = vv.id)
   limit 5;

  if not s.is_active or c.id is null or not c.is_active or c.is_hidden or c.status <> 'active' then
    return jsonb_build_object('service_id', s.id, 'state', 'disabled',
      'message', 'الخدمة مش مفعّلة حاليًا', 'providers_count', 0, 'can_request_notify', false);
  end if;

  select sa.state, sa.note into st, note from public.svc_service_areas sa
   where sa.service_id = s.id and sa.village_id = p_village;
  if st is not null and st <> 'available' then
    return jsonb_build_object('service_id', s.id, 'state', st,
      'message', coalesce(note, case st
        when 'coming_soon' then 'الخدمة جاية قريب في منطقتك'
        when 'disabled' then 'الخدمة مش مفعّلة حاليًا'
        when 'needs_verified_provider' then 'الخدمة محتاجة مقدّم خدمة موثّق'
        when 'other_areas_only' then 'الخدمة متاحة في مناطق تانية بس'
        else 'مفيش مقدّم خدمة متاح حاليًا' end),
      'providers_count', provs, 'can_request_notify', true);
  end if;

  if v.id is not null and not v.is_open then
    return jsonb_build_object('service_id', s.id, 'state', 'coming_soon',
      'message', 'المنطقة دي لسه مش مفتوحة للطلبات', 'providers_count', provs, 'can_request_notify', true);
  end if;

  if provs > 0 then
    return jsonb_build_object('service_id', s.id, 'state', 'available',
      'message', 'متاحة في منطقتك', 'providers_count', provs, 'can_request_notify', false);
  end if;

  if elsewhere > 0 then
    return jsonb_build_object('service_id', s.id, 'state', 'other_areas_only',
      'message', 'مفيش مقدّم خدمة في منطقتك، بس فيه في مناطق تانية',
      'providers_count', 0, 'other_areas', others, 'can_request_notify', true);
  end if;

  if unverified > 0 then
    return jsonb_build_object('service_id', s.id, 'state', 'needs_verified_provider',
      'message', 'فيه مقدّم خدمة لسه تحت التوثيق', 'providers_count', 0, 'can_request_notify', true);
  end if;

  return jsonb_build_object('service_id', s.id, 'state', 'no_provider',
    'message', 'مفيش مقدّم خدمة متاح حاليًا — نقدر نبلّغك أول ما يتوفر',
    'providers_count', 0, 'can_request_notify', true);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_service_path()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare path uuid[] := '{}'; p uuid; lvl int := 0;
begin
  p := new.category_id;
  while p is not null and lvl < 5 loop
    path := array_prepend(p, path);
    select parent_id into p from public.svc_categories where id = p;
    lvl := lvl + 1;
  end loop;
  new.category_id_path := path;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_service_stats(p_village uuid DEFAULT NULL::uuid)
 RETURNS TABLE(service_id uuid, providers_total integer, providers_area integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select s.id,
         count(distinct p.id)::int as providers_total,
         count(distinct p.id) filter (
           where p_village is null
              or exists (select 1 from public.svc_provider_areas pa
                          where pa.provider_id = p.id and pa.village_id = p_village)
         )::int as providers_area
  from public.svc_services s
  left join public.svc_provider_services ps on ps.service_id = s.id and coalesce(ps.is_active, true)
  left join public.svc_providers p on p.id = ps.provider_id and p.verification_status = 'approved'
  group by s.id
$function$;

CREATE OR REPLACE FUNCTION public.svc_set_place(p_governorate uuid DEFAULT NULL::uuid, p_area uuid DEFAULT NULL::uuid, p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  update public.svc_profiles
     set governorate_id = coalesce(p_governorate, governorate_id),
         area_id = coalesce(p_area, area_id),
         village_id = coalesce(p_village, village_id), updated_at = now()
   where user_id = uid;
  return (select to_jsonb(x) from public.svc_profiles x where user_id = uid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_setting()
 RETURNS svc_settings
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select * from public.svc_settings where id = 1;
$function$;

CREATE OR REPLACE FUNCTION public.svc_sports_feed(p_limit integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  return jsonb_build_object(
    'matches', coalesce((select jsonb_agg(t) from (
      select m.id, m.home_score, m.away_score, m.played_at, m.status,
             h.name as home_team, aw.name as away_team, v.name_ar as village_name
        from svc_sports_matches m join svc_sports_teams h on h.id = m.home_team_id
        join svc_sports_teams aw on aw.id = m.away_team_id
        left join svc_villages v on v.id = m.village_id
       where (not coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false) or not m.is_test) order by m.played_at desc nulls last limit p_limit) t), '[]'::jsonb),
    'teams', coalesce((select jsonb_agg(t) from (
      select t.id, t.name, t.logo_url, v.name_ar as village_name from svc_sports_teams t
        left join svc_villages v on v.id = t.village_id where (not coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false) or not t.is_test) order by t.name limit 100) t), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_submit_quote(p_order uuid, p_price numeric, p_note text DEFAULT NULL::text, p_eta integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); o public.svc_orders; q public.svc_quotes;
begin
  if p_price < (select min_order_amount from public.svc_settings where id = 1) then
    raise exception 'أقل مبلغ للطلب % ج.', (select min_order_amount from public.svc_settings where id = 1) using errcode = 'P0001';
  end if;
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  if p_price is null or p_price <= 0 then raise exception 'اكتب سعر صحيح' using errcode = 'P0001'; end if;
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.status not in ('sent','quoted') then raise exception 'الطلب مابقاش بياخد عروض' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.svc_order_targets t where t.order_id = o.id and t.provider_id = pid) then
    raise exception 'الطلب ده مش موجه لك' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.svc_quotes q2 where q2.order_id = o.id and q2.provider_id = pid
              and q2.status in ('sent','countered')) then
    raise exception 'عندك عرض قايم بالفعل. عدّله أو استنى.' using errcode = 'P0001';
  end if;
  insert into public.svc_quotes(order_id, provider_id, price, note, eta_minutes, expires_at)
  values (o.id, pid, p_price, p_note, p_eta, now() + interval '24 hours') returning * into q;
  update public.svc_order_targets set status = 'quoted', responded_at = now()
   where order_id = o.id and provider_id = pid;
  update public.svc_orders set status = 'quoted', updated_at = now() where id = o.id and status = 'sent';
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (o.id, q.id, 'provider', auth.uid(), 'offer', p_price, p_note);
  perform public.svc_notify(o.resident_id, 'order', 'وصلك عرض سعر',
    'عرض بـ ' || p_price || ' ج على الطلب ' || o.code, o.id);
  return to_jsonb(q);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_submit_review(p_order uuid, p_stars integer, p_tags text[] DEFAULT '{}'::text[], p_comment text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; r public.svc_reviews; jid uuid;
begin
  select * into o from public.svc_orders where id = p_order;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status <> 'completed' then raise exception 'التقييم بعد إتمام الطلب بس' using errcode = 'P0001'; end if;
  if p_stars is null or p_stars < 1 or p_stars > 5 then raise exception 'النجوم من 1 لـ5' using errcode = 'P0001'; end if;
  if exists (select 1 from public.svc_reviews where order_id = o.id) then
    raise exception 'قيّمت الطلب ده قبل كده' using errcode = 'P0001';
  end if;
  select id into jid from public.svc_jobs where order_id = o.id;
  insert into public.svc_reviews(order_id, job_id, resident_id, provider_id, stars, tags, comment, is_test)
  values (o.id, jid, uid, o.provider_id, p_stars, coalesce(p_tags,'{}'), p_comment, o.is_test) returning * into r;
  if p_stars = 5 then perform public.svc_discipline(o.provider_id, 'five_star', 1, o.id, 'تقييم 5 نجوم'); end if;
  return to_jsonb(r);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_touch()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  new.updated_at = now();
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_update_order_draft(p_order uuid, p_description text DEFAULT NULL::text, p_address text DEFAULT NULL::text, p_lat numeric DEFAULT NULL::numeric, p_lng numeric DEFAULT NULL::numeric, p_scheduled timestamp with time zone DEFAULT NULL::timestamp with time zone, p_targets uuid[] DEFAULT NULL::uuid[], p_estimate numeric DEFAULT NULL::numeric, p_mode text DEFAULT NULL::text, p_photos jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); o public.svc_orders; s public.svc_settings; tgt uuid; tgts uuid[]; n int;
begin
  select * into o from public.svc_orders where id = p_order for update;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;
  if o.resident_id <> uid then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if o.status <> 'draft' then raise exception 'التعديل ده للمسودات بس (الطلب %)', o.status using errcode = 'P0001'; end if;
  s := public.svc_setting();
  if p_estimate is not null and p_estimate < s.min_order_amount then
    raise exception 'أقل مبلغ للطلب % ج.', s.min_order_amount using errcode = 'P0001';
  end if;
  if p_mode is not null and p_mode not in ('direct','quotes') then raise exception 'نوع الطلب غير معروف' using errcode = 'P0001'; end if;
  tgts := coalesce(o.draft_targets, '{}');
  if p_targets is not null then
    tgts := '{}';
    foreach tgt in array p_targets loop
      if exists (select 1 from public.svc_providers p where p.id = tgt and p.verification_status = 'approved') then
        tgts := tgts || tgt;
      end if;
    end loop;
  end if;
  n := coalesce(array_length(tgts, 1), 0);
  if coalesce(p_mode, o.mode) = 'direct' and n > 1 then
    raise exception 'الطلب المباشر مزّود واحد بس' using errcode = 'P0001';
  end if;
  if n > s.max_quote_targets then
    raise exception 'أقصى عدد مزّودين للعرض %', s.max_quote_targets using errcode = 'P0001';
  end if;
  update public.svc_orders set
    description = coalesce(p_description, description),
    address_text = coalesce(p_address, address_text),
    lat = coalesce(p_lat, lat),
    lng = coalesce(p_lng, lng),
    scheduled_at = coalesce(p_scheduled, scheduled_at),
    estimate_max = coalesce(p_estimate, estimate_max),
    mode = coalesce(p_mode, mode),
    photos = coalesce(p_photos, photos),
    draft_targets = tgts,
    updated_at = now()
  where id = o.id;
  return (select to_jsonb(x) from public.svc_orders x where id = o.id);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_watch_service(p_service uuid, p_village uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); has boolean;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select exists(select 1 from public.svc_service_watch w where w.user_id = uid and w.service_id = p_service) into has;
  if has then
    delete from public.svc_service_watch w where w.user_id = uid and w.service_id = p_service;
    return false;
  end if;
  insert into public.svc_service_watch(user_id, service_id, village_id)
  values (uid, p_service, p_village) on conflict (user_id, service_id) do nothing;
  return true;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_withdraw_quote(p_quote uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id(); q public.svc_quotes; o public.svc_orders;
begin
  if pid is null then raise exception 'مالكش ملف مزّود' using errcode = 'P0001'; end if;
  select * into q from public.svc_quotes where id = p_quote for update;
  if q.id is null then raise exception 'العرض مش موجود' using errcode = 'P0001'; end if;
  if q.provider_id <> pid then raise exception 'العرض ده مش بتاعك' using errcode = 'P0001'; end if;
  if q.status not in ('sent','countered') then
    raise exception 'مش ممكن تسحب عرض حالته %', q.status using errcode = 'P0001';
  end if;
  select * into o from public.svc_orders where id = q.order_id;
  if o.status not in ('sent','quoted') then
    raise exception 'مش ممكن تسحب عرض بعد ما الطلب اتحدد' using errcode = 'P0001';
  end if;
  update public.svc_quotes set status = 'withdrawn', updated_at = now() where id = q.id;
  insert into public.svc_quote_events(order_id, quote_id, actor, actor_id, kind, price, body)
  values (q.order_id, q.id, 'provider', auth.uid(), 'withdrawn', q.price, 'المزوّد سحب العرض');
  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind)
  values (q.order_id, auth.uid(), 'provider', 'المزوّد سحب عرضه (' || q.price || ' ج).', 'system');
  perform public.svc_notify(o.resident_id, 'order', 'عرض اتسحب',
    'مزوّد سحب عرضه على الطلب ' || o.code || '.', q.order_id);
  return jsonb_build_object('ok', true, 'quote_id', q.id, 'status', 'withdrawn');
end $function$;

CREATE OR REPLACE FUNCTION public.svc_norm_ar(p text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select nullif(btrim(regexp_replace(
    translate(coalesce(p,''), 'أإآٱىئؤةًٌٍَُِّْٰـ', 'ااااييوه'),
    '\s+', ' ', 'g')), '');
$function$;

CREATE INDEX IF NOT EXISTS svc_areas_gov_idx ON public.svc_areas USING btree (governorate_id);

CREATE INDEX IF NOT EXISTS svc_areas_parent_area_id_idx ON public.svc_areas USING btree (parent_area_id);

CREATE INDEX IF NOT EXISTS svc_audit_created_idx ON public.svc_audit USING btree (created_at DESC);

CREATE INDEX IF NOT EXISTS svc_categories_parent_idx ON public.svc_categories USING btree (parent_id);

CREATE INDEX IF NOT EXISTS svc_category_fields_category_id_idx ON public.svc_category_fields USING btree (category_id);

CREATE UNIQUE INDEX IF NOT EXISTS svc_category_fields_code_uq ON public.svc_category_fields USING btree (COALESCE(service_id, category_id), code);

CREATE INDEX IF NOT EXISTS svc_category_fields_service_id_idx ON public.svc_category_fields USING btree (service_id);

CREATE UNIQUE INDEX IF NOT EXISTS svc_category_fields_uq ON public.svc_category_fields USING btree (COALESCE(category_id, '00000000-0000-0000-0000-000000000000'::uuid), COALESCE(service_id, '00000000-0000-0000-0000-000000000000'::uuid), code);

CREATE INDEX IF NOT EXISTS svc_collections_provider_id_status_idx ON public.svc_collections USING btree (provider_id, status);

CREATE INDEX IF NOT EXISTS svc_collections_status_idx ON public.svc_collections USING btree (status, submitted_at DESC);

CREATE UNIQUE INDEX IF NOT EXISTS svc_collections_pending_uq ON public.svc_collections USING btree (job_id) WHERE (status = 'pending'::text);

CREATE INDEX IF NOT EXISTS svc_collections_order_idx ON public.svc_collections USING btree (order_id);

CREATE INDEX IF NOT EXISTS svc_commissions_provider_idx ON public.svc_commissions USING btree (provider_id, status);

CREATE INDEX IF NOT EXISTS svc_commissions_status_idx ON public.svc_commissions USING btree (status, created_at DESC);

CREATE INDEX IF NOT EXISTS svc_conversations_resident_idx ON public.svc_conversations USING btree (resident_id, last_message_at DESC);

CREATE INDEX IF NOT EXISTS svc_discipline_provider_idx ON public.svc_discipline_events USING btree (provider_id, created_at DESC);

CREATE INDEX IF NOT EXISTS svc_disputes_job_id_idx ON public.svc_disputes USING btree (job_id);

CREATE INDEX IF NOT EXISTS svc_disputes_status_idx ON public.svc_disputes USING btree (status, created_at);

CREATE INDEX IF NOT EXISTS svc_disputes_order_idx ON public.svc_disputes USING btree (order_id);

CREATE INDEX IF NOT EXISTS svc_fair_prices_area_id_idx ON public.svc_fair_prices USING btree (area_id);

CREATE INDEX IF NOT EXISTS svc_job_agreements_quote_id_idx ON public.svc_job_agreements USING btree (quote_id);

CREATE INDEX IF NOT EXISTS svc_job_agreements_provider_id_idx ON public.svc_job_agreements USING btree (provider_id);

CREATE INDEX IF NOT EXISTS svc_job_events_job_idx ON public.svc_job_events USING btree (job_id, created_at);

CREATE INDEX IF NOT EXISTS svc_job_listings_area_id_idx ON public.svc_job_listings USING btree (area_id);

CREATE INDEX IF NOT EXISTS svc_job_listings_feed_idx ON public.svc_job_listings USING btree (status, work_date);

CREATE INDEX IF NOT EXISTS svc_job_listings_governorate_id_idx ON public.svc_job_listings USING btree (governorate_id);

CREATE INDEX IF NOT EXISTS svc_jobs_service_id_idx ON public.svc_jobs USING btree (service_id);

CREATE INDEX IF NOT EXISTS svc_jobs_provider_idx ON public.svc_jobs USING btree (provider_id, status);

CREATE INDEX IF NOT EXISTS svc_jobs_status_idx ON public.svc_jobs USING btree (status, created_at DESC);

CREATE INDEX IF NOT EXISTS svc_jobs_resident_idx ON public.svc_jobs USING btree (resident_id, status);

CREATE INDEX IF NOT EXISTS svc_local_posts_governorate_id_idx ON public.svc_local_posts USING btree (governorate_id);

CREATE INDEX IF NOT EXISTS svc_local_posts_area_id_idx ON public.svc_local_posts USING btree (area_id);

CREATE INDEX IF NOT EXISTS svc_local_posts_feed_idx ON public.svc_local_posts USING btree (status, publish_at DESC);

CREATE INDEX IF NOT EXISTS svc_local_posts_place_idx ON public.svc_local_posts USING btree (village_id, area_id, governorate_id);

CREATE INDEX IF NOT EXISTS svc_messages_conv_idx ON public.svc_messages USING btree (conversation_id, created_at);

CREATE INDEX IF NOT EXISTS svc_messages_order_idx ON public.svc_messages USING btree (order_id, created_at);

CREATE INDEX IF NOT EXISTS svc_notifications_user_idx ON public.svc_notifications USING btree (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS svc_offers_active_idx ON public.svc_offers USING btree (is_active, ends_at DESC);

CREATE INDEX IF NOT EXISTS svc_offers_provider_idx ON public.svc_offers USING btree (provider_id);

CREATE INDEX IF NOT EXISTS svc_offers_provider_id_idx ON public.svc_offers USING btree (provider_id);

CREATE INDEX IF NOT EXISTS svc_order_media_order_idx ON public.svc_order_media USING btree (order_id, created_at);

CREATE INDEX IF NOT EXISTS svc_order_targets_provider_idx ON public.svc_order_targets USING btree (provider_id, status);

CREATE INDEX IF NOT EXISTS svc_orders_provider_idx ON public.svc_orders USING btree (provider_id, created_at DESC);

CREATE INDEX IF NOT EXISTS svc_orders_service_id_idx ON public.svc_orders USING btree (service_id);

CREATE INDEX IF NOT EXISTS svc_orders_status_category_id_created_at_idx ON public.svc_orders USING btree (status, category_id, created_at);

CREATE INDEX IF NOT EXISTS svc_orders_resident_idx ON public.svc_orders USING btree (resident_id, created_at DESC);

CREATE INDEX IF NOT EXISTS svc_orders_village_id_created_at_idx ON public.svc_orders USING btree (village_id, created_at);

CREATE INDEX IF NOT EXISTS svc_orders_status_idx ON public.svc_orders USING btree (status);

CREATE INDEX IF NOT EXISTS svc_payout_items_commission_id_idx ON public.svc_payout_items USING btree (commission_id);

CREATE INDEX IF NOT EXISTS svc_payouts_provider_id_idx ON public.svc_payouts USING btree (provider_id);

CREATE INDEX IF NOT EXISTS svc_post_comments_post_id_idx ON public.svc_post_comments USING btree (post_id);

CREATE INDEX IF NOT EXISTS svc_profiles_governorate_id_idx ON public.svc_profiles USING btree (governorate_id);

CREATE INDEX IF NOT EXISTS svc_profiles_area_id_idx ON public.svc_profiles USING btree (area_id);

CREATE INDEX IF NOT EXISTS svc_profiles_phone_idx ON public.svc_profiles USING btree (phone);

CREATE INDEX IF NOT EXISTS svc_provider_categories_category_id_idx ON public.svc_provider_categories USING btree (category_id);

CREATE INDEX IF NOT EXISTS svc_provider_docs_idx ON public.svc_provider_docs USING btree (provider_id);

CREATE INDEX IF NOT EXISTS svc_provider_portfolio_provider_id_idx ON public.svc_provider_portfolio USING btree (provider_id);

CREATE INDEX IF NOT EXISTS svc_providers_cat_idx ON public.svc_providers USING btree (category_id, verification_status);

CREATE INDEX IF NOT EXISTS svc_providers_area_id_idx ON public.svc_providers USING btree (area_id);

CREATE INDEX IF NOT EXISTS svc_providers_village_idx ON public.svc_providers USING btree (village_id);

CREATE INDEX IF NOT EXISTS svc_providers_governorate_id_idx ON public.svc_providers USING btree (governorate_id);

CREATE INDEX IF NOT EXISTS svc_quote_events_order_idx ON public.svc_quote_events USING btree (order_id, created_at);

CREATE INDEX IF NOT EXISTS svc_quotes_order_idx ON public.svc_quotes USING btree (order_id);

CREATE UNIQUE INDEX IF NOT EXISTS svc_quotes_one_accepted ON public.svc_quotes USING btree (order_id) WHERE (status = 'accepted'::text);

CREATE INDEX IF NOT EXISTS svc_quotes_provider_id_created_at_idx ON public.svc_quotes USING btree (provider_id, created_at);

CREATE UNIQUE INDEX IF NOT EXISTS svc_quotes_order_provider_uq ON public.svc_quotes USING btree (order_id, provider_id);

CREATE UNIQUE INDEX IF NOT EXISTS svc_receipts_order_uq ON public.svc_receipts USING btree (order_id);

CREATE INDEX IF NOT EXISTS svc_receipts_collection_id_idx ON public.svc_receipts USING btree (collection_id);

CREATE INDEX IF NOT EXISTS svc_receipts_job_id_idx ON public.svc_receipts USING btree (job_id);

CREATE INDEX IF NOT EXISTS svc_receipts_provider_idx ON public.svc_receipts USING btree (provider_id, issued_at DESC);

CREATE INDEX IF NOT EXISTS svc_receipts_resident_idx ON public.svc_receipts USING btree (resident_id, issued_at DESC);

CREATE INDEX IF NOT EXISTS svc_referrals_referrer_idx ON public.svc_referrals USING btree (referrer_id);

CREATE INDEX IF NOT EXISTS svc_refunds_dispute_id_idx ON public.svc_refunds USING btree (dispute_id);

CREATE INDEX IF NOT EXISTS svc_refunds_job_id_idx ON public.svc_refunds USING btree (job_id);

CREATE INDEX IF NOT EXISTS svc_refunds_status_idx ON public.svc_refunds USING btree (status);

CREATE INDEX IF NOT EXISTS svc_refunds_order_idx ON public.svc_refunds USING btree (order_id);

CREATE INDEX IF NOT EXISTS svc_reports_status_idx ON public.svc_reports USING btree (status, created_at DESC);

CREATE UNIQUE INDEX IF NOT EXISTS svc_reviews_job_uq ON public.svc_reviews USING btree (job_id) WHERE (job_id IS NOT NULL);

CREATE INDEX IF NOT EXISTS svc_reviews_provider_idx ON public.svc_reviews USING btree (provider_id, created_at DESC);

CREATE UNIQUE INDEX IF NOT EXISTS svc_reviews_order_uq ON public.svc_reviews USING btree (order_id);

CREATE INDEX IF NOT EXISTS svc_services_cat_idx ON public.svc_services USING btree (category_id);

CREATE INDEX IF NOT EXISTS svc_services_category_idx ON public.svc_services USING btree (category_id);

CREATE INDEX IF NOT EXISTS svc_services_name_norm_trgm ON public.svc_services USING gin (svc_norm_ar(name_ar) gin_trgm_ops);

CREATE INDEX IF NOT EXISTS svc_sports_matches_played_idx ON public.svc_sports_matches USING btree (played_at DESC);

CREATE INDEX IF NOT EXISTS svc_transactions_job_idx ON public.svc_transactions USING btree (job_id);

CREATE INDEX IF NOT EXISTS svc_transactions_kind_idx ON public.svc_transactions USING btree (kind, created_at DESC);

CREATE INDEX IF NOT EXISTS svc_transactions_order_idx ON public.svc_transactions USING btree (order_id);

CREATE INDEX IF NOT EXISTS svc_transactions_provider_id_created_at_idx ON public.svc_transactions USING btree (provider_id, created_at);

CREATE INDEX IF NOT EXISTS svc_villages_area_idx ON public.svc_villages USING btree (area_id);

CREATE INDEX IF NOT EXISTS svc_villages_parent_village_id_idx ON public.svc_villages USING btree (parent_village_id);

create or replace view public.svc_public_providers as
 SELECT p.id,
    p.display_name,
    p.headline,
    p.bio,
    p.years_experience,
    p.category_id,
    c.slug AS category_slug,
    c.name_ar AS category_name,
    p.village_id,
    v.name_ar AS village_name,
    a.name_ar AS area_name,
    g.name_ar AS governorate_name,
    p.rating_avg,
    p.rating_count,
    p.completed_orders,
    p.discipline_points,
    p.travel_fee,
    p.is_available,
    p.is_featured,
    p.avatar_url,
    p.is_test,
        CASE
            WHEN (p.discipline_points >= 90) THEN 'committed'::text
            WHEN (p.discipline_points >= 70) THEN 'normal'::text
            WHEN (p.discipline_points >= 50) THEN 'warning'::text
            ELSE 'suspended'::text
        END AS badge
   FROM ((((svc_providers p
     LEFT JOIN svc_categories c ON ((c.id = p.category_id)))
     LEFT JOIN svc_villages v ON ((v.id = p.village_id)))
     LEFT JOIN svc_areas a ON ((a.id = v.area_id)))
     LEFT JOIN svc_governorates g ON ((g.id = a.governorate_id)))
  WHERE ((p.verification_status = 'approved'::text) AND (NOT (p.is_test AND COALESCE(( SELECT s.hide_test_data
           FROM svc_settings s
          WHERE (s.id = 1)), false))));

create or replace view public.svc_public_reviews as
 SELECT r.id,
    r.provider_id,
    r.stars,
    r.tags,
    r.comment,
    r.provider_reply,
    r.replied_at,
    r.created_at,
    "left"(COALESCE(pr.full_name, 'مستخدم'::text), 12) AS resident_name
   FROM ((svc_reviews r
     LEFT JOIN svc_profiles pr ON ((pr.user_id = r.resident_id)))
     LEFT JOIN svc_providers p ON ((p.id = r.provider_id)))
  WHERE ((NOT r.is_hidden) AND (p.verification_status = 'approved'::text) AND (NOT (r.is_test AND COALESCE(( SELECT s.hide_test_data
           FROM svc_settings s
          WHERE (s.id = 1)), false))));

create or replace view public.svc_public_settings as
 SELECT provider_response_min,
    max_quote_targets,
    max_counters,
    support_phone
   FROM svc_settings
  WHERE (id = 1);

create policy svc_admins_read on public.svc_admins for select to authenticated using (((user_id = auth.uid()) OR svc_is_admin()));

create policy svc_areas_read on public.svc_areas for select to anon,authenticated using (true);

create policy svc_audit_admin on public.svc_audit for select to authenticated using (svc_is_admin());

create policy svc_categories_read on public.svc_categories for select to anon,authenticated using (true);

create policy svc_catfields_read on public.svc_category_fields for select to public using ((is_active OR svc_is_admin()));

create policy svc_collections_read on public.svc_collections for select to authenticated using ((svc_is_admin() OR (submitted_by = auth.uid()) OR (EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_collections.provider_id) AND (p.user_id = auth.uid()))))));

create policy svc_commission_adj_read on public.svc_commission_adjustments for select to authenticated using ((svc_is_admin() OR (EXISTS ( SELECT 1
   FROM (svc_commissions c
     JOIN svc_providers p ON ((p.id = c.provider_id)))
  WHERE ((c.id = svc_commission_adjustments.commission_id) AND (p.user_id = auth.uid()))))));

create policy svc_commissions_read on public.svc_commissions for select to authenticated using ((svc_is_admin() OR (EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_commissions.provider_id) AND (p.user_id = auth.uid()))))));

create policy svc_conv_read on public.svc_conversations for select to authenticated using (((resident_id = auth.uid()) OR (EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_conversations.provider_id) AND (p.user_id = auth.uid())))) OR svc_is_admin()));

create policy svc_tokens_read on public.svc_device_tokens for select to authenticated using ((user_id = auth.uid()));

create policy svc_discipline_read on public.svc_discipline_events for select to authenticated using ((svc_is_admin() OR (EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_discipline_events.provider_id) AND (p.user_id = auth.uid()))))));

create policy svc_disputes_read on public.svc_disputes for select to authenticated using (svc_order_visible(order_id));

create policy svc_fair_prices_read on public.svc_fair_prices for select to anon,authenticated using (true);

create policy svc_favorites_own on public.svc_favorites to authenticated using ((resident_id = auth.uid())) with check ((resident_id = auth.uid()));

create policy svc_governorates_read on public.svc_governorates for select to anon,authenticated using (true);

create policy svc_agreements_read on public.svc_job_agreements for select to authenticated using (((resident_id = auth.uid()) OR (EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_job_agreements.provider_id) AND (p.user_id = auth.uid())))) OR svc_is_admin()));

create policy svc_job_events_read on public.svc_job_events for select to authenticated using (svc_job_visible(job_id));

create policy svc_job_listings_read on public.svc_job_listings for select to public using ((svc_is_admin() OR ((status = 'published'::text) AND (NOT is_test))));

create policy svc_jobs_read on public.svc_jobs for select to authenticated using (svc_job_visible(id));

create policy svc_local_posts_read on public.svc_local_posts for select to public using ((svc_is_admin() OR ((status = 'published'::text) AND (COALESCE(publish_at, created_at) <= now()) AND ((expires_at IS NULL) OR (expires_at > now())) AND (NOT is_test))));

create policy svc_reads_read on public.svc_message_reads for select to authenticated using ((user_id = auth.uid()));

create policy svc_messages_read on public.svc_messages for select to authenticated using (svc_order_visible(order_id));

create policy svc_nprefs_read on public.svc_notification_prefs for select to authenticated using ((user_id = auth.uid()));

create policy svc_notifications_read on public.svc_notifications for select to authenticated using ((user_id = auth.uid()));

create policy svc_offers_read on public.svc_offers for select to anon,authenticated using ((is_active AND ((ends_at IS NULL) OR (ends_at > now()))));

create policy svc_order_media_read on public.svc_order_media for select to authenticated using (svc_order_visible(order_id));

create policy svc_order_targets_read on public.svc_order_targets for select to authenticated using (svc_order_visible(order_id));

create policy svc_orders_read on public.svc_orders for select to authenticated using (((resident_id = auth.uid()) OR svc_is_admin() OR (EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_orders.provider_id) AND (p.user_id = auth.uid())))) OR (EXISTS ( SELECT 1
   FROM (svc_order_targets t
     JOIN svc_providers p2 ON ((p2.id = t.provider_id)))
  WHERE ((t.order_id = svc_orders.id) AND (p2.user_id = auth.uid()))))));

create policy svc_payout_items_read on public.svc_payout_items for select to authenticated using ((svc_is_admin() OR (EXISTS ( SELECT 1
   FROM (svc_payouts po
     JOIN svc_providers p ON ((p.id = po.provider_id)))
  WHERE ((po.id = svc_payout_items.payout_id) AND (p.user_id = auth.uid()))))));

create policy svc_payouts_read on public.svc_payouts for select to authenticated using ((svc_is_admin() OR (EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_payouts.provider_id) AND (p.user_id = auth.uid()))))));

create policy svc_perms_read on public.svc_permissions for select to authenticated using (true);

create policy svc_comments_read on public.svc_post_comments for select to public using (((status = 'visible'::text) OR (user_id = auth.uid()) OR svc_is_admin()));

create policy svc_profiles_read on public.svc_profiles for select to authenticated using (((user_id = auth.uid()) OR svc_is_admin()));

create policy svc_provider_areas_read on public.svc_provider_areas for select to authenticated using ((EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_provider_areas.provider_id) AND ((p.user_id = auth.uid()) OR svc_is_admin())))));

create policy svc_provcat_read on public.svc_provider_categories for select to public using (true);

create policy svc_provider_docs_read on public.svc_provider_docs for select to authenticated using ((EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_provider_docs.provider_id) AND ((p.user_id = auth.uid()) OR svc_is_admin())))));

create policy svc_provider_hours_read on public.svc_provider_hours for select to authenticated using ((EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_provider_hours.provider_id) AND ((p.user_id = auth.uid()) OR svc_is_admin())))));

create policy svc_portfolio_read on public.svc_provider_portfolio for select to public using (true);

create policy svc_provider_services_read on public.svc_provider_services for select to authenticated using ((EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_provider_services.provider_id) AND ((p.user_id = auth.uid()) OR svc_is_admin())))));

create policy svc_provider_specializations_read on public.svc_provider_specializations for select to public using (true);

create policy svc_provider_timeoff_read on public.svc_provider_timeoff for select to authenticated using ((EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_provider_timeoff.provider_id) AND ((p.user_id = auth.uid()) OR svc_is_admin())))));

create policy svc_providers_read on public.svc_providers for select to authenticated using (((user_id = auth.uid()) OR svc_is_admin()));

create policy svc_quote_events_read on public.svc_quote_events for select to authenticated using (svc_order_visible(order_id));

create policy svc_quotes_read on public.svc_quotes for select to authenticated using (svc_order_visible(order_id));

create policy svc_receipts_read on public.svc_receipts for select to authenticated using (((resident_id = auth.uid()) OR (provider_id = svc_my_provider_id()) OR svc_is_admin()));

create policy svc_refunds_read on public.svc_refunds for select to authenticated using ((svc_is_admin() OR (requested_by = auth.uid()) OR (EXISTS ( SELECT 1
   FROM svc_orders o
  WHERE ((o.id = svc_refunds.order_id) AND (o.resident_id = auth.uid()))))));

create policy svc_reports_read on public.svc_reports for select to authenticated using (((reporter_id = auth.uid()) OR svc_is_admin()));

create policy svc_reviews_read on public.svc_reviews for select to authenticated using (((resident_id = auth.uid()) OR svc_is_admin() OR (EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_reviews.provider_id) AND (p.user_id = auth.uid()))))));

create policy svc_roleperms_read on public.svc_role_permissions for select to authenticated using (true);

create policy svc_roles_read on public.svc_roles for select to authenticated using (true);

create policy svc_service_areas_read on public.svc_service_areas for select to public using (true);

create policy svc_service_requirements_read on public.svc_service_requirements for select to public using (true);

create policy svc_service_watch_own on public.svc_service_watch to authenticated using ((user_id = auth.uid())) with check ((user_id = auth.uid()));

create policy svc_services_read on public.svc_services for select to anon,authenticated using (true);

create policy svc_settings_admin on public.svc_settings for select to authenticated using (svc_is_admin());

create policy svc_specializations_read on public.svc_specializations for select to public using (true);

create policy svc_matches_read on public.svc_sports_matches for select to public using (((NOT is_test) OR svc_is_admin()));

create policy svc_teams_read on public.svc_sports_teams for select to public using (((NOT is_test) OR svc_is_admin()));

create policy svc_transactions_read on public.svc_transactions for select to authenticated using ((svc_is_admin() OR (user_id = auth.uid()) OR (EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_transactions.provider_id) AND (p.user_id = auth.uid()))))));

create policy svc_user_roles_read on public.svc_user_roles for select to authenticated using (((user_id = auth.uid()) OR svc_is_admin()));

create policy svc_villages_read on public.svc_villages for select to anon,authenticated using (true);

alter table public.svc_admins enable row level security;

alter table public.svc_areas enable row level security;

alter table public.svc_audit enable row level security;

alter table public.svc_categories enable row level security;

alter table public.svc_category_fields enable row level security;

alter table public.svc_collections enable row level security;

alter table public.svc_commission_adjustments enable row level security;

alter table public.svc_commissions enable row level security;

alter table public.svc_conversations enable row level security;

alter table public.svc_device_tokens enable row level security;

alter table public.svc_discipline_events enable row level security;

alter table public.svc_disputes enable row level security;

alter table public.svc_fair_prices enable row level security;

alter table public.svc_favorites enable row level security;

alter table public.svc_governorates enable row level security;

alter table public.svc_job_agreements enable row level security;

alter table public.svc_job_events enable row level security;

alter table public.svc_job_listings enable row level security;

alter table public.svc_jobs enable row level security;

alter table public.svc_local_posts enable row level security;

alter table public.svc_message_reads enable row level security;

alter table public.svc_messages enable row level security;

alter table public.svc_notification_prefs enable row level security;

alter table public.svc_notifications enable row level security;

alter table public.svc_offers enable row level security;

alter table public.svc_order_media enable row level security;

alter table public.svc_order_targets enable row level security;

alter table public.svc_orders enable row level security;

alter table public.svc_payout_items enable row level security;

alter table public.svc_payouts enable row level security;

alter table public.svc_permissions enable row level security;

alter table public.svc_post_comments enable row level security;

alter table public.svc_profiles enable row level security;

alter table public.svc_provider_areas enable row level security;

alter table public.svc_provider_categories enable row level security;

alter table public.svc_provider_docs enable row level security;

alter table public.svc_provider_hours enable row level security;

alter table public.svc_provider_portfolio enable row level security;

alter table public.svc_provider_services enable row level security;

alter table public.svc_provider_specializations enable row level security;

alter table public.svc_provider_timeoff enable row level security;

alter table public.svc_providers enable row level security;

alter table public.svc_quote_events enable row level security;

alter table public.svc_quotes enable row level security;

alter table public.svc_receipts enable row level security;

alter table public.svc_referrals enable row level security;

alter table public.svc_refunds enable row level security;

alter table public.svc_reports enable row level security;

alter table public.svc_reviews enable row level security;

alter table public.svc_role_permissions enable row level security;

alter table public.svc_roles enable row level security;

alter table public.svc_service_areas enable row level security;

alter table public.svc_service_requirements enable row level security;

alter table public.svc_service_watch enable row level security;

alter table public.svc_services enable row level security;

alter table public.svc_settings enable row level security;

alter table public.svc_specializations enable row level security;

alter table public.svc_sports_matches enable row level security;

alter table public.svc_sports_teams enable row level security;

alter table public.svc_transactions enable row level security;

alter table public.svc_user_roles enable row level security;

alter table public.svc_villages enable row level security;

CREATE TRIGGER svc_audit_enrich_trg BEFORE INSERT ON public.svc_audit FOR EACH ROW EXECUTE FUNCTION svc_audit_enrich();

CREATE TRIGGER svc_audit_lock BEFORE DELETE OR UPDATE ON public.svc_audit FOR EACH ROW EXECUTE FUNCTION svc_audit_immutable();

CREATE TRIGGER svc_categories_guard BEFORE INSERT OR UPDATE OF parent_id ON public.svc_categories FOR EACH ROW EXECUTE FUNCTION svc_category_guard();

CREATE TRIGGER svc_commission_lock BEFORE UPDATE ON public.svc_commissions FOR EACH ROW EXECUTE FUNCTION svc_commission_immutable();

CREATE TRIGGER svc_jobs_touch BEFORE UPDATE ON public.svc_jobs FOR EACH ROW EXECUTE FUNCTION svc_jobs_touch();

CREATE TRIGGER svc_orders_test_flag BEFORE INSERT ON public.svc_orders FOR EACH ROW EXECUTE FUNCTION svc_orders_test_flag();

CREATE TRIGGER svc_orders_flow AFTER UPDATE OF status ON public.svc_orders FOR EACH ROW WHEN ((new.status IS DISTINCT FROM old.status)) EXECUTE FUNCTION svc_orders_flow_sync();

CREATE TRIGGER svc_orders_touch BEFORE UPDATE ON public.svc_orders FOR EACH ROW EXECUTE FUNCTION svc_touch();

CREATE TRIGGER svc_profiles_touch BEFORE UPDATE ON public.svc_profiles FOR EACH ROW EXECUTE FUNCTION svc_touch();

CREATE TRIGGER svc_providers_touch BEFORE UPDATE ON public.svc_providers FOR EACH ROW EXECUTE FUNCTION svc_touch();

CREATE TRIGGER svc_quotes_guard BEFORE UPDATE ON public.svc_quotes FOR EACH ROW EXECUTE FUNCTION svc_quote_guard();

CREATE TRIGGER svc_quotes_touch BEFORE UPDATE ON public.svc_quotes FOR EACH ROW EXECUTE FUNCTION svc_touch();

CREATE TRIGGER svc_receipt_lock BEFORE UPDATE ON public.svc_receipts FOR EACH ROW EXECUTE FUNCTION svc_receipt_immutable();

CREATE TRIGGER svc_reviews_agg AFTER INSERT OR DELETE OR UPDATE OF stars, is_hidden ON public.svc_reviews FOR EACH ROW EXECUTE FUNCTION svc_reviews_aggregate();

CREATE TRIGGER svc_services_path BEFORE INSERT OR UPDATE OF category_id ON public.svc_services FOR EACH ROW EXECUTE FUNCTION svc_service_path();

CREATE TRIGGER svc_transactions_immutable BEFORE DELETE OR UPDATE ON public.svc_transactions FOR EACH ROW EXECUTE FUNCTION svc_ledger_immutable();

grant select on public.svc_admins to authenticated;

grant maintain, references, trigger, truncate on public.svc_admins to service_role;

grant select on public.svc_areas to anon;

grant select on public.svc_areas to authenticated;

grant maintain, references, trigger, truncate on public.svc_areas to service_role;

grant select on public.svc_audit to authenticated;

grant maintain, references, trigger, truncate on public.svc_audit to service_role;

grant select on public.svc_categories to anon;

grant select on public.svc_categories to authenticated;

grant maintain, references, trigger, truncate on public.svc_categories to service_role;

grant maintain, references, select, trigger on public.svc_category_fields to anon;

grant maintain, references, select, trigger on public.svc_category_fields to authenticated;

grant maintain, references, trigger, truncate on public.svc_category_fields to service_role;

grant maintain, references, trigger on public.svc_collections to anon;

grant maintain, references, select, trigger on public.svc_collections to authenticated;

grant maintain, references, trigger, truncate on public.svc_collections to service_role;

grant maintain, references, trigger on public.svc_commission_adjustments to anon;

grant maintain, references, select, trigger on public.svc_commission_adjustments to authenticated;

grant maintain, references, trigger, truncate on public.svc_commission_adjustments to service_role;

grant maintain, references, trigger on public.svc_commissions to anon;

grant maintain, references, select, trigger on public.svc_commissions to authenticated;

grant maintain, references, trigger, truncate on public.svc_commissions to service_role;

grant maintain, references, trigger on public.svc_conversations to anon;

grant maintain, references, select, trigger on public.svc_conversations to authenticated;

grant maintain, references, trigger, truncate on public.svc_conversations to service_role;

grant maintain, references, trigger on public.svc_device_tokens to anon;

grant maintain, references, select, trigger on public.svc_device_tokens to authenticated;

grant maintain, references, trigger, truncate on public.svc_device_tokens to service_role;

grant select on public.svc_discipline_events to authenticated;

grant maintain, references, trigger, truncate on public.svc_discipline_events to service_role;

grant select on public.svc_disputes to authenticated;

grant maintain, references, trigger, truncate on public.svc_disputes to service_role;

grant select on public.svc_fair_prices to anon;

grant select on public.svc_fair_prices to authenticated;

grant maintain, references, trigger, truncate on public.svc_fair_prices to service_role;

grant maintain, references, trigger, truncate on public.svc_favorites to anon;

grant delete, insert, maintain, references, select, trigger, truncate on public.svc_favorites to authenticated;

grant maintain, references, trigger, truncate on public.svc_favorites to service_role;

grant select on public.svc_governorates to anon;

grant select on public.svc_governorates to authenticated;

grant maintain, references, trigger, truncate on public.svc_governorates to service_role;

grant maintain, references, trigger on public.svc_job_agreements to anon;

grant maintain, references, select, trigger on public.svc_job_agreements to authenticated;

grant maintain, references, trigger, truncate on public.svc_job_agreements to service_role;

grant maintain, references, trigger on public.svc_job_events to anon;

grant maintain, references, select, trigger on public.svc_job_events to authenticated;

grant maintain, references, trigger, truncate on public.svc_job_events to service_role;

grant maintain, references, select, trigger on public.svc_job_listings to anon;

grant maintain, references, select, trigger on public.svc_job_listings to authenticated;

grant maintain, references, trigger, truncate on public.svc_job_listings to service_role;

grant maintain, references, trigger on public.svc_jobs to anon;

grant maintain, references, select, trigger on public.svc_jobs to authenticated;

grant maintain, references, trigger, truncate on public.svc_jobs to service_role;

grant maintain, references, select, trigger on public.svc_local_posts to anon;

grant maintain, references, select, trigger on public.svc_local_posts to authenticated;

grant maintain, references, trigger, truncate on public.svc_local_posts to service_role;

grant maintain, references, trigger on public.svc_message_reads to anon;

grant maintain, references, select, trigger on public.svc_message_reads to authenticated;

grant maintain, references, trigger, truncate on public.svc_message_reads to service_role;

grant select on public.svc_messages to authenticated;

grant maintain, references, trigger, truncate on public.svc_messages to service_role;

grant maintain, references, trigger on public.svc_notification_prefs to anon;

grant maintain, references, select, trigger on public.svc_notification_prefs to authenticated;

grant maintain, references, trigger, truncate on public.svc_notification_prefs to service_role;

grant maintain, references, trigger on public.svc_notifications to anon;

grant maintain, references, select, trigger on public.svc_notifications to authenticated;

grant maintain, references, trigger, truncate on public.svc_notifications to service_role;

grant select on public.svc_offers to anon;

grant select on public.svc_offers to authenticated;

grant maintain, references, trigger, truncate on public.svc_offers to service_role;

grant maintain, references, trigger, truncate on public.svc_order_media to anon;

grant maintain, references, select, trigger, truncate on public.svc_order_media to authenticated;

grant maintain, references, trigger, truncate on public.svc_order_media to service_role;

grant select on public.svc_order_targets to authenticated;

grant maintain, references, trigger, truncate on public.svc_order_targets to service_role;

grant select on public.svc_orders to authenticated;

grant maintain, references, trigger, truncate on public.svc_orders to service_role;

grant maintain, references, trigger on public.svc_payout_items to anon;

grant maintain, references, select, trigger on public.svc_payout_items to authenticated;

grant maintain, references, trigger, truncate on public.svc_payout_items to service_role;

grant maintain, references, trigger on public.svc_payouts to anon;

grant maintain, references, select, trigger on public.svc_payouts to authenticated;

grant maintain, references, trigger, truncate on public.svc_payouts to service_role;

grant maintain, references, trigger on public.svc_permissions to anon;

grant maintain, references, select, trigger on public.svc_permissions to authenticated;

grant maintain, references, trigger, truncate on public.svc_permissions to service_role;

grant maintain, references, select, trigger on public.svc_post_comments to anon;

grant maintain, references, select, trigger on public.svc_post_comments to authenticated;

grant maintain, references, trigger, truncate on public.svc_post_comments to service_role;

grant select on public.svc_profiles to authenticated;

grant maintain, references, trigger, truncate on public.svc_profiles to service_role;

grant select on public.svc_provider_areas to authenticated;

grant maintain, references, trigger, truncate on public.svc_provider_areas to service_role;

grant maintain, references, select, trigger on public.svc_provider_categories to anon;

grant maintain, references, select, trigger on public.svc_provider_categories to authenticated;

grant maintain, references, trigger, truncate on public.svc_provider_categories to service_role;

grant select on public.svc_provider_docs to authenticated;

grant maintain, references, trigger, truncate on public.svc_provider_docs to service_role;

grant select on public.svc_provider_hours to authenticated;

grant maintain, references, trigger, truncate on public.svc_provider_hours to service_role;

grant maintain, references, select, trigger on public.svc_provider_portfolio to anon;

grant maintain, references, select, trigger on public.svc_provider_portfolio to authenticated;

grant maintain, references, trigger, truncate on public.svc_provider_portfolio to service_role;

grant select on public.svc_provider_services to authenticated;

grant maintain, references, trigger, truncate on public.svc_provider_services to service_role;

grant maintain, references, select, trigger, truncate on public.svc_provider_specializations to anon;

grant maintain, references, select, trigger, truncate on public.svc_provider_specializations to authenticated;

grant maintain, references, trigger, truncate on public.svc_provider_specializations to service_role;

grant select on public.svc_provider_timeoff to authenticated;

grant maintain, references, trigger, truncate on public.svc_provider_timeoff to service_role;

grant select on public.svc_providers to authenticated;

grant maintain, references, trigger, truncate on public.svc_providers to service_role;

grant select on public.svc_public_providers to anon;

grant select on public.svc_public_providers to authenticated;

grant maintain, references, trigger, truncate on public.svc_public_providers to service_role;

grant select on public.svc_public_reviews to anon;

grant select on public.svc_public_reviews to authenticated;

grant maintain, references, trigger, truncate on public.svc_public_reviews to service_role;

grant select on public.svc_public_settings to anon;

grant select on public.svc_public_settings to authenticated;

grant maintain, references, trigger, truncate on public.svc_public_settings to service_role;

grant select on public.svc_quote_events to authenticated;

grant maintain, references, trigger, truncate on public.svc_quote_events to service_role;

grant select on public.svc_quotes to authenticated;

grant maintain, references, trigger, truncate on public.svc_quotes to service_role;

grant maintain, references, trigger on public.svc_receipts to anon;

grant maintain, references, select, trigger on public.svc_receipts to authenticated;

grant maintain, references, trigger, truncate on public.svc_receipts to service_role;

grant maintain, references, trigger on public.svc_referrals to anon;

grant maintain, references, select, trigger on public.svc_referrals to authenticated;

grant maintain, references, trigger, truncate on public.svc_referrals to service_role;

grant maintain, references, trigger on public.svc_refunds to anon;

grant maintain, references, select, trigger on public.svc_refunds to authenticated;

grant maintain, references, trigger, truncate on public.svc_refunds to service_role;

grant maintain, references, trigger on public.svc_reports to anon;

grant maintain, references, select, trigger on public.svc_reports to authenticated;

grant maintain, references, trigger, truncate on public.svc_reports to service_role;

grant select on public.svc_reviews to authenticated;

grant maintain, references, trigger, truncate on public.svc_reviews to service_role;

grant maintain, references, trigger on public.svc_role_permissions to anon;

grant maintain, references, select, trigger on public.svc_role_permissions to authenticated;

grant maintain, references, trigger, truncate on public.svc_role_permissions to service_role;

grant maintain, references, trigger on public.svc_roles to anon;

grant maintain, references, select, trigger on public.svc_roles to authenticated;

grant maintain, references, trigger, truncate on public.svc_roles to service_role;

grant maintain, references, select, trigger, truncate on public.svc_service_areas to anon;

grant maintain, references, select, trigger, truncate on public.svc_service_areas to authenticated;

grant maintain, references, trigger, truncate on public.svc_service_areas to service_role;

grant maintain, references, select, trigger, truncate on public.svc_service_requirements to anon;

grant maintain, references, select, trigger, truncate on public.svc_service_requirements to authenticated;

grant maintain, references, trigger, truncate on public.svc_service_requirements to service_role;

grant maintain, references, trigger, truncate on public.svc_service_watch to anon;

grant delete, insert, maintain, references, select, trigger, truncate on public.svc_service_watch to authenticated;

grant maintain, references, trigger, truncate on public.svc_service_watch to service_role;

grant select on public.svc_services to anon;

grant select on public.svc_services to authenticated;

grant maintain, references, trigger, truncate on public.svc_services to service_role;

grant select on public.svc_settings to authenticated;

grant maintain, references, trigger, truncate on public.svc_settings to service_role;

grant maintain, references, select, trigger, truncate on public.svc_specializations to anon;

grant maintain, references, select, trigger, truncate on public.svc_specializations to authenticated;

grant maintain, references, trigger, truncate on public.svc_specializations to service_role;

grant maintain, references, select, trigger on public.svc_sports_matches to anon;

grant maintain, references, select, trigger on public.svc_sports_matches to authenticated;

grant maintain, references, trigger, truncate on public.svc_sports_matches to service_role;

grant maintain, references, select, trigger on public.svc_sports_teams to anon;

grant maintain, references, select, trigger on public.svc_sports_teams to authenticated;

grant maintain, references, trigger, truncate on public.svc_sports_teams to service_role;

grant maintain, references, trigger on public.svc_transactions to anon;

grant maintain, references, select, trigger on public.svc_transactions to authenticated;

grant maintain, references, trigger, truncate on public.svc_transactions to service_role;

grant maintain, references, trigger on public.svc_user_roles to anon;

grant maintain, references, select, trigger on public.svc_user_roles to authenticated;

grant maintain, references, trigger, truncate on public.svc_user_roles to service_role;

grant select on public.svc_villages to anon;

grant select on public.svc_villages to authenticated;

grant maintain, references, trigger, truncate on public.svc_villages to service_role;

grant execute on function public.gin_extract_query_trgm(text, internal, smallint, internal, internal, internal, internal) to anon;

grant execute on function public.gin_extract_query_trgm(text, internal, smallint, internal, internal, internal, internal) to authenticated;

grant execute on function public.gin_extract_query_trgm(text, internal, smallint, internal, internal, internal, internal) to postgres;

grant execute on function public.gin_extract_query_trgm(text, internal, smallint, internal, internal, internal, internal) to service_role;

grant execute on function public.gin_extract_value_trgm(text, internal) to anon;

grant execute on function public.gin_extract_value_trgm(text, internal) to authenticated;

grant execute on function public.gin_extract_value_trgm(text, internal) to postgres;

grant execute on function public.gin_extract_value_trgm(text, internal) to service_role;

grant execute on function public.gin_trgm_consistent(internal, smallint, text, integer, internal, internal, internal, internal) to anon;

grant execute on function public.gin_trgm_consistent(internal, smallint, text, integer, internal, internal, internal, internal) to authenticated;

grant execute on function public.gin_trgm_consistent(internal, smallint, text, integer, internal, internal, internal, internal) to postgres;

grant execute on function public.gin_trgm_consistent(internal, smallint, text, integer, internal, internal, internal, internal) to service_role;

grant execute on function public.gin_trgm_triconsistent(internal, smallint, text, integer, internal, internal, internal) to anon;

grant execute on function public.gin_trgm_triconsistent(internal, smallint, text, integer, internal, internal, internal) to authenticated;

grant execute on function public.gin_trgm_triconsistent(internal, smallint, text, integer, internal, internal, internal) to postgres;

grant execute on function public.gin_trgm_triconsistent(internal, smallint, text, integer, internal, internal, internal) to service_role;

grant execute on function public.gtrgm_compress(internal) to anon;

grant execute on function public.gtrgm_compress(internal) to authenticated;

grant execute on function public.gtrgm_compress(internal) to postgres;

grant execute on function public.gtrgm_compress(internal) to service_role;

grant execute on function public.gtrgm_consistent(internal, text, smallint, oid, internal) to anon;

grant execute on function public.gtrgm_consistent(internal, text, smallint, oid, internal) to authenticated;

grant execute on function public.gtrgm_consistent(internal, text, smallint, oid, internal) to postgres;

grant execute on function public.gtrgm_consistent(internal, text, smallint, oid, internal) to service_role;

grant execute on function public.gtrgm_decompress(internal) to anon;

grant execute on function public.gtrgm_decompress(internal) to authenticated;

grant execute on function public.gtrgm_decompress(internal) to postgres;

grant execute on function public.gtrgm_decompress(internal) to service_role;

grant execute on function public.gtrgm_distance(internal, text, smallint, oid, internal) to anon;

grant execute on function public.gtrgm_distance(internal, text, smallint, oid, internal) to authenticated;

grant execute on function public.gtrgm_distance(internal, text, smallint, oid, internal) to postgres;

grant execute on function public.gtrgm_distance(internal, text, smallint, oid, internal) to service_role;

grant execute on function public.gtrgm_in(cstring) to anon;

grant execute on function public.gtrgm_in(cstring) to authenticated;

grant execute on function public.gtrgm_in(cstring) to postgres;

grant execute on function public.gtrgm_in(cstring) to service_role;

grant execute on function public.gtrgm_options(internal) to anon;

grant execute on function public.gtrgm_options(internal) to authenticated;

grant execute on function public.gtrgm_options(internal) to postgres;

grant execute on function public.gtrgm_options(internal) to service_role;

grant execute on function public.gtrgm_out(gtrgm) to anon;

grant execute on function public.gtrgm_out(gtrgm) to authenticated;

grant execute on function public.gtrgm_out(gtrgm) to postgres;

grant execute on function public.gtrgm_out(gtrgm) to service_role;

grant execute on function public.gtrgm_penalty(internal, internal, internal) to anon;

grant execute on function public.gtrgm_penalty(internal, internal, internal) to authenticated;

grant execute on function public.gtrgm_penalty(internal, internal, internal) to postgres;

grant execute on function public.gtrgm_penalty(internal, internal, internal) to service_role;

grant execute on function public.gtrgm_picksplit(internal, internal) to anon;

grant execute on function public.gtrgm_picksplit(internal, internal) to authenticated;

grant execute on function public.gtrgm_picksplit(internal, internal) to postgres;

grant execute on function public.gtrgm_picksplit(internal, internal) to service_role;

grant execute on function public.gtrgm_same(gtrgm, gtrgm, internal) to anon;

grant execute on function public.gtrgm_same(gtrgm, gtrgm, internal) to authenticated;

grant execute on function public.gtrgm_same(gtrgm, gtrgm, internal) to postgres;

grant execute on function public.gtrgm_same(gtrgm, gtrgm, internal) to service_role;

grant execute on function public.gtrgm_union(internal, internal) to anon;

grant execute on function public.gtrgm_union(internal, internal) to authenticated;

grant execute on function public.gtrgm_union(internal, internal) to postgres;

grant execute on function public.gtrgm_union(internal, internal) to service_role;

grant execute on function public.set_limit(real) to anon;

grant execute on function public.set_limit(real) to authenticated;

grant execute on function public.set_limit(real) to postgres;

grant execute on function public.set_limit(real) to service_role;

grant execute on function public.show_limit() to anon;

grant execute on function public.show_limit() to authenticated;

grant execute on function public.show_limit() to postgres;

grant execute on function public.show_limit() to service_role;

grant execute on function public.show_trgm(text) to anon;

grant execute on function public.show_trgm(text) to authenticated;

grant execute on function public.show_trgm(text) to postgres;

grant execute on function public.show_trgm(text) to service_role;

grant execute on function public.similarity(text, text) to anon;

grant execute on function public.similarity(text, text) to authenticated;

grant execute on function public.similarity(text, text) to postgres;

grant execute on function public.similarity(text, text) to service_role;

grant execute on function public.similarity_dist(text, text) to anon;

grant execute on function public.similarity_dist(text, text) to authenticated;

grant execute on function public.similarity_dist(text, text) to postgres;

grant execute on function public.similarity_dist(text, text) to service_role;

grant execute on function public.similarity_op(text, text) to anon;

grant execute on function public.similarity_op(text, text) to authenticated;

grant execute on function public.similarity_op(text, text) to postgres;

grant execute on function public.similarity_op(text, text) to service_role;

grant execute on function public.strict_word_similarity(text, text) to anon;

grant execute on function public.strict_word_similarity(text, text) to authenticated;

grant execute on function public.strict_word_similarity(text, text) to postgres;

grant execute on function public.strict_word_similarity(text, text) to service_role;

grant execute on function public.strict_word_similarity_commutator_op(text, text) to anon;

grant execute on function public.strict_word_similarity_commutator_op(text, text) to authenticated;

grant execute on function public.strict_word_similarity_commutator_op(text, text) to postgres;

grant execute on function public.strict_word_similarity_commutator_op(text, text) to service_role;

grant execute on function public.strict_word_similarity_dist_commutator_op(text, text) to anon;

grant execute on function public.strict_word_similarity_dist_commutator_op(text, text) to authenticated;

grant execute on function public.strict_word_similarity_dist_commutator_op(text, text) to postgres;

grant execute on function public.strict_word_similarity_dist_commutator_op(text, text) to service_role;

grant execute on function public.strict_word_similarity_dist_op(text, text) to anon;

grant execute on function public.strict_word_similarity_dist_op(text, text) to authenticated;

grant execute on function public.strict_word_similarity_dist_op(text, text) to postgres;

grant execute on function public.strict_word_similarity_dist_op(text, text) to service_role;

grant execute on function public.strict_word_similarity_op(text, text) to anon;

grant execute on function public.strict_word_similarity_op(text, text) to authenticated;

grant execute on function public.strict_word_similarity_op(text, text) to postgres;

grant execute on function public.strict_word_similarity_op(text, text) to service_role;

grant execute on function public.svc_accept_quote(p_quote uuid) to authenticated;

grant execute on function public.svc_admin_audit(p_entity text, p_limit integer) to authenticated;

grant execute on function public.svc_admin_categories() to authenticated;

grant execute on function public.svc_admin_category_field_delete(p_id uuid) to authenticated;

grant execute on function public.svc_admin_category_field_save(p jsonb) to authenticated;

grant execute on function public.svc_admin_category_save(p jsonb, p_reason text) to authenticated;

grant execute on function public.svc_admin_collection_review(p_id uuid, p_approve boolean, p_note text, p_reason text) to authenticated;

grant execute on function public.svc_admin_commission_adjust(p_commission uuid, p_base numeric, p_reason text) to authenticated;

grant execute on function public.svc_admin_commission_set(p_rate numeric, p_after numeric, p_promo_until timestamp with time zone, p_reason text) to authenticated;

grant execute on function public.svc_admin_commission_waive(p_commission uuid, p_reason text) to authenticated;

grant execute on function public.svc_admin_commissions(p_status text, p_limit integer, p_offset integer) to authenticated;

grant execute on function public.svc_admin_dashboard() to authenticated;

grant execute on function public.svc_admin_dispute_resolve(p_id uuid, p_status text, p_decision text, p_reason text) to authenticated;

grant execute on function public.svc_admin_disputes(p_status text) to authenticated;

grant execute on function public.svc_admin_doc_review(p_doc uuid, p_ok boolean, p_note text, p_reason text) to authenticated;

grant execute on function public.svc_admin_finance_summary() to authenticated;

grant execute on function public.svc_admin_job_listing_save(p jsonb) to authenticated;

grant execute on function public.svc_admin_job_listing_set_status(p_id uuid, p_status text, p_note text, p_reason text) to authenticated;

grant execute on function public.svc_admin_job_listings(p_status text, p_limit integer) to authenticated;

grant execute on function public.svc_admin_jobs(p_status text, p_limit integer, p_offset integer) to authenticated;

grant execute on function public.svc_admin_ledger_reverse(p_transaction uuid, p_reason text) to authenticated;

grant execute on function public.svc_admin_local_post_save(p jsonb) to authenticated;

grant execute on function public.svc_admin_local_post_set_status(p_id uuid, p_status text, p_note text, p_reason text) to authenticated;

grant execute on function public.svc_admin_notify(p_audience jsonb, p_title text, p_body text, p_reason text) to authenticated;

grant execute on function public.svc_admin_overview() to authenticated;

grant execute on function public.svc_admin_payout_create(p_provider uuid, p_from date, p_to date) to authenticated;

grant execute on function public.svc_admin_payout_set(p_id uuid, p_status text, p_reference text, p_reason text) to authenticated;

grant execute on function public.svc_admin_payouts(p_status text, p_limit integer) to authenticated;

grant execute on function public.svc_admin_place_save(p jsonb) to authenticated;

grant execute on function public.svc_admin_places() to authenticated;

grant execute on function public.svc_admin_points(p_provider uuid, p_points integer, p_note text, p_reason text) to authenticated;

grant execute on function public.svc_admin_provider_review(p_provider uuid, p_ok boolean, p_note text, p_reason text) to authenticated;

grant execute on function public.svc_admin_providers(p_status text) to authenticated;

grant execute on function public.svc_admin_refund_decide(p_id uuid, p_approve boolean, p_note text, p_reason text) to authenticated;

grant execute on function public.svc_admin_refunds(p_status text, p_limit integer) to authenticated;

grant execute on function public.svc_admin_reports() to authenticated;

grant execute on function public.svc_admin_reports_list(p_status text, p_limit integer) to authenticated;

grant execute on function public.svc_admin_roles_list() to authenticated;

grant execute on function public.svc_admin_service_save(p jsonb, p_reason text) to authenticated;

grant execute on function public.svc_admin_set_test_mode(p_hide boolean, p_reason text) to authenticated;

grant execute on function public.svc_admin_settings_get() to authenticated;

grant execute on function public.svc_admin_settings_patch(p jsonb, p_reason text) to authenticated;

grant execute on function public.svc_admin_settings_set(p jsonb, p_reason text) to authenticated;

grant execute on function public.svc_admin_user_roles_set(p_user uuid, p_codes text[], p_reason text) to authenticated;

grant execute on function public.svc_admin_user_set(p_user uuid, p_block boolean, p_role text, p_admin_level text, p_note text, p_reason text) to authenticated;

grant execute on function public.svc_admin_user_update(p_user uuid, p_patch jsonb, p_reason text) to authenticated;

grant execute on function public.svc_admin_users(p_q text, p_role text, p_limit integer, p_offset integer) to authenticated;

grant execute on function public.svc_agree(p_order uuid, p_quote uuid, p_price numeric) to authenticated;

grant execute on function public.svc_cancel_order(p_order uuid, p_reason text) to authenticated;

grant execute on function public.svc_catalog(p_village uuid) to anon;

grant execute on function public.svc_catalog(p_village uuid) to authenticated;

grant execute on function public.svc_catalog_full(p_include_inactive boolean) to anon;

grant execute on function public.svc_catalog_full(p_include_inactive boolean) to authenticated;

grant execute on function public.svc_catalog_summary(p_village uuid) to anon;

grant execute on function public.svc_catalog_summary(p_village uuid) to authenticated;

grant execute on function public.svc_catalog_v2(p_include_inactive boolean, p_village uuid) to anon;

grant execute on function public.svc_catalog_v2(p_include_inactive boolean, p_village uuid) to authenticated;

grant execute on function public.svc_category(p_slug text, p_village uuid) to anon;

grant execute on function public.svc_category(p_slug text, p_village uuid) to authenticated;

grant execute on function public.svc_confirm_completion(p_order uuid) to authenticated;

grant execute on function public.svc_conversation_messages(p_conversation uuid, p_limit integer) to authenticated;

grant execute on function public.svc_conversation_read(p_conversation uuid) to authenticated;

grant execute on function public.svc_conversation_send(p_conversation uuid, p_body text, p_media_path text) to authenticated;

grant execute on function public.svc_conversations_list(p_limit integer) to authenticated;

grant execute on function public.svc_counter_offer(p_quote uuid, p_price numeric, p_body text) to authenticated;

grant execute on function public.svc_create_order(p_service uuid, p_description text, p_village uuid, p_address text, p_lat numeric, p_lng numeric, p_scheduled timestamp with time zone, p_targets uuid[], p_estimate numeric, p_mode text, p_photos jsonb) to authenticated;

grant execute on function public.svc_ensure_profile(p_name text, p_phone text) to authenticated;

grant execute on function public.svc_fair_price(p_service uuid, p_area uuid) to anon;

grant execute on function public.svc_fair_price(p_service uuid, p_area uuid) to authenticated;

grant execute on function public.svc_favorite_toggle(p_provider uuid) to authenticated;

grant execute on function public.svc_has_permission(p_code text) to authenticated;

grant execute on function public.svc_is_admin() to anon;

grant execute on function public.svc_is_admin() to authenticated;

grant execute on function public.svc_is_favorite(p_provider uuid) to authenticated;

grant execute on function public.svc_issue_receipt(p_order uuid) to authenticated;

grant execute on function public.svc_job_detail(p_job uuid) to authenticated;

grant execute on function public.svc_job_listings_feed(p_limit integer, p_offset integer) to authenticated;

grant execute on function public.svc_job_set_final(p_job uuid, p_final numeric) to authenticated;

grant execute on function public.svc_job_set_status(p_job uuid, p_status text, p_note text) to authenticated;

grant execute on function public.svc_job_visible(p_job uuid) to authenticated;

grant execute on function public.svc_local_feed(p_kind text, p_limit integer, p_offset integer) to authenticated;

grant execute on function public.svc_local_post_get(p_id uuid) to authenticated;

grant execute on function public.svc_my_favorites() to authenticated;

grant execute on function public.svc_my_jobs(p_role text, p_limit integer) to authenticated;

grant execute on function public.svc_my_orders(p_role text, p_limit integer) to authenticated;

grant execute on function public.svc_my_payouts(p_limit integer) to authenticated;

grant execute on function public.svc_my_provider_id() to authenticated;

grant execute on function public.svc_my_receipts(p_limit integer) to authenticated;

grant execute on function public.svc_notification_prefs_get() to authenticated;

grant execute on function public.svc_notification_prefs_set(p jsonb) to authenticated;

grant execute on function public.svc_notifications_list(p_limit integer) to authenticated;

grant execute on function public.svc_notifications_read(p_id uuid) to authenticated;

grant execute on function public.svc_open_dispute(p_order uuid, p_reason text) to authenticated;

grant execute on function public.svc_order_detail(p_order uuid) to authenticated;

grant execute on function public.svc_order_media_add(p_order uuid, p_path text, p_mime text, p_bytes bigint, p_kind text) to authenticated;

grant execute on function public.svc_order_media_list(p_order uuid) to authenticated;

grant execute on function public.svc_order_media_remove(p_id uuid) to authenticated;

grant execute on function public.svc_order_set_answers(p_order uuid, p_answers jsonb) to authenticated;

grant execute on function public.svc_order_visible(p_order uuid) to authenticated;

grant execute on function public.svc_places() to anon;

grant execute on function public.svc_places() to authenticated;

grant execute on function public.svc_popular_categories(p_village uuid, p_limit integer) to anon;

grant execute on function public.svc_popular_categories(p_village uuid, p_limit integer) to authenticated;

grant execute on function public.svc_post_comment_add(p_post uuid, p_body text) to authenticated;

grant execute on function public.svc_provider_categories_set(p_category_ids uuid[]) to authenticated;

grant execute on function public.svc_provider_detail(p_provider uuid) to anon;

grant execute on function public.svc_provider_detail(p_provider uuid) to authenticated;

grant execute on function public.svc_provider_doc_add(p_kind text, p_path text) to authenticated;

grant execute on function public.svc_provider_portfolio_add(p_path text, p_caption text) to authenticated;

grant execute on function public.svc_provider_portfolio_remove(p_id uuid) to authenticated;

grant execute on function public.svc_provider_reply_review(p_review uuid, p_text text) to authenticated;

grant execute on function public.svc_provider_set_availability(p_hours jsonb, p_travel_fee numeric, p_available boolean) to authenticated;

grant execute on function public.svc_refund_request(p_order uuid, p_amount numeric, p_reason text) to authenticated;

grant execute on function public.svc_report_content(p_target_type text, p_target_id uuid, p_reason_code text, p_body text) to authenticated;

grant execute on function public.svc_respond_counter(p_quote uuid, p_action text, p_price numeric, p_body text) to authenticated;

grant execute on function public.svc_search_providers(p_category uuid, p_service uuid, p_village uuid, p_q text, p_sort text, p_limit integer, p_offset integer) to anon;

grant execute on function public.svc_search_providers(p_category uuid, p_service uuid, p_village uuid, p_q text, p_sort text, p_limit integer, p_offset integer) to authenticated;

grant execute on function public.svc_search_services(p_q text, p_main uuid, p_sub uuid, p_village uuid, p_limit integer) to anon;

grant execute on function public.svc_search_services(p_q text, p_main uuid, p_sub uuid, p_village uuid, p_limit integer) to authenticated;

grant execute on function public.svc_send_message(p_order uuid, p_body text) to authenticated;

grant execute on function public.svc_service_availability(p_service uuid, p_village uuid) to anon;

grant execute on function public.svc_service_availability(p_service uuid, p_village uuid) to authenticated;

grant execute on function public.svc_service_stats(p_village uuid) to anon;

grant execute on function public.svc_service_stats(p_village uuid) to authenticated;

grant execute on function public.svc_set_place(p_governorate uuid, p_area uuid, p_village uuid) to authenticated;

grant execute on function public.svc_sports_feed(p_limit integer) to authenticated;

grant execute on function public.svc_submit_quote(p_order uuid, p_price numeric, p_note text, p_eta integer) to authenticated;

grant execute on function public.svc_submit_review(p_order uuid, p_stars integer, p_tags text[], p_comment text) to authenticated;

grant execute on function public.svc_watch_service(p_service uuid, p_village uuid) to authenticated;

grant execute on function public.svc_withdraw_quote(p_quote uuid) to authenticated;

grant execute on function public.word_similarity(text, text) to anon;

grant execute on function public.word_similarity(text, text) to authenticated;

grant execute on function public.word_similarity(text, text) to postgres;

grant execute on function public.word_similarity(text, text) to service_role;

grant execute on function public.word_similarity_commutator_op(text, text) to anon;

grant execute on function public.word_similarity_commutator_op(text, text) to authenticated;

grant execute on function public.word_similarity_commutator_op(text, text) to postgres;

grant execute on function public.word_similarity_commutator_op(text, text) to service_role;

grant execute on function public.word_similarity_dist_commutator_op(text, text) to anon;

grant execute on function public.word_similarity_dist_commutator_op(text, text) to authenticated;

grant execute on function public.word_similarity_dist_commutator_op(text, text) to postgres;

grant execute on function public.word_similarity_dist_commutator_op(text, text) to service_role;

grant execute on function public.word_similarity_dist_op(text, text) to anon;

grant execute on function public.word_similarity_dist_op(text, text) to authenticated;

grant execute on function public.word_similarity_dist_op(text, text) to postgres;

grant execute on function public.word_similarity_dist_op(text, text) to service_role;

grant execute on function public.word_similarity_op(text, text) to anon;

grant execute on function public.word_similarity_op(text, text) to authenticated;

grant execute on function public.word_similarity_op(text, text) to postgres;

grant execute on function public.word_similarity_op(text, text) to service_role;
