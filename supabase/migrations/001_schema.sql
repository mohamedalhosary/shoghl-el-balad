-- =====================================================================
-- قوم نعمرها — تطبيق خدمات البلد · المرحلة 1
-- 001_schema.sql : الجداول والفهارس والـviews
-- كل الكائنات ببادئة svc_ جوه public. مفيش أي لمس لجداول التطبيق القديم.
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------- دالة updated_at ----------
create or replace function public.svc_touch() returns trigger
language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

-- =====================================================================
-- 1) المكان: محافظة ← مركز/مدينة ← قرية
-- =====================================================================
create table if not exists public.svc_governorates (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique,
  name_ar     text not null,
  is_active   boolean not null default true,
  sort        int not null default 0,
  created_at  timestamptz not null default now()
);

create table if not exists public.svc_areas (
  id              uuid primary key default gen_random_uuid(),
  governorate_id  uuid not null references public.svc_governorates(id) on delete cascade,
  kind            text not null check (kind in ('markaz','city')),
  slug            text not null,
  name_ar         text not null,
  is_active       boolean not null default true,
  is_open         boolean not null default true,   -- false = «نبدأ فيها قريبًا»
  sort            int not null default 0,
  created_at      timestamptz not null default now(),
  unique (governorate_id, slug)
);
create index if not exists svc_areas_gov_idx on public.svc_areas(governorate_id);

create table if not exists public.svc_villages (
  id          uuid primary key default gen_random_uuid(),
  area_id     uuid not null references public.svc_areas(id) on delete cascade,
  slug        text not null,
  name_ar     text not null,
  lat         numeric(9,6),
  lng         numeric(9,6),
  is_active   boolean not null default true,
  is_open     boolean not null default true,
  sort        int not null default 0,
  created_at  timestamptz not null default now(),
  unique (area_id, slug)
);
create index if not exists svc_villages_area_idx on public.svc_villages(area_id);

-- =====================================================================
-- 2) الأقسام والخدمات (تتعدل من لوحة الإدارة بدون تحديث التطبيق)
-- =====================================================================
create table if not exists public.svc_categories (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique,
  name_ar     text not null,
  icon        text,
  color       text,
  sort        int not null default 0,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now()
);

create table if not exists public.svc_services (
  id             uuid primary key default gen_random_uuid(),
  category_id    uuid not null references public.svc_categories(id) on delete cascade,
  slug           text not null,
  name_ar        text not null,
  icon           text,
  needs_license  boolean not null default false,  -- صحة/تعليم: توثيق إضافي
  sort           int not null default 0,
  is_active      boolean not null default true,
  created_at     timestamptz not null default now(),
  unique (category_id, slug)
);
create index if not exists svc_services_cat_idx on public.svc_services(category_id);

-- =====================================================================
-- 3) المستخدمين والأدوار
-- =====================================================================
create table if not exists public.svc_profiles (
  user_id         uuid primary key references auth.users(id) on delete cascade,
  full_name       text not null default '',
  phone           text,
  role            text not null default 'resident' check (role in ('resident','provider','admin')),
  governorate_id  uuid references public.svc_governorates(id),
  area_id         uuid references public.svc_areas(id),
  village_id      uuid references public.svc_villages(id),
  avatar_url      text,
  is_test         boolean not null default false,
  is_blocked      boolean not null default false,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);
create index if not exists svc_profiles_phone_idx on public.svc_profiles(phone);
drop trigger if exists svc_profiles_touch on public.svc_profiles;
create trigger svc_profiles_touch before update on public.svc_profiles
  for each row execute function public.svc_touch();

create table if not exists public.svc_admins (
  user_id     uuid primary key references auth.users(id) on delete cascade,
  level       text not null default 'ops' check (level in ('super','ops','finance')),
  created_by  uuid,
  created_at  timestamptz not null default now()
);

-- =====================================================================
-- 4) المزوّدون
-- =====================================================================
create table if not exists public.svc_providers (
  id                   uuid primary key default gen_random_uuid(),
  user_id              uuid unique references auth.users(id) on delete set null,
  display_name         text not null,
  category_id          uuid not null references public.svc_categories(id),
  headline             text,                      -- الصنعة
  bio                  text,
  years_experience     int not null default 0 check (years_experience >= 0 and years_experience <= 70),
  phone                text,                      -- سري: مبيظهرش غير بعد الاتفاق
  village_id           uuid references public.svc_villages(id),
  area_id              uuid references public.svc_areas(id),
  governorate_id       uuid references public.svc_governorates(id),
  avatar_url           text,
  verification_status  text not null default 'draft'
                       check (verification_status in ('draft','pending','approved','rejected','suspended')),
  verification_note    text,
  verified_at          timestamptz,
  verified_by          uuid,
  discipline_points    int not null default 100,
  rating_avg           numeric(3,2) not null default 0,
  rating_count         int not null default 0,
  completed_orders     int not null default 0,
  cancelled_orders     int not null default 0,
  is_featured          boolean not null default false,
  featured_until       timestamptz,
  travel_fee           numeric(10,2) not null default 0,
  is_available         boolean not null default true,
  is_test              boolean not null default false,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now()
);
create index if not exists svc_providers_cat_idx on public.svc_providers(category_id, verification_status);
create index if not exists svc_providers_village_idx on public.svc_providers(village_id);
drop trigger if exists svc_providers_touch on public.svc_providers;
create trigger svc_providers_touch before update on public.svc_providers
  for each row execute function public.svc_touch();

create table if not exists public.svc_provider_services (
  provider_id  uuid not null references public.svc_providers(id) on delete cascade,
  service_id   uuid not null references public.svc_services(id) on delete cascade,
  price_min    numeric(10,2),
  price_max    numeric(10,2),
  notes        text,
  is_active    boolean not null default true,
  primary key (provider_id, service_id)
);

create table if not exists public.svc_provider_areas (
  provider_id  uuid not null references public.svc_providers(id) on delete cascade,
  village_id   uuid not null references public.svc_villages(id) on delete cascade,
  primary key (provider_id, village_id)
);

create table if not exists public.svc_provider_docs (
  id           uuid primary key default gen_random_uuid(),
  provider_id  uuid not null references public.svc_providers(id) on delete cascade,
  kind         text not null check (kind in ('id_front','id_back','selfie','reference','license')),
  file_path    text not null,
  status       text not null default 'pending' check (status in ('pending','approved','rejected')),
  note         text,
  reviewed_by  uuid,
  reviewed_at  timestamptz,
  created_at   timestamptz not null default now()
);
create index if not exists svc_provider_docs_idx on public.svc_provider_docs(provider_id);

create table if not exists public.svc_provider_hours (
  provider_id  uuid not null references public.svc_providers(id) on delete cascade,
  weekday      int not null check (weekday between 0 and 6),  -- 0 = الأحد
  from_time    time,
  to_time      time,
  is_off       boolean not null default false,
  primary key (provider_id, weekday)
);

create table if not exists public.svc_provider_timeoff (
  id           uuid primary key default gen_random_uuid(),
  provider_id  uuid not null references public.svc_providers(id) on delete cascade,
  day          date not null,
  reason       text,
  created_at   timestamptz not null default now(),
  unique (provider_id, day)
);

-- =====================================================================
-- 5) الطلبات والعروض والتفاوض والشات
-- =====================================================================
create table if not exists public.svc_orders (
  id                    uuid primary key default gen_random_uuid(),
  code                  text not null unique,                 -- كود قصير للمستخدم (QRK-1042)
  resident_id           uuid not null references auth.users(id) on delete cascade,
  provider_id           uuid references public.svc_providers(id),  -- بيتحدد بعد قبول عرض
  service_id            uuid not null references public.svc_services(id),
  category_id           uuid not null references public.svc_categories(id),
  village_id            uuid references public.svc_villages(id),
  description           text not null default '',
  photos                jsonb not null default '[]'::jsonb,
  address_text          text,
  lat                   numeric(9,6),
  lng                   numeric(9,6),
  scheduled_at          timestamptz,
  mode                  text not null default 'quotes' check (mode in ('direct','quotes')),
  status                text not null default 'sent'
                        check (status in ('sent','quoted','agreed','on_way','arrived','started',
                                          'provider_done','completed','cancelled','disputed','expired')),
  estimate_max          numeric(10,2),
  agreed_price          numeric(10,2),
  final_price           numeric(10,2),
  increase_requested    numeric(10,2),
  increase_approved     boolean not null default false,
  resident_confirmed_at timestamptz,
  provider_confirmed_at timestamptz,
  response_deadline     timestamptz,
  cancel_reason         text,
  cancelled_by          text check (cancelled_by in ('resident','provider','admin','system')),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  is_test               boolean not null default false
);
create index if not exists svc_orders_resident_idx on public.svc_orders(resident_id, created_at desc);
create index if not exists svc_orders_provider_idx on public.svc_orders(provider_id, created_at desc);
create index if not exists svc_orders_status_idx on public.svc_orders(status);
drop trigger if exists svc_orders_touch on public.svc_orders;
create trigger svc_orders_touch before update on public.svc_orders
  for each row execute function public.svc_touch();

create table if not exists public.svc_order_targets (
  id            uuid primary key default gen_random_uuid(),
  order_id      uuid not null references public.svc_orders(id) on delete cascade,
  provider_id   uuid not null references public.svc_providers(id) on delete cascade,
  status        text not null default 'pending'
                check (status in ('pending','quoted','declined','expired','accepted')),
  sent_at       timestamptz not null default now(),
  responded_at  timestamptz,
  unique (order_id, provider_id)
);
create index if not exists svc_order_targets_provider_idx on public.svc_order_targets(provider_id, status);

create table if not exists public.svc_quotes (
  id            uuid primary key default gen_random_uuid(),
  order_id      uuid not null references public.svc_orders(id) on delete cascade,
  provider_id   uuid not null references public.svc_providers(id) on delete cascade,
  price         numeric(10,2) not null check (price > 0),
  note          text,
  eta_minutes   int,
  status        text not null default 'sent'
                check (status in ('sent','accepted','rejected','countered','withdrawn','expired')),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  expires_at    timestamptz
);
create index if not exists svc_quotes_order_idx on public.svc_quotes(order_id);
drop trigger if exists svc_quotes_touch on public.svc_quotes;
create trigger svc_quotes_touch before update on public.svc_quotes
  for each row execute function public.svc_touch();

create table if not exists public.svc_quote_events (
  id          uuid primary key default gen_random_uuid(),
  order_id    uuid not null references public.svc_orders(id) on delete cascade,
  quote_id    uuid references public.svc_quotes(id) on delete cascade,
  actor       text not null check (actor in ('resident','provider','admin')),
  actor_id    uuid,
  kind        text not null check (kind in ('offer','counter','accept','reject','message')),
  price       numeric(10,2),
  body        text,
  created_at  timestamptz not null default now()
);
create index if not exists svc_quote_events_order_idx on public.svc_quote_events(order_id, created_at);

create table if not exists public.svc_messages (
  id           uuid primary key default gen_random_uuid(),
  order_id     uuid not null references public.svc_orders(id) on delete cascade,
  sender_id    uuid not null,
  sender_role  text not null check (sender_role in ('resident','provider','admin')),
  body         text not null,
  kind         text not null default 'text' check (kind in ('text','photo','system')),
  created_at   timestamptz not null default now()
);
create index if not exists svc_messages_order_idx on public.svc_messages(order_id, created_at);

-- =====================================================================
-- 6) الفلوس: المحفظة والضمان والعمولة والسحب
-- =====================================================================
create table if not exists public.svc_wallets (
  user_id     uuid primary key references auth.users(id) on delete cascade,
  available   numeric(12,2) not null default 0 check (available >= 0),
  held        numeric(12,2) not null default 0 check (held >= 0),
  updated_at  timestamptz not null default now()
);

create table if not exists public.svc_wallet_ledger (
  id               uuid primary key default gen_random_uuid(),
  user_id          uuid not null references auth.users(id) on delete cascade,
  kind             text not null check (kind in ('topup','hold','refund','provider_credit','commission',
                                                 'payout','payout_rejected','adjust','featured','referral')),
  amount           numeric(12,2) not null,      -- التغيير على الرصيد المتاح
  available_after  numeric(12,2) not null,
  held_after       numeric(12,2) not null,
  order_id         uuid,
  ref_id           uuid,
  note             text,
  created_by       uuid,
  created_at       timestamptz not null default now(),
  is_test          boolean not null default false
);
create index if not exists svc_ledger_user_idx on public.svc_wallet_ledger(user_id, created_at desc);

create table if not exists public.svc_topup_requests (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null references auth.users(id) on delete cascade,
  amount         numeric(10,2) not null check (amount >= 1),
  method         text not null check (method in ('vodafone_cash','instapay')),
  txn_ref        text not null unique,          -- رقم العملية فريد
  sender_phone   text,
  status         text not null default 'pending' check (status in ('pending','approved','rejected')),
  reviewed_by    uuid,
  reviewed_at    timestamptz,
  reject_reason  text,
  created_at     timestamptz not null default now(),
  is_test        boolean not null default false
);
create index if not exists svc_topups_status_idx on public.svc_topup_requests(status, created_at);

create table if not exists public.svc_escrow_holds (
  id              uuid primary key default gen_random_uuid(),
  order_id        uuid not null unique references public.svc_orders(id) on delete cascade,
  resident_id     uuid not null,
  provider_id     uuid references public.svc_providers(id),
  amount          numeric(10,2) not null check (amount >= 0),
  status          text not null default 'held'
                  check (status in ('held','released','refunded','partial','disputed')),
  held_at         timestamptz not null default now(),
  released_at     timestamptz,
  release_amount  numeric(10,2),
  refund_amount   numeric(10,2),
  created_at      timestamptz not null default now()
);

create table if not exists public.svc_payouts (
  id             uuid primary key default gen_random_uuid(),
  provider_id    uuid not null references public.svc_providers(id) on delete cascade,
  user_id        uuid not null references auth.users(id) on delete cascade,
  amount         numeric(10,2) not null check (amount > 0),
  wallet_number  text not null,
  status         text not null default 'requested'
                 check (status in ('requested','approved','paid','rejected')),
  requested_at   timestamptz not null default now(),
  reviewed_by    uuid,
  reviewed_at    timestamptz,
  paid_at        timestamptz,
  note           text,
  is_test        boolean not null default false
);
create index if not exists svc_payouts_status_idx on public.svc_payouts(status, requested_at);

create table if not exists public.svc_commission_ledger (
  id               uuid primary key default gen_random_uuid(),
  order_id         uuid not null unique references public.svc_orders(id) on delete cascade,
  provider_id      uuid references public.svc_providers(id),
  final_price      numeric(10,2) not null,
  rate             numeric(5,4) not null,
  commission       numeric(10,2) not null,
  net_to_provider  numeric(10,2) not null,
  created_at       timestamptz not null default now()
);

-- =====================================================================
-- 7) الانضباط والتقييمات والسعر العادل
-- =====================================================================
create table if not exists public.svc_discipline_events (
  id           uuid primary key default gen_random_uuid(),
  provider_id  uuid not null references public.svc_providers(id) on delete cascade,
  event        text not null check (event in ('on_time','five_star','late','cancel_after_accept',
                                              'no_show','manual','restore')),
  points       int not null,
  order_id     uuid,
  note         text,
  created_by   uuid,
  created_at   timestamptz not null default now()
);
create index if not exists svc_discipline_provider_idx on public.svc_discipline_events(provider_id, created_at desc);

create table if not exists public.svc_reviews (
  id             uuid primary key default gen_random_uuid(),
  order_id       uuid not null unique references public.svc_orders(id) on delete cascade,
  resident_id    uuid not null,
  provider_id    uuid not null references public.svc_providers(id) on delete cascade,
  stars          int not null check (stars between 1 and 5),
  tags           text[] not null default '{}',
  comment        text,
  provider_reply text,
  replied_at     timestamptz,
  created_at     timestamptz not null default now()
);
create index if not exists svc_reviews_provider_idx on public.svc_reviews(provider_id, created_at desc);

create table if not exists public.svc_fair_prices (
  service_id    uuid not null references public.svc_services(id) on delete cascade,
  area_id       uuid not null references public.svc_areas(id) on delete cascade,
  p05           numeric(10,2),
  p50           numeric(10,2),
  p95           numeric(10,2),
  sample_count  int not null default 0,
  updated_at    timestamptz not null default now(),
  primary key (service_id, area_id)
);

-- =====================================================================
-- 8) العروض والخصومات والإحالات والنزاعات والإعدادات والسجل
-- =====================================================================
create table if not exists public.svc_offers (
  id             uuid primary key default gen_random_uuid(),
  provider_id    uuid references public.svc_providers(id) on delete cascade,
  service_id     uuid references public.svc_services(id) on delete cascade,
  title          text not null,
  body           text,
  discount_type  text not null check (discount_type in ('percent','amount')),
  value          numeric(10,2) not null check (value > 0),
  starts_at      timestamptz not null default now(),
  ends_at        timestamptz,
  is_active      boolean not null default true,
  is_test        boolean not null default false,
  created_at     timestamptz not null default now()
);

create table if not exists public.svc_referrals (
  id            uuid primary key default gen_random_uuid(),
  code          text not null unique,
  referrer_id   uuid not null references auth.users(id) on delete cascade,
  invitee_id    uuid references auth.users(id) on delete set null,
  status        text not null default 'pending' check (status in ('pending','joined','credited')),
  reward        numeric(10,2) not null default 0,
  created_at    timestamptz not null default now(),
  credited_at   timestamptz
);
create index if not exists svc_referrals_referrer_idx on public.svc_referrals(referrer_id);

create table if not exists public.svc_disputes (
  id          uuid primary key default gen_random_uuid(),
  order_id    uuid not null references public.svc_orders(id) on delete cascade,
  opened_by   uuid not null,
  reason      text not null,
  status      text not null default 'open'
              check (status in ('open','resolved_refund','resolved_repair','resolved_reject')),
  decision    text,
  decided_by  uuid,
  decided_at  timestamptz,
  created_at  timestamptz not null default now()
);
create index if not exists svc_disputes_status_idx on public.svc_disputes(status, created_at);

create table if not exists public.svc_settings (
  id                      int primary key default 1 check (id = 1),
  commission_rate         numeric(5,4) not null default 0.10,
  min_topup               numeric(10,2) not null default 20,
  min_payout              numeric(10,2) not null default 100,
  daily_topup_limit       numeric(10,2) not null default 5000,
  max_balance             numeric(12,2) not null default 20000,
  provider_response_min  int not null default 15,
  max_quote_targets       int not null default 3,
  max_counters            int not null default 2,
  auto_review_hours       int not null default 24,
  hide_test_data          boolean not null default false,
  app_wallet_number       text,
  app_instapay            text,
  support_phone           text,
  updated_at              timestamptz not null default now()
);
insert into public.svc_settings (id) values (1) on conflict (id) do nothing;

create table if not exists public.svc_audit (
  id          bigserial primary key,
  actor       uuid,
  action      text not null,
  entity      text,
  entity_id   text,
  meta        jsonb,
  created_at  timestamptz not null default now()
);
create index if not exists svc_audit_created_idx on public.svc_audit(created_at desc);

-- =====================================================================
-- 9) Views عامة للزائر (بدون أرقام ولا بيانات شخصية)
-- =====================================================================
create or replace view public.svc_public_providers as
select
  p.id,
  p.display_name,
  p.headline,
  p.bio,
  p.years_experience,
  p.category_id,
  c.slug  as category_slug,
  c.name_ar as category_name,
  p.village_id,
  v.name_ar as village_name,
  a.name_ar as area_name,
  g.name_ar as governorate_name,
  p.rating_avg,
  p.rating_count,
  p.completed_orders,
  p.discipline_points,
  p.travel_fee,
  p.is_available,
  p.is_featured,
  p.avatar_url,
  p.is_test,
  case when p.discipline_points >= 90 then 'committed'
       when p.discipline_points >= 70 then 'normal'
       when p.discipline_points >= 50 then 'warning'
       else 'suspended' end as badge
from public.svc_providers p
join public.svc_categories c on c.id = p.category_id
left join public.svc_villages v on v.id = p.village_id
left join public.svc_areas a on a.id = p.area_id
left join public.svc_governorates g on g.id = p.governorate_id
where p.verification_status = 'approved';

create or replace view public.svc_public_reviews as
select
  r.id,
  r.provider_id,
  r.stars,
  r.tags,
  r.comment,
  r.provider_reply,
  r.replied_at,
  r.created_at,
  left(coalesce(pr.full_name, 'مستخدم'), 12) as resident_name
from public.svc_reviews r
left join public.svc_profiles pr on pr.user_id = r.resident_id;

create or replace view public.svc_public_settings as
select commission_rate, min_topup, min_payout, provider_response_min,
       max_quote_targets, max_counters, app_wallet_number, app_instapay, support_phone
from public.svc_settings where id = 1;
