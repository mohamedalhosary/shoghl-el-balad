-- 000_baseline_part2.sql — الجزء الناقص من 000_baseline.sql، مولّد من الـDB الحقيقية.
-- بيغطي: 17 جدول، 95 دالة، 34 index، 18 trigger، 11 policy.
-- الترتيب: جداول ← قيود ← indexes ← دوال ← policies ← RLS ← triggers ← grants.
-- يتشغّل بعد 000_baseline.sql وقبل 000_seed.sql.
begin;
set check_function_bodies = false;

create table if not exists public.svc_feature_flags (
  key text not null,
  is_enabled boolean default false not null,
  description_ar text,
  updated_by uuid,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.svc_faqs (
  id uuid default gen_random_uuid() not null,
  question_ar text not null,
  answer_ar text not null,
  category text,
  sort integer default 0 not null,
  is_active boolean default true not null,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.svc_sports_tournaments (
  id uuid default gen_random_uuid() not null,
  name text not null,
  sport text default 'football'::text not null,
  village_id uuid,
  starts_on date,
  ends_on date,
  status text default 'draft'::text not null,
  notes text,
  is_test boolean default false not null,
  created_by uuid,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.svc_mkt_reports (
  id uuid default gen_random_uuid() not null,
  listing_id uuid not null,
  reporter_id uuid not null,
  reason_code text not null,
  body text,
  status text default 'open'::text not null,
  handled_by uuid,
  handled_at timestamp with time zone,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.svc_mkt_inquiries (
  id uuid default gen_random_uuid() not null,
  listing_id uuid not null,
  buyer_id uuid not null,
  body text not null,
  contact_phone text,
  status text default 'open'::text not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.svc_mkt_listing_images (
  id uuid default gen_random_uuid() not null,
  listing_id uuid not null,
  path text not null,
  sort integer default 0 not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.svc_mkt_categories (
  id uuid default gen_random_uuid() not null,
  slug text not null,
  name_ar text not null,
  parent_id uuid,
  icon text,
  sort integer default 0 not null,
  is_active boolean default true not null,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.svc_push_outbox (
  id uuid default gen_random_uuid() not null,
  user_id uuid not null,
  notification_id uuid,
  title text not null,
  body text,
  link text,
  status text default 'queued'::text not null,
  attempts integer default 0 not null,
  last_error text,
  created_at timestamp with time zone default now() not null,
  sent_at timestamp with time zone
);
create table if not exists public.svc_notification_templates (
  code text not null,
  title text not null,
  body text not null,
  kind text default 'admin'::text not null,
  is_active boolean default true not null,
  updated_by uuid,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.svc_commission_settlements (
  id uuid default gen_random_uuid() not null,
  settlement_no text not null,
  provider_id uuid not null,
  period_start date,
  period_end date,
  amount numeric not null,
  method text default 'manual'::text not null,
  reference text,
  gateway text,
  gateway_ref text,
  gateway_payload jsonb default '{}'::jsonb not null,
  status text default 'recorded'::text not null,
  recorded_by uuid,
  recorded_at timestamp with time zone default now() not null,
  confirmed_by uuid,
  confirmed_at timestamp with time zone,
  note text,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.svc_commission_settlement_items (
  id uuid default gen_random_uuid() not null,
  settlement_id uuid not null,
  commission_id uuid not null,
  amount numeric not null,
  status text default 'active'::text not null,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.svc_banners (
  id uuid default gen_random_uuid() not null,
  title text not null,
  image_path text,
  link text,
  placement text default 'home_top'::text not null,
  starts_at timestamp with time zone,
  ends_at timestamp with time zone,
  is_active boolean default false not null,
  sort integer default 0 not null,
  is_test boolean default false not null,
  created_by uuid,
  created_at timestamp with time zone default now() not null
);
create table if not exists public.svc_mkt_sellers (
  id uuid default gen_random_uuid() not null,
  user_id uuid not null,
  display_name text not null,
  phone text,
  village_id uuid,
  status text default 'pending'::text not null,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.svc_sports_standings (
  id uuid default gen_random_uuid() not null,
  tournament_id uuid not null,
  team_id uuid not null,
  played integer default 0 not null,
  won integer default 0 not null,
  drawn integer default 0 not null,
  lost integer default 0 not null,
  goals_for integer default 0 not null,
  goals_against integer default 0 not null,
  points integer default 0 not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.svc_community_events (
  id uuid default gen_random_uuid() not null,
  title text not null,
  body text,
  kind text default 'community'::text not null,
  governorate_id uuid,
  area_id uuid,
  village_id uuid,
  starts_at timestamp with time zone not null,
  ends_at timestamp with time zone,
  venue text,
  lat numeric(9,6),
  lng numeric(9,6),
  organizer_name text,
  contact_phone text,
  seats integer,
  status text default 'draft'::text not null,
  is_test boolean default false not null,
  created_by uuid,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.svc_cms_pages (
  id uuid default gen_random_uuid() not null,
  slug text not null,
  title_ar text not null,
  body text default ''::text not null,
  locale text default 'ar'::text not null,
  status text default 'draft'::text not null,
  publish_at timestamp with time zone,
  updated_by uuid,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);
create table if not exists public.svc_mkt_listings (
  id uuid default gen_random_uuid() not null,
  seller_id uuid not null,
  category_id uuid not null,
  title text not null,
  description text,
  price numeric,
  price_unit text,
  quantity numeric,
  condition text default 'used'::text not null,
  village_id uuid,
  status text default 'draft'::text not null,
  publish_at timestamp with time zone,
  expires_at timestamp with time zone,
  views integer default 0 not null,
  is_test boolean default false not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null
);

alter table public.svc_banners add constraint svc_banners_pkey PRIMARY KEY (id);
alter table public.svc_banners add constraint svc_banners_placement_check CHECK ((placement = ANY (ARRAY['home_top'::text, 'home_middle'::text, 'category'::text, 'provider'::text])));
alter table public.svc_cms_pages add constraint svc_cms_pages_pkey PRIMARY KEY (id);
alter table public.svc_cms_pages add constraint svc_cms_pages_slug_key UNIQUE (slug);
alter table public.svc_cms_pages add constraint svc_cms_pages_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text, 'archived'::text])));
alter table public.svc_commission_settlement_items add constraint svc_commission_settlement_items_amount_check CHECK ((amount > (0)::numeric));
alter table public.svc_commission_settlement_items add constraint svc_commission_settlement_items_pkey PRIMARY KEY (id);
alter table public.svc_commission_settlement_items add constraint svc_commission_settlement_items_status_check CHECK ((status = ANY (ARRAY['active'::text, 'reversed'::text])));
alter table public.svc_commission_settlements add constraint svc_commission_settlements_amount_check CHECK ((amount > (0)::numeric));
alter table public.svc_commission_settlements add constraint svc_commission_settlements_method_check CHECK ((method = ANY (ARRAY['manual'::text, 'gateway'::text])));
alter table public.svc_commission_settlements add constraint svc_commission_settlements_pkey PRIMARY KEY (id);
alter table public.svc_commission_settlements add constraint svc_commission_settlements_settlement_no_key UNIQUE (settlement_no);
alter table public.svc_commission_settlements add constraint svc_commission_settlements_status_check CHECK ((status = ANY (ARRAY['recorded'::text, 'confirmed'::text, 'failed'::text, 'reversed'::text])));
alter table public.svc_community_events add constraint svc_community_events_kind_check CHECK ((kind = ANY (ARRAY['community'::text, 'training'::text, 'local'::text, 'sports'::text, 'public'::text])));
alter table public.svc_community_events add constraint svc_community_events_pkey PRIMARY KEY (id);
alter table public.svc_community_events add constraint svc_community_events_seats_check CHECK (((seats IS NULL) OR (seats > 0)));
alter table public.svc_community_events add constraint svc_community_events_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'published'::text, 'archived'::text, 'rejected'::text])));
alter table public.svc_faqs add constraint svc_faqs_pkey PRIMARY KEY (id);
alter table public.svc_feature_flags add constraint svc_feature_flags_pkey PRIMARY KEY (key);
alter table public.svc_mkt_categories add constraint svc_mkt_categories_pkey PRIMARY KEY (id);
alter table public.svc_mkt_categories add constraint svc_mkt_categories_slug_key UNIQUE (slug);
alter table public.svc_mkt_inquiries add constraint svc_mkt_inquiries_pkey PRIMARY KEY (id);
alter table public.svc_mkt_inquiries add constraint svc_mkt_inquiries_status_check CHECK ((status = ANY (ARRAY['open'::text, 'answered'::text, 'closed'::text])));
alter table public.svc_mkt_listing_images add constraint svc_mkt_listing_images_pkey PRIMARY KEY (id);
alter table public.svc_mkt_listings add constraint svc_mkt_listings_condition_check CHECK ((condition = ANY (ARRAY['new'::text, 'used'::text, 'refurbished'::text])));
alter table public.svc_mkt_listings add constraint svc_mkt_listings_pkey PRIMARY KEY (id);
alter table public.svc_mkt_listings add constraint svc_mkt_listings_price_check CHECK (((price IS NULL) OR (price >= (0)::numeric)));
alter table public.svc_mkt_listings add constraint svc_mkt_listings_quantity_check CHECK (((quantity IS NULL) OR (quantity >= (0)::numeric)));
alter table public.svc_mkt_listings add constraint svc_mkt_listings_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'pending_review'::text, 'published'::text, 'rejected'::text, 'sold'::text, 'expired'::text, 'hidden'::text])));
alter table public.svc_mkt_reports add constraint svc_mkt_reports_pkey PRIMARY KEY (id);
alter table public.svc_mkt_reports add constraint svc_mkt_reports_reason_code_check CHECK ((reason_code = ANY (ARRAY['fake'::text, 'abuse'::text, 'spam'::text, 'wrong_info'::text, 'price'::text, 'prohibited'::text, 'other'::text])));
alter table public.svc_mkt_reports add constraint svc_mkt_reports_status_check CHECK ((status = ANY (ARRAY['open'::text, 'reviewing'::text, 'resolved'::text, 'dismissed'::text])));
alter table public.svc_mkt_sellers add constraint svc_mkt_sellers_pkey PRIMARY KEY (id);
alter table public.svc_mkt_sellers add constraint svc_mkt_sellers_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'active'::text, 'suspended'::text])));
alter table public.svc_mkt_sellers add constraint svc_mkt_sellers_user_id_key UNIQUE (user_id);
alter table public.svc_notification_templates add constraint svc_notification_templates_pkey PRIMARY KEY (code);
alter table public.svc_push_outbox add constraint svc_push_outbox_pkey PRIMARY KEY (id);
alter table public.svc_push_outbox add constraint svc_push_outbox_status_check CHECK ((status = ANY (ARRAY['queued'::text, 'sending'::text, 'sent'::text, 'failed'::text, 'skipped'::text])));
alter table public.svc_sports_standings add constraint svc_sports_standings_drawn_check CHECK ((drawn >= 0));
alter table public.svc_sports_standings add constraint svc_sports_standings_goals_against_check CHECK ((goals_against >= 0));
alter table public.svc_sports_standings add constraint svc_sports_standings_goals_for_check CHECK ((goals_for >= 0));
alter table public.svc_sports_standings add constraint svc_sports_standings_lost_check CHECK ((lost >= 0));
alter table public.svc_sports_standings add constraint svc_sports_standings_pkey PRIMARY KEY (id);
alter table public.svc_sports_standings add constraint svc_sports_standings_played_check CHECK ((played >= 0));
alter table public.svc_sports_standings add constraint svc_sports_standings_points_check CHECK ((points >= 0));
alter table public.svc_sports_standings add constraint svc_sports_standings_tournament_id_team_id_key UNIQUE (tournament_id, team_id);
alter table public.svc_sports_standings add constraint svc_sports_standings_won_check CHECK ((won >= 0));
alter table public.svc_sports_tournaments add constraint svc_sports_tournaments_pkey PRIMARY KEY (id);
alter table public.svc_sports_tournaments add constraint svc_sports_tournaments_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'active'::text, 'finished'::text, 'cancelled'::text])));
alter table public.svc_commission_settlement_items add constraint svc_commission_settlement_items_commission_id_fkey FOREIGN KEY (commission_id) REFERENCES svc_commissions(id);
alter table public.svc_commission_settlement_items add constraint svc_commission_settlement_items_settlement_id_fkey FOREIGN KEY (settlement_id) REFERENCES svc_commission_settlements(id) ON DELETE CASCADE;
alter table public.svc_commission_settlements add constraint svc_commission_settlements_provider_id_fkey FOREIGN KEY (provider_id) REFERENCES svc_providers(id);
alter table public.svc_community_events add constraint svc_community_events_area_id_fkey FOREIGN KEY (area_id) REFERENCES svc_areas(id);
alter table public.svc_community_events add constraint svc_community_events_governorate_id_fkey FOREIGN KEY (governorate_id) REFERENCES svc_governorates(id);
alter table public.svc_community_events add constraint svc_community_events_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id);
alter table public.svc_mkt_categories add constraint svc_mkt_categories_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES svc_mkt_categories(id);
alter table public.svc_mkt_inquiries add constraint svc_mkt_inquiries_listing_id_fkey FOREIGN KEY (listing_id) REFERENCES svc_mkt_listings(id) ON DELETE CASCADE;
alter table public.svc_mkt_listing_images add constraint svc_mkt_listing_images_listing_id_fkey FOREIGN KEY (listing_id) REFERENCES svc_mkt_listings(id) ON DELETE CASCADE;
alter table public.svc_mkt_listings add constraint svc_mkt_listings_category_id_fkey FOREIGN KEY (category_id) REFERENCES svc_mkt_categories(id);
alter table public.svc_mkt_listings add constraint svc_mkt_listings_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES svc_mkt_sellers(id);
alter table public.svc_mkt_listings add constraint svc_mkt_listings_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id);
alter table public.svc_mkt_reports add constraint svc_mkt_reports_listing_id_fkey FOREIGN KEY (listing_id) REFERENCES svc_mkt_listings(id) ON DELETE CASCADE;
alter table public.svc_mkt_sellers add constraint svc_mkt_sellers_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id);
alter table public.svc_sports_standings add constraint svc_sports_standings_team_id_fkey FOREIGN KEY (team_id) REFERENCES svc_sports_teams(id);
alter table public.svc_sports_standings add constraint svc_sports_standings_tournament_id_fkey FOREIGN KEY (tournament_id) REFERENCES svc_sports_tournaments(id) ON DELETE CASCADE;
alter table public.svc_sports_tournaments add constraint svc_sports_tournaments_village_id_fkey FOREIGN KEY (village_id) REFERENCES svc_villages(id);

CREATE INDEX IF NOT EXISTS svc_commission_settlements_provider_idx ON public.svc_commission_settlements USING btree (provider_id, recorded_at DESC);
CREATE INDEX IF NOT EXISTS svc_commission_settlements_status_idx ON public.svc_commission_settlements USING btree (status);
CREATE INDEX IF NOT EXISTS svc_community_events_time_idx ON public.svc_community_events USING btree (starts_at, status);
CREATE INDEX IF NOT EXISTS svc_community_events_village_idx ON public.svc_community_events USING btree (village_id, status);
CREATE INDEX IF NOT EXISTS svc_mkt_inquiries_listing_idx ON public.svc_mkt_inquiries USING btree (listing_id, created_at DESC);
CREATE INDEX IF NOT EXISTS svc_mkt_listing_images_idx ON public.svc_mkt_listing_images USING btree (listing_id, sort);
CREATE INDEX IF NOT EXISTS svc_mkt_listings_cat_idx ON public.svc_mkt_listings USING btree (category_id, status);
CREATE INDEX IF NOT EXISTS svc_mkt_listings_feed_idx ON public.svc_mkt_listings USING btree (status, publish_at DESC);
CREATE INDEX IF NOT EXISTS svc_push_outbox_status_idx ON public.svc_push_outbox USING btree (status, created_at);
CREATE UNIQUE INDEX IF NOT EXISTS svc_settlement_item_active_uidx ON public.svc_commission_settlement_items USING btree (commission_id) WHERE (status = 'active'::text);
CREATE INDEX IF NOT EXISTS svc_settlement_item_settlement_idx ON public.svc_commission_settlement_items USING btree (settlement_id);
CREATE INDEX IF NOT EXISTS svc_sports_tournaments_village_idx ON public.svc_sports_tournaments USING btree (village_id, status);

CREATE OR REPLACE FUNCTION public.svc_admin_banner_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare bid uuid; old public.svc_banners;
begin
  perform public.svc_require_permission('cms.write');
  if coalesce(btrim(p->>'title'), '') = '' then raise exception 'عنوان البانر مطلوب' using errcode = 'P0001'; end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(p->>'id','') = '' then
    insert into public.svc_banners(title, image_path, link, placement, starts_at, ends_at, is_active, sort, created_by)
    values (p->>'title', p->>'image_path', p->>'link', coalesce(p->>'placement','home_top'),
            nullif(p->>'starts_at','')::timestamptz, nullif(p->>'ends_at','')::timestamptz,
            coalesce((p->>'is_active')::boolean, false), coalesce((p->>'sort')::int, 0), auth.uid())
    returning id into bid;
  else
    bid := (p->>'id')::uuid;
    select * into old from public.svc_banners where id = bid for update;
    if old.id is null then raise exception 'البانر مش موجود' using errcode = 'P0001'; end if;
    update public.svc_banners set
      title = coalesce(p->>'title', title), image_path = coalesce(p->>'image_path', image_path),
      link = coalesce(p->>'link', link), placement = coalesce(p->>'placement', placement),
      starts_at = coalesce(nullif(p->>'starts_at','')::timestamptz, starts_at),
      ends_at = coalesce(nullif(p->>'ends_at','')::timestamptz, ends_at),
      is_active = coalesce((p->>'is_active')::boolean, is_active),
      sort = coalesce((p->>'sort')::int, sort)
     where id = bid;
  end if;
  perform public.svc_audit_write('banner_save', 'banner', bid::text,
    case when old.id is null then null else jsonb_build_object('is_active', old.is_active) end,
    jsonb_build_object('title', p->>'title', 'is_active', coalesce((p->>'is_active')::boolean, false)), p_reason);
  return jsonb_build_object('ok', true, 'id', bid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_banners(p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('cms.write');
  return coalesce((select jsonb_agg(to_jsonb(b) order by b.sort) from (
    select * from public.svc_banners order by sort limit greatest(1, least(500, p_limit))) b), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_cms_page_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid; old public.svc_cms_pages; v_slug text := nullif(btrim(coalesce(p->>'slug','')), '');
begin
  perform public.svc_require_permission('cms.write');
  if v_slug is null or coalesce(btrim(p->>'title_ar'), '') = '' then
    raise exception 'الslug والعنوان مطلوبين' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(p->>'id','') = '' then
    insert into public.svc_cms_pages(slug, title_ar, body, locale, status, publish_at, updated_by)
    values (v_slug, p->>'title_ar', coalesce(p->>'body',''), coalesce(p->>'locale','ar'),
            coalesce(p->>'status','draft'), nullif(p->>'publish_at','')::timestamptz, auth.uid())
    returning id into pid;
  else
    pid := (p->>'id')::uuid;
    select * into old from public.svc_cms_pages where id = pid for update;
    if old.id is null then raise exception 'الصفحة مش موجودة' using errcode = 'P0001'; end if;
    update public.svc_cms_pages set slug = v_slug, title_ar = coalesce(p->>'title_ar', title_ar),
      body = coalesce(p->>'body', body), status = coalesce(p->>'status', status),
      publish_at = coalesce(nullif(p->>'publish_at','')::timestamptz, publish_at),
      updated_by = auth.uid(), updated_at = now()
     where id = pid;
  end if;
  perform public.svc_audit_write('cms_page_save', 'cms_page', pid::text,
    case when old.id is null then null else jsonb_build_object('slug', old.slug, 'status', old.status) end,
    jsonb_build_object('slug', v_slug, 'status', coalesce(p->>'status','draft')), p_reason);
  return jsonb_build_object('ok', true, 'id', pid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_cms_pages(p_status text DEFAULT 'all'::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('cms.write');
  return coalesce((select jsonb_agg(to_jsonb(p) order by p.updated_at desc) from (
    select * from public.svc_cms_pages where (p_status = 'all' or status = p_status)
     order by updated_at desc limit greatest(1, least(500, p_limit))) p), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_collection_record(p_job uuid, p_amount numeric, p_method text, p_reference text DEFAULT NULL::text, p_collected_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare j public.svc_jobs; c public.svc_commissions; cid uuid; amt numeric; at timestamptz; m text;
begin
  perform public.svc_require_permission('finance.collect_review');
  perform set_config('app.reason', coalesce(p_note, ''), true);

  select * into j from public.svc_jobs where id = p_job for update;
  if j.id is null then raise exception 'الشغلانة مش موجودة' using errcode = 'P0001'; end if;
  select * into c from public.svc_commissions where job_id = j.id for update;
  if c.id is null then raise exception 'مفيش عمولة مسجلة على الشغلانة دي' using errcode = 'P0001'; end if;
  if j.status <> 'completed' then raise exception 'تسجيل التحصيل بعد إتمام الشغلانة' using errcode = 'P0001'; end if;
  if public.svc_dispute_open_for(j.id, j.order_id) then
    raise exception 'فيه نزاع مفتوح على الشغلانة — التحصيل موقوف لحد قرار الإدارة' using errcode = 'P0001';
  end if;
  if c.status in ('collected','settled','partially_settled') then
    raise exception 'العمولة مسجلة كمحصّلة بالفعل (%)', c.status using errcode = 'P0001';
  end if;
  if c.status in ('waived','refunded') then
    raise exception 'العمولة حالتها % — رجّعها لمستحقة الأول', c.status using errcode = 'P0001';
  end if;

  m := case when p_method in ('cash','instapay','vodafone_cash','bank_transfer','wallet','other')
            then p_method else null end;
  if m is null then raise exception 'طريقة دفع غير معروفة: %', coalesce(p_method,'-') using errcode = 'P0001'; end if;

  amt := coalesce(p_amount, c.amount);
  if amt <= 0 then raise exception 'المبلغ لازم يكون أكبر من صفر' using errcode = 'P0001'; end if;
  if amt > c.amount then
    raise exception 'الرقم لازم يكون قيمة العمولة المستحقة (%) مش المبلغ المحصّل من العميل. مبلغ العميل بيتسجل في تحصيل المزوّد.',
      c.amount using errcode = 'P0001';
  end if;
  at := coalesce(p_collected_at, now());
  if at > now() then raise exception 'تاريخ التحصيل مش ممكن يكون في المستقبل' using errcode = 'P0001'; end if;

  insert into public.svc_collections(job_id, order_id, provider_id, commission_id, amount, method, reference,
      proof_note, submitted_by, status, reviewed_by, reviewed_at, review_note, is_test, collected_at, source, recorded_by)
  values (j.id, j.order_id, j.provider_id, c.id, amt, m, p_reference, p_note, auth.uid(), 'approved',
          auth.uid(), now(), p_note, j.is_test, at, 'admin', auth.uid())
  returning id into cid;

  update public.svc_commissions set status = 'collected', collected_at = at where id = c.id;

  insert into public.svc_transactions(kind, job_id, order_id, provider_id, amount, direction, method, reference,
      idempotency_key, created_by)
  values ('commission', j.id, j.order_id, j.provider_id, amt, 'in', m, p_reference,
          'collection:' || cid, auth.uid())
  on conflict (idempotency_key) do nothing;

  perform public.svc_audit_write('collection_record', 'commission', c.id::text,
    jsonb_build_object('status', c.status, 'collected_at', c.collected_at),
    jsonb_build_object('status', 'collected', 'collected_at', at, 'amount', amt, 'method', m,
                       'reference', p_reference, 'collection_id', cid), p_note);

  perform public.svc_notify((select p.user_id from public.svc_providers p where p.id = j.provider_id),
    'finance', 'تم تسجيل تحصيل العمولة',
    'الإدارة سجّلت تحصيل عمولة ' || amt || ' جنيه على الشغلانة ' || j.code || '.', j.order_id);

  return jsonb_build_object('ok', true, 'collection_id', cid, 'commission_id', c.id,
    'status', 'collected', 'amount', amt, 'commission_amount', c.amount,
    'collected_at', at, 'job_code', j.code);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_collection_reverse(p_collection uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare col public.svc_collections; com public.svc_commissions;
begin
  perform public.svc_require_permission('finance.settlements');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'سبب العكس مطلوب' using errcode='P0001'; end if;
  select * into col from public.svc_collections where id = p_collection for update;
  if col.id is null then raise exception 'التحصيل مش موجود' using errcode='P0001'; end if;
  if col.status not in ('pending','approved') then
    raise exception 'التحصيل مش قابل للعكس — حالته الحالية: %', col.status using errcode='P0001';
  end if;
  if col.commission_id is not null then
    select * into com from public.svc_commissions where id = col.commission_id for update;
    if com.id is not null then
      if coalesce(com.settled_amount,0) > 0 or com.status in ('settled','partially_settled') then
        raise exception 'العمولة اتسوّت بالفعل — لازم تعكس التسوية الأول' using errcode='P0001';
      end if;
      update public.svc_commissions set status = 'pending', collected_at = null where id = com.id;
    end if;
  end if;
  update public.svc_collections
     set status = 'reversed',
         review_note = coalesce(nullif(review_note,'') || ' | ', '') || 'عكس: ' || p_reason,
         reviewed_by = auth.uid(), reviewed_at = now()
   where id = col.id;
  perform set_config('app.reason', p_reason, true);
  perform public.svc_audit_write('collection_reverse', 'collection', col.id::text,
    jsonb_build_object('status', col.status, 'amount', col.amount),
    jsonb_build_object('status', 'reversed'), p_reason);
  return jsonb_build_object('ok', true, 'collection_id', col.id, 'status', 'reversed',
    'commission_id', col.commission_id, 'commission_status', 'pending');
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_collections(p_status text DEFAULT 'pending'::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('finance.read');
  return coalesce((select jsonb_agg(t order by t.submitted_at desc) from (
    select c.id, c.amount, c.method, c.reference, c.proof_path, c.proof_note, c.status, c.submitted_at,
           c.reviewed_at, c.review_note, c.collected_at, c.source,
           c.submitted_by, (select full_name from public.svc_profiles where user_id = c.submitted_by) as submitted_by_name,
           c.reviewed_by, (select full_name from public.svc_profiles where user_id = c.reviewed_by) as reviewed_by_name,
           j.code as job_code, pr.display_name as provider_name,
           (select cm.amount from public.svc_commissions cm where cm.id = c.commission_id) as commission_amount
      from public.svc_collections c
      join public.svc_jobs j on j.id = c.job_id
      left join public.svc_providers pr on pr.id = c.provider_id
     where (p_status = 'all' or c.status = p_status)
     order by c.submitted_at desc limit greatest(1, least(500, p_limit))) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_commission_due(p_provider uuid DEFAULT NULL::uuid, p_limit integer DEFAULT 200)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare res jsonb; tot jsonb;
begin
  perform public.svc_require_permission('finance.read');
  select coalesce(jsonb_agg(t order by t.created_at desc), '[]'::jsonb) into res from (
    select c.id, c.job_id, c.order_id, c.provider_id, pr.display_name as provider_name, j.code as job_code,
           c.base_amount, c.amount, c.settled_amount, (c.amount - c.settled_amount) as outstanding,
           c.status, c.collected_at, c.created_at
      from public.svc_commissions c
      left join public.svc_providers pr on pr.id = c.provider_id
      left join public.svc_jobs j on j.id = c.job_id
     where c.status in ('collected','partially_settled')
       and (p_provider is null or c.provider_id = p_provider)
     order by c.created_at desc limit greatest(1, least(1000, p_limit))) t;
  select coalesce(jsonb_agg(u), '[]'::jsonb) into tot from (
    select c.provider_id, pr.display_name as provider_name,
           sum(c.amount) as due_total, sum(c.settled_amount) as settled_total,
           sum(c.amount - c.settled_amount) as outstanding_total, count(*) as items
      from public.svc_commissions c left join public.svc_providers pr on pr.id = c.provider_id
     where c.status in ('collected','partially_settled')
       and (p_provider is null or c.provider_id = p_provider)
     group by c.provider_id, pr.display_name) u;
  return jsonb_build_object('items', res, 'by_provider', tot);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_commission_settle(p_provider uuid, p_commission_ids uuid[] DEFAULT NULL::uuid[], p_method text DEFAULT 'manual'::text, p_reference text DEFAULT NULL::text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare sid uuid; sno text; total numeric := 0; cnt int := 0; ids uuid[] := '{}'; r record; pr public.svc_providers;
begin
  perform public.svc_require_permission('finance.settlements');
  if p_method not in ('manual','gateway') then raise exception 'نوع الدفع لازم manual أو gateway' using errcode = 'P0001'; end if;
  if p_method = 'gateway' and coalesce(btrim(p_reference), '') = '' then
    raise exception 'تسوية البوابة لازم يكون معاها مرجع العملية' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, p_note, ''), true);
  select * into pr from public.svc_providers where id = p_provider;
  if pr.id is null then raise exception 'المزوّد مش موجود' using errcode = 'P0001'; end if;

  for r in
    select c.* from public.svc_commissions c
     where c.provider_id = p_provider
       and c.status in ('collected','partially_settled')
       and c.amount > c.settled_amount
       and (p_commission_ids is null or c.id = any(p_commission_ids))
       and not exists (select 1 from public.svc_disputes d where d.status = 'open' and (d.job_id = c.job_id or d.order_id = c.order_id))
     order by c.created_at
     for update
  loop
    total := total + (r.amount - r.settled_amount);
    cnt := cnt + 1;
    ids := ids || r.id;
  end loop;
  if cnt = 0 then
    if exists (select 1 from public.svc_commissions c where c.provider_id = p_provider
                and c.status in ('collected','partially_settled') and c.amount > c.settled_amount) then
      raise exception 'كل العمولات المستحقة موقوفة بسبب نزاع مفتوح — التسوية بتتفك بعد قرار الإدارة' using errcode = 'P0001';
    end if;
    raise exception 'مفيش عمولات محصّلة مستحقة للمزوّد ده' using errcode = 'P0001';
  end if;

  sno := 'ST-' || to_char(now(), 'YYMMDD') || '-' || substr(md5(random()::text), 1, 6);
  insert into public.svc_commission_settlements(settlement_no, provider_id, amount, method, reference, note, is_test)
  values (sno, p_provider, total, p_method, p_reference, p_note, pr.is_test)
  returning id into sid;

  insert into public.svc_commission_settlement_items(settlement_id, commission_id, amount)
  select sid, c.id, c.amount - c.settled_amount from public.svc_commissions c where c.id = any(ids);

  update public.svc_commissions c
     set settled_amount = c.amount,
         status = 'settled',
         settled_at = now()
   where c.id = any(ids);

  perform public.svc_audit_write('commission_settle', 'commission_settlement', sid::text, null,
    jsonb_build_object('provider_id', p_provider, 'amount', total, 'items', cnt, 'method', p_method,
                       'reference', p_reference, 'settlement_no', sno), coalesce(p_reason, p_note));

  perform public.svc_notify(pr.user_id, 'finance', 'تم تسوية حساب العمولة',
    'اتسجلت تسوية ' || sno || ' بمبلغ ' || total || ' جنيه (' || cnt || ' عمولة).', null);

  return jsonb_build_object('ok', true, 'settlement_id', sid, 'settlement_no', sno, 'amount', total,
    'items', cnt, 'method', p_method, 'status', 'recorded');
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_commission_settlement_reverse(p_settlement uuid, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_commission_settlements; cnt int := 0;
begin
  perform public.svc_require_permission('finance.settlements');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'السبب مطلوب' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_reason, true);
  select * into s from public.svc_commission_settlements where id = p_settlement for update;
  if s.id is null then raise exception 'التسوية مش موجودة' using errcode = 'P0001'; end if;
  if s.status = 'reversed' then raise exception 'التسوية معكوسة بالفعل' using errcode = 'P0001'; end if;

  update public.svc_commission_settlement_items set status = 'reversed' where settlement_id = s.id and status = 'active';
  get diagnostics cnt = row_count;

  update public.svc_commissions c
     set settled_amount = 0, status = 'collected', settled_at = null
   where c.id in (select i.commission_id from public.svc_commission_settlement_items i where i.settlement_id = s.id);

  update public.svc_commission_settlements
     set status = 'reversed', updated_at = now(), note = coalesce(note, '') || ' | عكس: ' || p_reason
   where id = s.id;

  perform public.svc_audit_write('commission_settlement_reverse', 'commission_settlement', s.id::text,
    jsonb_build_object('status', s.status, 'amount', s.amount),
    jsonb_build_object('status', 'reversed', 'items', cnt), p_reason);

  return jsonb_build_object('ok', true, 'settlement_id', s.id, 'status', 'reversed', 'items', cnt);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_commission_settlements(p_provider uuid DEFAULT NULL::uuid, p_status text DEFAULT NULL::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('finance.read');
  return coalesce((select jsonb_agg(t order by t.recorded_at desc) from (
    select s.id, s.settlement_no, s.provider_id, pr.display_name as provider_name, s.amount, s.method,
           s.reference, s.gateway, s.gateway_ref, s.status, s.recorded_at, s.confirmed_at, s.note,
           (select count(*) from public.svc_commission_settlement_items i where i.settlement_id = s.id and i.status = 'active') as items
      from public.svc_commission_settlements s left join public.svc_providers pr on pr.id = s.provider_id
     where (p_provider is null or s.provider_id = p_provider)
       and (p_status is null or s.status = p_status)
     order by s.recorded_at desc limit greatest(1, least(500, p_limit))) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_commission_status(p_id uuid, p_status text, p_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare c public.svc_commissions;
begin
  perform public.svc_require_permission('finance.settings');
  if coalesce(btrim(p_note), '') = '' then raise exception 'السبب مطلوب' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_note, true);
  select * into c from public.svc_commissions where id = p_id for update;
  if c.id is null then raise exception 'العمولة مش موجودة' using errcode = 'P0001'; end if;
  if p_status not in ('waived','collected','pending') then
    raise exception 'حالة غير مسموحة: % (المسموح: waived / collected / pending)', p_status using errcode = 'P0001';
  end if;
  if c.status in ('settled','partially_settled') and p_status <> 'collected' then
    raise exception 'العمولة اتسوّت — لازم عكس التسوية الأول' using errcode = 'P0001';
  end if;
  if p_status = 'waived' and c.status = 'waived' then
    raise exception 'العمولة معفاة بالفعل' using errcode = 'P0001';
  end if;
  if p_status in ('collected','pending') and c.status <> 'waived' then
    raise exception 'الإرجاع لمستحقة بيكون للعمولات المعفاة بس (الحالة الحالية %)', c.status using errcode = 'P0001';
  end if;

  update public.svc_commissions set status = p_status where id = c.id;

  perform public.svc_audit_write('commission_status', 'commission', c.id::text,
    jsonb_build_object('status', c.status), jsonb_build_object('status', p_status, 'note', p_note), p_note);

  if p_status = 'waived' then
    perform public.svc_notify((select p.user_id from public.svc_providers p where p.id = c.provider_id),
      'finance', 'تم إعفاء عمولة', 'الإدارة أعفت عمولة قيمتها ' || c.amount || ' جنيه.', c.order_id);
  end if;

  return jsonb_build_object('ok', true, 'id', c.id, 'from', c.status, 'status', p_status, 'amount', c.amount);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_community_events(p_status text DEFAULT 'all'::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('community.read');
  return coalesce((select jsonb_agg(to_jsonb(t) order by t.starts_at desc) from (
    select * from public.svc_community_events
     where (p_status = 'all' or status = p_status)
     order by starts_at desc limit greatest(1, least(500, p_limit))) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_doc_request(p_provider uuid, p_kind text, p_note text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pr public.svc_providers; did uuid; old text;
begin
  perform public.svc_require_permission('users.verify');
  if coalesce(btrim(p_note), '') = '' then raise exception 'وضّح المستند المطلوب' using errcode = 'P0001'; end if;
  perform set_config('app.reason', coalesce(p_reason, p_note), true);
  select * into pr from public.svc_providers where id = p_provider for update;
  if pr.id is null then raise exception 'المزوّد مش موجود' using errcode = 'P0001'; end if;
  if p_kind not in ('id_front','id_back','selfie','reference','license','certificate','commercial_register',
                    'address_proof','medical_license','lawyer_license','security_license','vet_license') then
    raise exception 'نوع مستند غير معروف: %', p_kind using errcode = 'P0001';
  end if;
  old := pr.verification_status;
  insert into public.svc_provider_docs(provider_id, kind, file_path, status, note, is_test)
  values (pr.id, p_kind, null, 'requested', p_note, pr.is_test)
  returning id into did;
  if pr.verification_status in ('draft','pending','rejected') then
    update public.svc_providers set verification_status = 'needs_docs' where id = pr.id;
  end if;
  perform public.svc_audit_write('provider_doc_request', 'provider', pr.id::text,
    jsonb_build_object('verification_status', old),
    jsonb_build_object('verification_status', 'needs_docs', 'doc_id', did, 'kind', p_kind, 'note', p_note),
    coalesce(p_reason, p_note));
  perform public.svc_notify(pr.user_id, 'admin', 'مستندات إضافية مطلوبة',
    'الإدارة طلبت مستند إضافي (' || p_kind || '): ' || p_note, null);
  return jsonb_build_object('ok', true, 'doc_id', did, 'provider_id', pr.id, 'status', 'requested',
    'verification_status', (select verification_status from public.svc_providers where id = pr.id));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_event_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare eid uuid; old public.svc_community_events;
begin
  perform public.svc_require_permission('community.write');
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(btrim(p->>'title'), '') = '' then raise exception 'عنوان الفعالية مطلوب' using errcode = 'P0001'; end if;
  if (p->>'id') is null or p->>'id' = '' then
    if nullif(p->>'starts_at','') is null then raise exception 'موعد الفعالية مطلوب' using errcode = 'P0001'; end if;
    insert into public.svc_community_events(title, body, kind, governorate_id, area_id, village_id, starts_at, ends_at,
        venue, lat, lng, organizer_name, contact_phone, seats, status, created_by)
    values (p->>'title', p->>'body', coalesce(p->>'kind','community'),
            nullif(p->>'governorate_id','')::uuid, nullif(p->>'area_id','')::uuid, nullif(p->>'village_id','')::uuid,
            (p->>'starts_at')::timestamptz, nullif(p->>'ends_at','')::timestamptz, p->>'venue',
            nullif(p->>'lat','')::numeric, nullif(p->>'lng','')::numeric, p->>'organizer_name',
            p->>'contact_phone', nullif(p->>'seats','')::int, coalesce(p->>'status','draft'), auth.uid())
    returning id into eid;
  else
    eid := (p->>'id')::uuid;
    select * into old from public.svc_community_events where id = eid for update;
    if old.id is null then raise exception 'الفعالية مش موجودة' using errcode = 'P0001'; end if;
    update public.svc_community_events set
      title = coalesce(p->>'title', title), body = coalesce(p->>'body', body), kind = coalesce(p->>'kind', kind),
      village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
      starts_at = coalesce(nullif(p->>'starts_at','')::timestamptz, starts_at),
      ends_at = coalesce(nullif(p->>'ends_at','')::timestamptz, ends_at),
      venue = coalesce(p->>'venue', venue), organizer_name = coalesce(p->>'organizer_name', organizer_name),
      contact_phone = coalesce(p->>'contact_phone', contact_phone),
      seats = coalesce(nullif(p->>'seats','')::int, seats),
      status = coalesce(p->>'status', status), updated_at = now()
     where id = eid;
  end if;
  perform public.svc_audit_write('event_save', 'community_event', eid::text,
    case when old.id is null then null else jsonb_build_object('title', old.title, 'status', old.status) end,
    jsonb_build_object('title', p->>'title', 'status', coalesce(p->>'status','draft')), p_reason);
  return jsonb_build_object('ok', true, 'id', eid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_export(p_kind text, p_from date DEFAULT NULL::date, p_to date DEFAULT NULL::date)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare out text;
begin
  if p_kind = 'orders' then
    perform public.svc_require_permission('orders.read');
    select 'code,status,mode,created_at,village,service,agreed_price,final_price' || chr(10) ||
           coalesce(string_agg(concat_ws(',', code, status, mode, created_at::date::text, coalesce(village_name,''),
             coalesce(service_name,''), coalesce(agreed_price::text,''), coalesce(final_price::text,'')), chr(10)), '')
      into out
      from (select o.code, o.status, o.mode, o.created_at, o.agreed_price, o.final_price,
                   (select name_ar from public.svc_villages where id = o.village_id) as village_name,
                   (select name_ar from public.svc_services where id = o.service_id) as service_name
              from public.svc_orders o
             where (p_from is null or o.created_at::date >= p_from)
               and (p_to is null or o.created_at::date <= p_to)
             order by o.created_at) x;
  elsif p_kind = 'commissions' then
    perform public.svc_require_permission('finance.read');
    select 'job_code,base_amount,rate,amount,settled_amount,status,collected_at' || chr(10) ||
           coalesce(string_agg(concat_ws(',', coalesce(job_code,''), base_amount, rate, amount, settled_amount,
             status, coalesce(collected_at::date::text,'')), chr(10)), '')
      into out
      from (select c.base_amount, c.rate, c.amount, c.settled_amount, c.status, c.collected_at,
                   (select code from public.svc_jobs where id = c.job_id) as job_code
              from public.svc_commissions c
             where (p_from is null or c.created_at::date >= p_from)
               and (p_to is null or c.created_at::date <= p_to)
             order by c.created_at) x;
  elsif p_kind = 'settlements' then
    perform public.svc_require_permission('finance.read');
    select 'settlement_no,provider,amount,method,reference,status,recorded_at' || chr(10) ||
           coalesce(string_agg(concat_ws(',', settlement_no, coalesce(provider_name,''), amount, method,
             coalesce(reference,''), status, recorded_at::date::text), chr(10)), '')
      into out
      from (select s.settlement_no, s.amount, s.method, s.reference, s.status, s.recorded_at,
                   (select display_name from public.svc_providers where id = s.provider_id) as provider_name
              from public.svc_commission_settlements s
             where (p_from is null or s.recorded_at::date >= p_from)
               and (p_to is null or s.recorded_at::date <= p_to)
             order by s.recorded_at) x;
  elsif p_kind = 'collections' then
    perform public.svc_require_permission('finance.read');
    select 'job_code,amount,method,source,status,collected_at' || chr(10) ||
           coalesce(string_agg(concat_ws(',', coalesce(job_code,''), amount, method, source, status,
             coalesce(collected_at::date::text,'')), chr(10)), '')
      into out
      from (select c.amount, c.method, c.source, c.status, c.collected_at,
                   (select code from public.svc_jobs where id = c.job_id) as job_code
              from public.svc_collections c
             where (p_from is null or c.submitted_at::date >= p_from)
               and (p_to is null or c.submitted_at::date <= p_to)
             order by c.submitted_at) x;
  else
    raise exception 'نوع تصدير غير معروف: % (orders / commissions / settlements / collections)', p_kind using errcode = 'P0001';
  end if;
  return out;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_faq_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare fid uuid;
begin
  perform public.svc_require_permission('cms.write');
  if coalesce(btrim(p->>'question_ar'), '') = '' or coalesce(btrim(p->>'answer_ar'), '') = '' then
    raise exception 'السؤال والجواب مطلوبين' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(p->>'id','') = '' then
    insert into public.svc_faqs(question_ar, answer_ar, category, sort, is_active)
    values (p->>'question_ar', p->>'answer_ar', p->>'category', coalesce((p->>'sort')::int, 0),
            coalesce((p->>'is_active')::boolean, true))
    returning id into fid;
  else
    fid := (p->>'id')::uuid;
    if not exists (select 1 from public.svc_faqs where id = fid) then raise exception 'السؤال مش موجود' using errcode = 'P0001'; end if;
    update public.svc_faqs set question_ar = coalesce(p->>'question_ar', question_ar),
      answer_ar = coalesce(p->>'answer_ar', answer_ar), category = coalesce(p->>'category', category),
      sort = coalesce((p->>'sort')::int, sort), is_active = coalesce((p->>'is_active')::boolean, is_active)
     where id = fid;
  end if;
  perform public.svc_audit_write('faq_save', 'faq', fid::text, null,
    jsonb_build_object('question', p->>'question_ar', 'is_active', coalesce((p->>'is_active')::boolean, true)), p_reason);
  return jsonb_build_object('ok', true, 'id', fid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_faqs(p_limit integer DEFAULT 200)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('cms.write');
  return coalesce((select jsonb_agg(to_jsonb(f) order by f.sort) from (
    select * from public.svc_faqs order by sort limit greatest(1, least(500, p_limit))) f), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_feature_flag_set(p_key text, p_enabled boolean, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare f public.svc_feature_flags;
begin
  perform public.svc_require_permission('settings.write');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'سبب تغيير السويتش مطلوب' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_reason, true);
  select * into f from public.svc_feature_flags where key = p_key for update;
  if f.key is null then raise exception 'سويتش غير معروف: %', p_key using errcode = 'P0001'; end if;
  update public.svc_feature_flags set is_enabled = p_enabled, updated_by = auth.uid(), updated_at = now() where key = p_key;
  perform public.svc_audit_write('feature_flag_set', 'feature_flag', p_key,
    jsonb_build_object('is_enabled', f.is_enabled), jsonb_build_object('is_enabled', p_enabled), p_reason);
  return jsonb_build_object('ok', true, 'key', p_key, 'is_enabled', p_enabled);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_feature_flags()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('settings.read');
  return coalesce((select jsonb_agg(to_jsonb(f) order by f.key) from public.svc_feature_flags f), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_local_posts(p_status text DEFAULT 'all'::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('community.read');
  return coalesce((select jsonb_agg(t order by t.created_at desc) from (
    select p.id, p.kind, p.title, p.status, p.audience_scope, p.publish_at, p.expires_at, p.is_pinned,
           p.notified_at, p.created_at, p.updated_at, p.review_note,
           (p.status = 'published' and coalesce(p.publish_at, p.created_at) > now()) as is_scheduled,
           (select name_ar from public.svc_villages where id = p.village_id) as village_name
      from public.svc_local_posts p
     where (p_status = 'all' or p.status = p_status)
     order by p.created_at desc limit greatest(1, least(500, p_limit))) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_mkt_category_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare cid uuid;
begin
  perform public.svc_require_permission('catalog.write');
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(btrim(p->>'name_ar'), '') = '' or coalesce(btrim(p->>'slug'), '') = '' then
    raise exception 'الاسم والslug مطلوبين' using errcode = 'P0001';
  end if;
  insert into public.svc_mkt_categories(slug, name_ar, parent_id, icon, sort, is_active)
  values (p->>'slug', p->>'name_ar', nullif(p->>'parent_id','')::uuid, p->>'icon',
          coalesce((p->>'sort')::int, 0), coalesce((p->>'is_active')::boolean, true))
  on conflict (slug) do update set name_ar = excluded.name_ar, parent_id = excluded.parent_id,
    icon = excluded.icon, sort = excluded.sort, is_active = excluded.is_active
  returning id into cid;
  return jsonb_build_object('ok', true, 'id', cid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_mkt_listing_set_status(p_listing uuid, p_status text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare l public.svc_mkt_listings;
begin
  perform public.svc_require_permission('moderation.content');
  if p_status not in ('draft','pending_review','published','rejected','sold','expired','hidden') then
    raise exception 'حالة غير مسموحة' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, p_note, ''), true);
  select * into l from public.svc_mkt_listings where id = p_listing for update;
  if l.id is null then raise exception 'الإعلان مش موجود' using errcode = 'P0001'; end if;
  update public.svc_mkt_listings set status = p_status, updated_at = now() where id = l.id;
  perform public.svc_audit_write('mkt_listing_status', 'mkt_listing', l.id::text,
    jsonb_build_object('status', l.status), jsonb_build_object('status', p_status, 'note', p_note), coalesce(p_reason, p_note));
  perform public.svc_notify((select s.user_id from public.svc_mkt_sellers s where s.id = l.seller_id),
    'marketplace', 'تحديث حالة إعلانك', 'حالة إعلانك بقت: ' || p_status, null);
  return jsonb_build_object('ok', true, 'id', l.id, 'status', p_status);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_mkt_listings(p_status text DEFAULT 'all'::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('moderation.content');
  return coalesce((select jsonb_agg(t order by t.created_at desc) from (
    select l.id, l.title, l.status, l.price, l.condition, l.created_at, l.seller_id,
           s.display_name as seller_name, (select name_ar from public.svc_mkt_categories where id = l.category_id) as category_name
      from public.svc_mkt_listings l left join public.svc_mkt_sellers s on s.id = l.seller_id
     where (p_status = 'all' or l.status = p_status)
     order by l.created_at desc limit greatest(1, least(500, p_limit))) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_mkt_seller_set(p_seller uuid, p_status text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_mkt_sellers;
begin
  perform public.svc_require_permission('moderation.content');
  if p_status not in ('pending','active','suspended') then raise exception 'حالة غير مسموحة' using errcode = 'P0001'; end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  select * into s from public.svc_mkt_sellers where id = p_seller for update;
  if s.id is null then raise exception 'البائع مش موجود' using errcode = 'P0001'; end if;
  update public.svc_mkt_sellers set status = p_status, updated_at = now() where id = s.id;
  perform public.svc_audit_write('mkt_seller_status', 'mkt_seller', s.id::text,
    jsonb_build_object('status', s.status), jsonb_build_object('status', p_status), p_reason);
  return jsonb_build_object('ok', true, 'id', s.id, 'status', p_status);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_notify_template(p_audience jsonb, p_code text, p_vars jsonb DEFAULT '{}'::jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare t public.svc_notification_templates; v_title text; v_body text; k text; v text;
begin
  perform public.svc_require_permission('notifications.send');
  select * into t from public.svc_notification_templates where svc_notification_templates.code = p_code;
  if t.code is null then raise exception 'القالب مش موجود: %', p_code using errcode = 'P0001'; end if;
  if not t.is_active then raise exception 'القالب موقوف: %', p_code using errcode = 'P0001'; end if;
  v_title := t.title; v_body := t.body;
  for k, v in select * from jsonb_each_text(coalesce(p_vars, '{}'::jsonb)) loop
    v_title := replace(v_title, '{{' || k || '}}', v);
    v_body := replace(v_body, '{{' || k || '}}', v);
  end loop;
  return public.svc_admin_notify(p_audience, v_title, v_body, coalesce(p_reason, 'قالب: ' || p_code));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_orders(p_status text DEFAULT 'all'::text, p_limit integer DEFAULT 100, p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_admin();
  return coalesce((select jsonb_agg(x order by x.created_at desc) from (
    select o.id, o.code, o.status, o.mode, o.description, o.agreed_price, o.final_price, o.created_at, o.is_test,
           o.village_id, (select name_ar from public.svc_villages where id = o.village_id) as village_name,
           (select name_ar from public.svc_services where id = o.service_id) as service_name,
           (select display_name from public.svc_providers where id = o.provider_id) as provider_name,
           (select full_name from public.svc_profiles where user_id = o.resident_id) as resident_name
      from public.svc_orders o
     where (p_status = 'all' or o.status = p_status)
       and (p_village is null or o.village_id = p_village)
     order by o.created_at desc limit greatest(1, least(500, p_limit))) x), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_push_outbox(p_status text DEFAULT 'queued'::text, p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('notifications.send');
  return coalesce((select jsonb_agg(to_jsonb(x) order by x.created_at desc) from (
    select * from public.svc_push_outbox
     where (p_status = 'all' or status = p_status)
     order by created_at desc limit greatest(1, least(500, p_limit))) x), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_report_escalate(p_id uuid, p_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_reports;
begin
  perform public.svc_require_permission('moderation.reports');
  if coalesce(btrim(p_note), '') = '' then raise exception 'سبب التصعيد مطلوب' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_note, true);
  select * into r from public.svc_reports where id = p_id for update;
  if r.id is null then raise exception 'البلاغ مش موجود' using errcode = 'P0001'; end if;
  if r.status in ('resolved','dismissed') then raise exception 'البلاغ مقفول (%)', r.status using errcode = 'P0001'; end if;
  update public.svc_reports set status = 'escalated', handled_by = auth.uid(), handled_at = now(),
         action_note = p_note where id = r.id;
  perform public.svc_audit_write('report_escalate', 'report', r.id::text,
    jsonb_build_object('status', r.status), jsonb_build_object('status', 'escalated', 'note', p_note), p_note);
  return jsonb_build_object('ok', true, 'id', r.id, 'status', 'escalated');
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_report_reply(p_id uuid, p_body text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_reports; nid uuid;
begin
  perform public.svc_require_permission('moderation.reports');
  if coalesce(btrim(p_body), '') = '' then raise exception 'نص الرد مطلوب' using errcode = 'P0001'; end if;
  perform set_config('app.reason', left(p_body, 200), true);
  select * into r from public.svc_reports where id = p_id for update;
  if r.id is null then raise exception 'البلاغ مش موجود' using errcode = 'P0001'; end if;
  insert into public.svc_notifications(user_id, kind, title, body, link)
  values (r.reporter_id, 'admin', 'رد الإدارة على بلاغك', p_body, '/reports/' || r.id::text)
  returning id into nid;
  perform public.svc_audit_write('report_reply', 'report', r.id::text, null,
    jsonb_build_object('notification_id', nid, 'body', p_body), left(p_body, 200));
  return jsonb_build_object('ok', true, 'notification_id', nid, 'reporter_id', r.reporter_id);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_report_resolve(p_id uuid, p_status text, p_note text DEFAULT NULL::text, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare r public.svc_reports;
begin
  perform public.svc_require_permission('moderation.reports');
  perform set_config('app.reason', coalesce(p_reason, p_note, ''), true);
  if p_status not in ('in_review','reviewing','escalated','resolved','dismissed') then
    raise exception 'حالة غير مسموحة: % (المسموح: in_review / reviewing / escalated / resolved / dismissed)', p_status using errcode = 'P0001';
  end if;
  select * into r from public.svc_reports where id = p_id for update;
  if r.id is null then raise exception 'البلاغ مش موجود' using errcode = 'P0001'; end if;
  if r.status in ('resolved','dismissed') and p_status not in ('resolved','dismissed') then
    raise exception 'البلاغ مقفول (%) — مينفعش يترجع مفتوح', r.status using errcode = 'P0001';
  end if;
  update public.svc_reports set status = p_status, handled_by = auth.uid(), handled_at = now(),
         action_note = coalesce(p_note, action_note)
   where id = r.id;
  perform public.svc_audit_write('report_status', 'report', r.id::text,
    jsonb_build_object('status', r.status, 'note', r.action_note),
    jsonb_build_object('status', p_status, 'note', p_note), coalesce(p_reason, p_note));
  if p_status in ('resolved','dismissed') then
    perform public.svc_notify(r.reporter_id, 'admin', 'تم إغلاق بلاغك',
      coalesce(p_note, 'الإدارة راجعت البلاغ وقفلته.'), null);
  end if;
  return jsonb_build_object('ok', true, 'id', r.id, 'from', r.status, 'status', p_status);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_review_moderate(p_review uuid, p_hide boolean, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare rv public.svc_reviews; puid uuid;
begin
  perform public.svc_require_permission('moderation.content');
  if coalesce(btrim(p_reason), '') = '' then raise exception 'سبب الإخفاء/الإظهار مطلوب' using errcode = 'P0001'; end if;
  perform set_config('app.reason', p_reason, true);
  select * into rv from public.svc_reviews where id = p_review for update;
  if rv.id is null then raise exception 'التقييم مش موجود' using errcode = 'P0001'; end if;
  if rv.is_hidden = p_hide then
    return jsonb_build_object('ok', true, 'id', rv.id, 'hidden', p_hide, 'changed', false);
  end if;
  update public.svc_reviews set is_hidden = p_hide where id = rv.id;
  perform public.svc_audit_write(case when p_hide then 'review_hide' else 'review_show' end, 'review', rv.id::text,
    jsonb_build_object('is_hidden', rv.is_hidden), jsonb_build_object('is_hidden', p_hide), p_reason);
  select user_id into puid from public.svc_providers where id = rv.provider_id;
  if p_hide and puid is not null then
    perform public.svc_notify(puid, 'admin', 'تم إخفاء تقييم', 'الإدارة أخفت تقييم على حسابك بعد المراجعة.', null);
  end if;
  return jsonb_build_object('ok', true, 'id', rv.id, 'hidden', p_hide, 'changed', true);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_standing_set(p_tournament uuid, p_team uuid, p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare sid uuid;
begin
  perform public.svc_require_permission('community.write');
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if not exists (select 1 from public.svc_sports_tournaments where id = p_tournament) then
    raise exception 'البطولة مش موجودة' using errcode = 'P0001';
  end if;
  insert into public.svc_sports_standings(tournament_id, team_id, played, won, drawn, lost, goals_for, goals_against, points)
  values (p_tournament, p_team, coalesce((p->>'played')::int,0), coalesce((p->>'won')::int,0),
          coalesce((p->>'drawn')::int,0), coalesce((p->>'lost')::int,0),
          coalesce((p->>'goals_for')::int,0), coalesce((p->>'goals_against')::int,0), coalesce((p->>'points')::int,0))
  on conflict (tournament_id, team_id) do update set
    played = excluded.played, won = excluded.won, drawn = excluded.drawn, lost = excluded.lost,
    goals_for = excluded.goals_for, goals_against = excluded.goals_against, points = excluded.points, updated_at = now()
  returning id into sid;
  perform public.svc_audit_write('standing_set', 'sports_standing', sid::text, null, p, p_reason);
  return jsonb_build_object('ok', true, 'id', sid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_template_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_code text := nullif(btrim(coalesce(p->>'code','')), ''); t public.svc_notification_templates;
begin
  perform public.svc_require_permission('notifications.send');
  if v_code is null then raise exception 'كود القالب مطلوب' using errcode = 'P0001'; end if;
  if coalesce(btrim(p->>'title'),'') = '' or coalesce(btrim(p->>'body'),'') = '' then
    raise exception 'عنوان ونص القالب مطلوبين' using errcode = 'P0001';
  end if;
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  select * into t from public.svc_notification_templates where svc_notification_templates.code = v_code for update;
  insert into public.svc_notification_templates(code, title, body, kind, is_active, updated_by)
  values (v_code, p->>'title', p->>'body', coalesce(p->>'kind','admin'), coalesce((p->>'is_active')::boolean, true), auth.uid())
  on conflict (code) do update set title = excluded.title, body = excluded.body, kind = excluded.kind,
    is_active = excluded.is_active, updated_by = auth.uid(), updated_at = now();
  perform public.svc_audit_write('template_save', 'notification_template', v_code,
    case when t.code is null then null else jsonb_build_object('title', t.title, 'body', t.body, 'is_active', t.is_active) end,
    jsonb_build_object('title', p->>'title', 'body', p->>'body', 'is_active', coalesce((p->>'is_active')::boolean, true)), p_reason);
  return jsonb_build_object('ok', true, 'code', v_code);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_templates()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('notifications.send');
  return coalesce((select jsonb_agg(to_jsonb(t) order by t.code) from public.svc_notification_templates t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_tournament_save(p jsonb, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare tid uuid; old public.svc_sports_tournaments;
begin
  perform public.svc_require_permission('community.write');
  perform set_config('app.reason', coalesce(p_reason, ''), true);
  if coalesce(btrim(p->>'name'), '') = '' then raise exception 'اسم البطولة مطلوب' using errcode = 'P0001'; end if;
  if (p->>'id') is null or p->>'id' = '' then
    insert into public.svc_sports_tournaments(name, sport, village_id, starts_on, ends_on, status, notes, created_by)
    values (p->>'name', coalesce(p->>'sport','football'), nullif(p->>'village_id','')::uuid,
            nullif(p->>'starts_on','')::date, nullif(p->>'ends_on','')::date,
            coalesce(p->>'status','draft'), p->>'notes', auth.uid())
    returning id into tid;
  else
    tid := (p->>'id')::uuid;
    select * into old from public.svc_sports_tournaments where id = tid for update;
    if old.id is null then raise exception 'البطولة مش موجودة' using errcode = 'P0001'; end if;
    update public.svc_sports_tournaments set
      name = coalesce(p->>'name', name), sport = coalesce(p->>'sport', sport),
      village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
      starts_on = coalesce(nullif(p->>'starts_on','')::date, starts_on),
      ends_on = coalesce(nullif(p->>'ends_on','')::date, ends_on),
      status = coalesce(p->>'status', status), notes = coalesce(p->>'notes', notes), updated_at = now()
     where id = tid;
  end if;
  perform public.svc_audit_write('tournament_save', 'sports_tournament', tid::text,
    case when old.id is null then null else jsonb_build_object('name', old.name, 'status', old.status) end,
    jsonb_build_object('name', p->>'name', 'status', coalesce(p->>'status','draft')), p_reason);
  return jsonb_build_object('ok', true, 'id', tid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_admin_tournaments(p_limit integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  perform public.svc_require_permission('community.read');
  return coalesce((select jsonb_agg(to_jsonb(t) order by t.created_at desc) from (
    select * from public.svc_sports_tournaments order by created_at desc limit greatest(1, least(500, p_limit))) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_audit_row()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare rid text; b jsonb; a jsonb; reason text := nullif(btrim(coalesce(current_setting('app.reason', true), '')), '');
begin
  if tg_op = 'DELETE' then rid := to_jsonb(old) ->> 'id'; else rid := to_jsonb(new) ->> 'id'; end if;
  if tg_op = 'INSERT' then
    a := public.svc_mask_pii(to_jsonb(new));
  elsif tg_op = 'UPDATE' then
    select jsonb_object_agg(n.k, n.v) into a from jsonb_each(to_jsonb(new)) n(k, v)
     where to_jsonb(old) -> n.k is distinct from n.v;
    select jsonb_object_agg(o.k, o.v) into b from jsonb_each(to_jsonb(old)) o(k, v)
     where to_jsonb(new) -> o.k is distinct from o.v;
    a := public.svc_mask_pii(a); b := public.svc_mask_pii(b);
  else
    b := public.svc_mask_pii(to_jsonb(old));
  end if;
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), lower(tg_op) || ':' || tg_table_name, tg_table_name, rid,
          jsonb_strip_nulls(jsonb_build_object('op', tg_op, 'at', now(), 'before', b, 'after', a, 'reason', reason)));
  if tg_op = 'DELETE' then return old; end if;
  return new;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_audit_write(p_action text, p_entity text, p_entity_id text, p_before jsonb DEFAULT NULL::jsonb, p_after jsonb DEFAULT NULL::jsonb, p_reason text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  insert into public.svc_audit(actor, action, entity, entity_id, meta)
  values (auth.uid(), p_action, p_entity, p_entity_id,
          jsonb_strip_nulls(jsonb_build_object(
            'before', public.svc_mask_pii(p_before),
            'after',  public.svc_mask_pii(p_after),
            'reason', nullif(btrim(coalesce(p_reason, '')), ''))));
$function$;

CREATE OR REPLACE FUNCTION public.svc_banners_active(p_placement text DEFAULT 'home_top'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', b.id, 'title', b.title, 'image_path', b.image_path,
      'link', b.link, 'sort', b.sort) order by b.sort)
    from public.svc_banners b
   where b.is_active and b.placement = p_placement
     and (b.starts_at is null or b.starts_at <= now())
     and (b.ends_at is null or b.ends_at > now())), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_cms_page(p_slug text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pg public.svc_cms_pages;
begin
  select * into pg from public.svc_cms_pages where slug = p_slug;
  if pg.id is null then raise exception 'الصفحة مش موجودة' using errcode = 'P0001'; end if;
  if pg.status <> 'published' and not public.svc_is_admin() then raise exception 'الصفحة مش منشورة' using errcode = 'P0001'; end if;
  return jsonb_build_object('slug', pg.slug, 'title_ar', pg.title_ar, 'body', pg.body, 'updated_at', pg.updated_at);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_commission_settlement_confirm(p_settlement uuid, p_gateway text, p_gateway_ref text, p_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare s public.svc_commission_settlements;
begin
  select * into s from public.svc_commission_settlements where id = p_settlement for update;
  if s.id is null then raise exception 'التسوية مش موجودة' using errcode = 'P0001'; end if;
  if s.method <> 'gateway' then raise exception 'التسوية دي مش بوابة' using errcode = 'P0001'; end if;
  if s.status = 'confirmed' then return jsonb_build_object('ok', true, 'status', 'confirmed', 'idempotent', true); end if;
  if s.status = 'reversed' then raise exception 'التسوية معكوسة' using errcode = 'P0001'; end if;
  update public.svc_commission_settlements
     set status = 'confirmed', gateway = p_gateway, gateway_ref = p_gateway_ref,
         gateway_payload = coalesce(p_payload, '{}'::jsonb), confirmed_by = auth.uid(),
         confirmed_at = now(), updated_at = now()
   where id = s.id;
  perform public.svc_audit_write('commission_settlement_confirm', 'commission_settlement', s.id::text,
    jsonb_build_object('status', s.status),
    jsonb_build_object('status', 'confirmed', 'gateway', p_gateway, 'gateway_ref', p_gateway_ref), 'تأكيد بوابة دفع');
  return jsonb_build_object('ok', true, 'status', 'confirmed');
end $function$;

CREATE OR REPLACE FUNCTION public.svc_community_events_feed(p_limit integer DEFAULT 30, p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare me public.svc_profiles;
begin
  select * into me from public.svc_profiles where user_id = auth.uid();
  return coalesce((select jsonb_agg(t order by t.starts_at) from (
    select e.id, e.title, left(coalesce(e.body,''), 220) as excerpt, e.kind, e.starts_at, e.ends_at, e.venue,
           e.organizer_name, e.seats, e.village_id, v.name_ar as village_name
      from public.svc_community_events e left join public.svc_villages v on v.id = e.village_id
     where e.status = 'published'
       and e.starts_at >= now() - interval '1 day'
       and (not coalesce((select s.hide_test_data from public.svc_settings s where s.id = 1), false) or not e.is_test)
       and (p_village is null or e.village_id = p_village)
       and (e.village_id is null or me.village_id is null or e.village_id = me.village_id
            or e.area_id = me.area_id or e.governorate_id = me.governorate_id)
     order by e.starts_at limit greatest(1, least(200, p_limit))) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_device_token_delete(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare n int;
begin
  if auth.uid() is null then raise exception 'لازم تسجل دخول' using errcode='P0001'; end if;
  update public.svc_device_tokens set is_active = false
   where token = p_token and user_id = auth.uid();
  get diagnostics n = row_count;
  if n = 0 then raise exception 'التوكن مش موجود على الحساب ده' using errcode='P0001'; end if;
  return jsonb_build_object('ok', true, 'deactivated', n);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_device_token_save(p_token text, p_platform text DEFAULT 'android'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if auth.uid() is null then raise exception 'لازم تسجل دخول' using errcode='P0001'; end if;
  if coalesce(btrim(p_token),'') = '' then raise exception 'التوكن مطلوب' using errcode='P0001'; end if;
  insert into public.svc_device_tokens(user_id, token, platform, is_active)
  values (auth.uid(), p_token, coalesce(p_platform,'android'), true)
  on conflict (token) do update
    set user_id = excluded.user_id, last_seen_at = now(), platform = excluded.platform, is_active = true;
  return jsonb_build_object('ok', true);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_faqs_list(p_category text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'question_ar', f.question_ar,
      'answer_ar', f.answer_ar, 'category', f.category, 'sort', f.sort) order by f.sort, f.created_at)
    from public.svc_faqs f
   where f.is_active and (p_category is null or f.category = p_category)), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_feature_enabled(p_key text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select coalesce((select is_enabled from public.svc_feature_flags where key = p_key), false);
$function$;

CREATE OR REPLACE FUNCTION public.svc_mask_pii(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare res jsonb := '{}'::jsonb; k text; v jsonb;
begin
  if p is null or jsonb_typeof(p) <> 'object' then return p; end if;
  for k, v in select * from jsonb_each(p) loop
    if k ~* '(phone|mobile|whatsapp)' and jsonb_typeof(v) = 'string' and length(v #>> '{}') >= 4 then
      res := res || jsonb_build_object(k, '****' || right(v #>> '{}', 4));
    else
      res := res || jsonb_build_object(k, v);
    end if;
  end loop;
  return res;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_me()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); p public.svc_profiles; pr public.svc_providers; s public.svc_settings;
        unread int; perms jsonb;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select * into p from public.svc_profiles where user_id = uid;
  select * into pr from public.svc_providers where user_id = uid;
  s := public.svc_setting();
  select count(*) into unread from public.svc_notifications where user_id = uid and read_at is null;
  select coalesce(jsonb_agg(code order by code), '[]'::jsonb) into perms
    from public.svc_permissions where public.svc_has_permission(code);
  return jsonb_build_object(
    'profile', to_jsonb(p),
    'provider', case when pr.id is null then null else to_jsonb(pr) end,
    'is_admin', public.svc_is_admin(),
    'admin_level', public.svc_admin_level(),
    'permissions', perms,
    'unread_notifications', unread,
    'settings', jsonb_build_object(
      'provider_response_min', s.provider_response_min, 'max_quote_targets', s.max_quote_targets,
      'max_counters', s.max_counters, 'support_phone', s.support_phone)
  );
end $function$;

CREATE OR REPLACE FUNCTION public.svc_mkt_categories_list()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'slug', c.slug, 'name_ar', c.name_ar,
      'parent_id', c.parent_id, 'sort', c.sort) order by c.sort, c.name_ar)
    from public.svc_mkt_categories c where c.is_active), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_mkt_inquiry_send(p_listing uuid, p_body text, p_contact_phone text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); iid uuid; l public.svc_mkt_listings;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  if coalesce(btrim(p_body), '') = '' then raise exception 'نص الاستفسار مطلوب' using errcode = 'P0001'; end if;
  select * into l from public.svc_mkt_listings where id = p_listing;
  if l.id is null or l.status <> 'published' then raise exception 'الإعلان مش متاح' using errcode = 'P0001'; end if;
  insert into public.svc_mkt_inquiries(listing_id, buyer_id, body, contact_phone)
  values (l.id, uid, p_body, p_contact_phone) returning id into iid;
  perform public.svc_notify((select s.user_id from public.svc_mkt_sellers s where s.id = l.seller_id),
    'marketplace', 'استفسار جديد على إعلانك', left(p_body, 120), null);
  return jsonb_build_object('ok', true, 'inquiry_id', iid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_mkt_listing_get(p_listing uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare l public.svc_mkt_listings;
begin
  select * into l from public.svc_mkt_listings where id = p_listing;
  if l.id is null then raise exception 'الإعلان مش موجود' using errcode = 'P0001'; end if;
  if l.status <> 'published' and not public.svc_is_admin()
     and not exists (select 1 from public.svc_mkt_sellers s where s.id = l.seller_id and s.user_id = auth.uid()) then
    raise exception 'الإعلان مش متاح' using errcode = 'P0001';
  end if;
  update public.svc_mkt_listings set views = views + 1 where id = l.id;
  return jsonb_build_object('listing', to_jsonb(l),
    'seller', (select jsonb_build_object('id', s.id, 'display_name', s.display_name, 'village_id', s.village_id)
                 from public.svc_mkt_sellers s where s.id = l.seller_id),
    'images', coalesce((select jsonb_agg(jsonb_build_object('path', i.path, 'sort', i.sort) order by i.sort)
                          from public.svc_mkt_listing_images i where i.listing_id = l.id), '[]'::jsonb));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_mkt_listing_publish(p_listing uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); l public.svc_mkt_listings; s public.svc_mkt_sellers;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select * into l from public.svc_mkt_listings where id = p_listing for update;
  if l.id is null then raise exception 'الإعلان مش موجود' using errcode = 'P0001'; end if;
  select * into s from public.svc_mkt_sellers where id = l.seller_id;
  if s.user_id <> uid and not public.svc_is_admin() then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
  if s.status <> 'active' and not public.svc_is_admin() then
    raise exception 'حساب البائع لسه مش مفعّل' using errcode = 'P0001';
  end if;
  if l.price is null or l.price <= 0 then raise exception 'السعر مطلوب للنشر' using errcode = 'P0001'; end if;
  update public.svc_mkt_listings set status = 'published', publish_at = now(),
         expires_at = coalesce(expires_at, now() + interval '30 days'), updated_at = now()
   where id = l.id;
  return jsonb_build_object('ok', true, 'id', l.id, 'status', 'published');
end $function$;

CREATE OR REPLACE FUNCTION public.svc_mkt_listing_save(p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); s public.svc_mkt_sellers; lid uuid; old public.svc_mkt_listings;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select * into s from public.svc_mkt_sellers where user_id = uid;
  if s.id is null then raise exception 'سجّل كبائع الأول' using errcode = 'P0001'; end if;
  if coalesce(btrim(p->>'title'), '') = '' then raise exception 'عنوان الإعلان مطلوب' using errcode = 'P0001'; end if;
  if (p->>'id') is null or p->>'id' = '' then
    insert into public.svc_mkt_listings(seller_id, category_id, title, description, price, price_unit, quantity,
        condition, village_id, status)
    values (s.id, (p->>'category_id')::uuid, p->>'title', p->>'description',
            nullif(p->>'price','')::numeric, p->>'price_unit', nullif(p->>'quantity','')::numeric,
            coalesce(p->>'condition','used'), nullif(p->>'village_id','')::uuid, 'draft')
    returning id into lid;
  else
    lid := (p->>'id')::uuid;
    select * into old from public.svc_mkt_listings where id = lid for update;
    if old.id is null then raise exception 'الإعلان مش موجود' using errcode = 'P0001'; end if;
    if old.seller_id <> s.id and not public.svc_is_admin() then raise exception 'مالكش صلاحية' using errcode = 'P0001'; end if;
    if old.status in ('sold','expired') then raise exception 'الإعلان مقفول (%)', old.status using errcode = 'P0001'; end if;
    update public.svc_mkt_listings set
      category_id = coalesce(nullif(p->>'category_id','')::uuid, category_id),
      title = coalesce(p->>'title', title), description = coalesce(p->>'description', description),
      price = coalesce(nullif(p->>'price','')::numeric, price),
      price_unit = coalesce(p->>'price_unit', price_unit),
      quantity = coalesce(nullif(p->>'quantity','')::numeric, quantity),
      condition = coalesce(p->>'condition', condition),
      village_id = coalesce(nullif(p->>'village_id','')::uuid, village_id),
      status = case when status = 'published' then 'pending_review' else status end,
      updated_at = now()
     where id = lid;
  end if;
  return jsonb_build_object('ok', true, 'id', lid, 'status', (select status from public.svc_mkt_listings where id = lid));
end $function$;

CREATE OR REPLACE FUNCTION public.svc_mkt_listings_feed(p_category uuid DEFAULT NULL::uuid, p_village uuid DEFAULT NULL::uuid, p_q text DEFAULT NULL::text, p_limit integer DEFAULT 30, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if not coalesce((select marketplace_enabled from public.svc_settings where id = 1), false) and not public.svc_is_admin() then
    return '[]'::jsonb;
  end if;
  return coalesce((select jsonb_agg(t order by t.publish_at desc) from (
    select l.id, l.title, left(coalesce(l.description,''), 200) as excerpt, l.price, l.price_unit, l.quantity,
           l.condition, l.village_id, v.name_ar as village_name, l.publish_at, l.category_id,
           (select path from public.svc_mkt_listing_images i where i.listing_id = l.id order by i.sort limit 1) as cover
      from public.svc_mkt_listings l left join public.svc_villages v on v.id = l.village_id
     where l.status = 'published'
       and (l.expires_at is null or l.expires_at > now())
       and (p_category is null or l.category_id = p_category)
       and (p_village is null or l.village_id = p_village)
       and (p_q is null or l.title ilike '%' || p_q || '%' or coalesce(l.description,'') ilike '%' || p_q || '%')
     order by l.publish_at desc limit greatest(1, least(100, p_limit)) offset greatest(0, p_offset)) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_mkt_report(p_listing uuid, p_reason_code text, p_body text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); rid uuid;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  if p_reason_code not in ('fake','abuse','spam','wrong_info','price','prohibited','other') then
    raise exception 'سبب بلاغ غير معروف' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.svc_mkt_listings where id = p_listing) then
    raise exception 'الإعلان مش موجود' using errcode = 'P0001';
  end if;
  insert into public.svc_mkt_reports(listing_id, reporter_id, reason_code, body)
  values (p_listing, uid, p_reason_code, p_body) returning id into rid;
  return jsonb_build_object('ok', true, 'report_id', rid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_mkt_seller_upsert(p_display_name text, p_phone text DEFAULT NULL::text, p_village uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); s public.svc_mkt_sellers;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  if coalesce(btrim(p_display_name), '') = '' then raise exception 'اسم البائع مطلوب' using errcode = 'P0001'; end if;
  select * into s from public.svc_mkt_sellers where user_id = uid;
  if s.id is null then
    insert into public.svc_mkt_sellers(user_id, display_name, phone, village_id, status)
    values (uid, p_display_name, p_phone, p_village, 'pending') returning * into s;
  else
    update public.svc_mkt_sellers set display_name = p_display_name,
           phone = coalesce(p_phone, phone), village_id = coalesce(p_village, village_id), updated_at = now()
     where id = s.id returning * into s;
  end if;
  return jsonb_build_object('ok', true, 'seller_id', s.id, 'status', s.status);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_my_commission_settlements(p_limit integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id();
begin
  if pid is null then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(t order by t.recorded_at desc) from (
    select s.id, s.settlement_no, s.amount, s.method, s.reference, s.status, s.recorded_at, s.confirmed_at, s.note,
           (select count(*) from public.svc_commission_settlement_items i where i.settlement_id = s.id and i.status = 'active') as items
      from public.svc_commission_settlements s
     where s.provider_id = pid and s.status <> 'failed'
     order by s.recorded_at desc limit greatest(1, least(200, p_limit))) t), '[]'::jsonb);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_my_commissions(p_limit integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare pid uuid := public.svc_my_provider_id();
begin
  if pid is null then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(t order by t.created_at desc) from (
    select c.id, c.base_amount, c.rate, c.amount, c.status, c.created_at, c.collected_at, c.due_at,
           c.settled_amount, c.settled_at, (c.amount - c.settled_amount) as outstanding,
           j.code as job_code
      from public.svc_commissions c join public.svc_jobs j on j.id = c.job_id
     where c.provider_id = pid order by c.created_at desc limit greatest(1, least(200, p_limit))) t), '[]'::jsonb);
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

CREATE OR REPLACE FUNCTION public.svc_publish_due_posts(p_limit integer DEFAULT 200)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare p public.svc_local_posts; ids uuid[]; n int := 0; posts int := 0; total int := 0;
begin
  for p in select * from public.svc_local_posts
            where status = 'published' and notified_at is null
              and coalesce(publish_at, created_at) <= now()
              and (expires_at is null or expires_at > now())
            order by coalesce(publish_at, created_at) limit greatest(1, least(500, p_limit))
  loop
    select coalesce(array_agg(pr.user_id), '{}') into ids
      from public.svc_profiles pr
     where pr.role <> 'admin'
       and (p.audience_scope = 'country'
            or (p.audience_scope = 'governorate' and pr.governorate_id = p.governorate_id)
            or (p.audience_scope = 'area' and pr.area_id = p.area_id)
            or (p.audience_scope = 'village' and pr.village_id = p.village_id));
    if coalesce(array_length(ids,1),0) > 0 then
      insert into public.svc_notifications(user_id, kind, title, body, link, is_test)
      select u, 'community', p.title, left(coalesce(p.body,''), 180), '/posts/' || p.id::text, p.is_test
        from unnest(ids) u;
      get diagnostics n = row_count;
      total := total + n;
    end if;
    update public.svc_local_posts set notified_at = now() where id = p.id;
    posts := posts + 1;
  end loop;
  if posts > 0 then
    perform public.svc_audit_write('publish_due_posts', 'local_post', null, null,
      jsonb_build_object('posts', posts, 'notified', total), 'نشر مجدول');
  end if;
  return jsonb_build_object('ok', true, 'posts', posts, 'notified', total);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_push_enqueue()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if exists (select 1 from public.svc_device_tokens where user_id = new.user_id and is_active) then
    insert into public.svc_push_outbox(user_id, notification_id, title, body, link)
    values (new.user_id, new.id, new.title, new.body, new.link);
  end if;
  return null;
end $function$;

CREATE OR REPLACE FUNCTION public.svc_register_provider(p_category uuid, p_headline text, p_years integer DEFAULT 0, p_bio text DEFAULT NULL::text, p_service_ids uuid[] DEFAULT '{}'::uuid[], p_village_ids uuid[] DEFAULT '{}'::uuid[], p_display_name text DEFAULT NULL::text, p_phone text DEFAULT NULL::text, p_travel_fee numeric DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare uid uuid := auth.uid(); pid uuid; sids uuid[]; vids uuid[]; p public.svc_profiles;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select * into p from public.svc_profiles where user_id = uid;
  if p.user_id is null then raise exception 'اعمل حساب الأول' using errcode = 'P0001'; end if;
  if coalesce(nullif(btrim(coalesce(p_phone, '')), ''), nullif(btrim(coalesce(p.phone, '')), '')) is null then
    raise exception 'سجّل رقم موبايلك في حسابك الأول (الحساب ده معمول بجوجل ومفيهوش رقم) وبعدين قدّم كمزوّد' using errcode = 'P0001';
  end if;
  if (select status from public.svc_categories where id = p_category) is distinct from 'active' then
    raise exception 'القسم ده لسه قريبًا ومش بنسجل فيه مزّودين دلوقتي' using errcode = 'P0001';
  end if;
  select id into pid from public.svc_providers where user_id = uid;
  if pid is null then
    insert into public.svc_providers(user_id, display_name, category_id, headline, bio, years_experience,
             phone, travel_fee, village_id, area_id, governorate_id, verification_status)
    values (uid, coalesce(nullif(p_display_name,''), p.full_name, 'مزّود'), p_category, p_headline, p_bio,
             coalesce(p_years,0), coalesce(p_phone, p.phone), coalesce(p_travel_fee,0),
             p.village_id, p.area_id, p.governorate_id, 'pending')
    returning id into pid;
  else
    update public.svc_providers
       set category_id = p_category, headline = p_headline, bio = p_bio,
           years_experience = coalesce(p_years, years_experience),
           display_name = coalesce(nullif(p_display_name,''), display_name),
           phone = coalesce(p_phone, phone), travel_fee = coalesce(p_travel_fee, travel_fee),
           verification_status = case when verification_status = 'approved' then 'approved' else 'pending' end,
           updated_at = now()
     where id = pid;
  end if;
  select coalesce(array_agg(x), '{}') into sids from unnest(coalesce(p_service_ids, '{}')) x
    where exists (select 1 from public.svc_services s where s.id = x);
  delete from public.svc_provider_services where provider_id = pid and p_service_ids is not null;
  insert into public.svc_provider_services(provider_id, service_id) select pid, x from unnest(sids) x on conflict do nothing;
  select coalesce(array_agg(x), '{}') into vids from unnest(coalesce(p_village_ids, '{}')) x
    where exists (select 1 from public.svc_villages v where v.id = x);
  if array_length(vids,1) is not null then
    insert into public.svc_provider_areas(provider_id, village_id) select pid, x from unnest(vids) x on conflict do nothing;
  end if;
  update public.svc_profiles set role = case when role = 'admin' then 'admin' else 'provider' end, updated_at = now()
   where user_id = uid;
  return (select to_jsonb(x) from public.svc_providers x where id = pid);
end $function$;

CREATE OR REPLACE FUNCTION public.svc_sports_tournament_get(p_tournament uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare t public.svc_sports_tournaments;
begin
  select * into t from public.svc_sports_tournaments where id = p_tournament;
  if t.id is null then raise exception 'البطولة مش موجودة' using errcode = 'P0001'; end if;
  if t.status = 'draft' and not public.svc_is_admin() then raise exception 'البطولة مش منشورة' using errcode = 'P0001'; end if;
  return jsonb_build_object('tournament', to_jsonb(t), 'standings',
    coalesce((select jsonb_agg(jsonb_build_object('team_id', s.team_id, 'team', tm.name, 'played', s.played,
              'won', s.won, 'drawn', s.drawn, 'lost', s.lost, 'goals_for', s.goals_for,
              'goals_against', s.goals_against, 'points', s.points) order by s.points desc, (s.goals_for - s.goals_against) desc)
      from public.svc_sports_standings s join public.svc_sports_teams tm on tm.id = s.team_id
      where s.tournament_id = t.id), '[]'::jsonb));
end $function$;

create policy svc_banners_read on public.svc_banners for select to public using (true);
create policy svc_cms_pages_read on public.svc_cms_pages for select to public using ((svc_is_admin() OR ((status = 'published'::text) AND (COALESCE(publish_at, created_at) <= now()))));
create policy svc_commission_settlement_items_read on public.svc_commission_settlement_items for select to public using ((svc_is_admin() OR (EXISTS ( SELECT 1
   FROM (svc_commission_settlements s
     JOIN svc_providers p ON ((p.id = s.provider_id)))
  WHERE ((s.id = svc_commission_settlement_items.settlement_id) AND (p.user_id = auth.uid()))))));
create policy svc_commission_settlements_read on public.svc_commission_settlements for select to public using ((svc_is_admin() OR (EXISTS ( SELECT 1
   FROM svc_providers p
  WHERE ((p.id = svc_commission_settlements.provider_id) AND (p.user_id = auth.uid()))))));
create policy svc_community_events_read on public.svc_community_events for select to public using ((svc_is_admin() OR (status = 'published'::text)));
create policy svc_faqs_read on public.svc_faqs for select to public using (true);
create policy svc_mkt_categories_read on public.svc_mkt_categories for select to public using (true);
create policy svc_mkt_inquiries_read on public.svc_mkt_inquiries for select to public using ((svc_is_admin() OR (buyer_id = auth.uid()) OR (EXISTS ( SELECT 1
   FROM (svc_mkt_listings l
     JOIN svc_mkt_sellers s ON ((s.id = l.seller_id)))
  WHERE ((l.id = svc_mkt_inquiries.listing_id) AND (s.user_id = auth.uid()))))));
create policy svc_mkt_listing_images_read on public.svc_mkt_listing_images for select to public using (true);
create policy svc_mkt_listings_read on public.svc_mkt_listings for select to public using ((svc_is_admin() OR (status = 'published'::text) OR (EXISTS ( SELECT 1
   FROM svc_mkt_sellers s
  WHERE ((s.id = svc_mkt_listings.seller_id) AND (s.user_id = auth.uid()))))));
create policy svc_mkt_reports_read on public.svc_mkt_reports for select to public using ((svc_is_admin() OR (reporter_id = auth.uid())));
alter table public.svc_feature_flags enable row level security;
alter table public.svc_faqs enable row level security;
alter table public.svc_sports_tournaments enable row level security;
alter table public.svc_mkt_reports enable row level security;
alter table public.svc_mkt_inquiries enable row level security;
alter table public.svc_mkt_listing_images enable row level security;
alter table public.svc_mkt_categories enable row level security;
alter table public.svc_push_outbox enable row level security;
alter table public.svc_notification_templates enable row level security;
alter table public.svc_commission_settlements enable row level security;
alter table public.svc_commission_settlement_items enable row level security;
alter table public.svc_banners enable row level security;
alter table public.svc_mkt_sellers enable row level security;
alter table public.svc_sports_standings enable row level security;
alter table public.svc_community_events enable row level security;
alter table public.svc_cms_pages enable row level security;
alter table public.svc_mkt_listings enable row level security;

CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_admins FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_categories FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_collections FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_svc_commission_adjustments AFTER INSERT OR DELETE OR UPDATE ON public.svc_commission_adjustments FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_commissions FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_disputes FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_job_listings FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_local_posts FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_notifications_push AFTER INSERT ON public.svc_notifications FOR EACH ROW EXECUTE FUNCTION svc_push_enqueue();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_payouts FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_provider_docs FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_svc_providers AFTER INSERT OR DELETE OR UPDATE ON public.svc_providers FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_receipts FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_refunds FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_reports FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_services FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_settings FOR EACH ROW EXECUTE FUNCTION svc_audit_row();
CREATE TRIGGER svc_audit_row AFTER INSERT OR DELETE OR UPDATE ON public.svc_user_roles FOR EACH ROW EXECUTE FUNCTION svc_audit_row();

grant maintain, references, trigger on public.svc_banners to anon;
grant maintain, references, select, trigger on public.svc_banners to authenticated;
grant maintain, references, trigger, truncate on public.svc_banners to service_role;
grant maintain, references, trigger on public.svc_cms_pages to anon;
grant maintain, references, select, trigger on public.svc_cms_pages to authenticated;
grant maintain, references, trigger, truncate on public.svc_cms_pages to service_role;
grant maintain, references, trigger on public.svc_commission_settlement_items to anon;
grant maintain, references, select, trigger on public.svc_commission_settlement_items to authenticated;
grant maintain, references, trigger, truncate on public.svc_commission_settlement_items to service_role;
grant maintain, references, trigger on public.svc_commission_settlements to anon;
grant maintain, references, select, trigger on public.svc_commission_settlements to authenticated;
grant maintain, references, trigger, truncate on public.svc_commission_settlements to service_role;
grant maintain, references, trigger on public.svc_community_events to anon;
grant maintain, references, select, trigger on public.svc_community_events to authenticated;
grant maintain, references, trigger, truncate on public.svc_community_events to service_role;
grant maintain, references, trigger on public.svc_faqs to anon;
grant maintain, references, select, trigger on public.svc_faqs to authenticated;
grant maintain, references, trigger, truncate on public.svc_faqs to service_role;
grant maintain, references, trigger on public.svc_feature_flags to anon;
grant maintain, references, select, trigger on public.svc_feature_flags to authenticated;
grant maintain, references, trigger, truncate on public.svc_feature_flags to service_role;
grant maintain, references, trigger on public.svc_mkt_categories to anon;
grant maintain, references, select, trigger on public.svc_mkt_categories to authenticated;
grant maintain, references, trigger, truncate on public.svc_mkt_categories to service_role;
grant maintain, references, trigger on public.svc_mkt_inquiries to anon;
grant maintain, references, select, trigger on public.svc_mkt_inquiries to authenticated;
grant maintain, references, trigger, truncate on public.svc_mkt_inquiries to service_role;
grant maintain, references, trigger on public.svc_mkt_listing_images to anon;
grant maintain, references, select, trigger on public.svc_mkt_listing_images to authenticated;
grant maintain, references, trigger, truncate on public.svc_mkt_listing_images to service_role;
grant maintain, references, trigger on public.svc_mkt_listings to anon;
grant maintain, references, select, trigger on public.svc_mkt_listings to authenticated;
grant maintain, references, trigger, truncate on public.svc_mkt_listings to service_role;
grant maintain, references, trigger on public.svc_mkt_reports to anon;
grant maintain, references, select, trigger on public.svc_mkt_reports to authenticated;
grant maintain, references, trigger, truncate on public.svc_mkt_reports to service_role;
grant maintain, references, trigger on public.svc_mkt_sellers to anon;
grant maintain, references, select, trigger on public.svc_mkt_sellers to authenticated;
grant maintain, references, trigger, truncate on public.svc_mkt_sellers to service_role;
grant maintain, references, trigger on public.svc_notification_templates to anon;
grant maintain, references, select, trigger on public.svc_notification_templates to authenticated;
grant maintain, references, trigger, truncate on public.svc_notification_templates to service_role;
grant maintain, references, trigger, truncate on public.svc_push_outbox to service_role;
grant maintain, references, trigger on public.svc_sports_standings to anon;
grant maintain, references, select, trigger on public.svc_sports_standings to authenticated;
grant maintain, references, trigger, truncate on public.svc_sports_standings to service_role;
grant maintain, references, trigger on public.svc_sports_tournaments to anon;
grant maintain, references, select, trigger on public.svc_sports_tournaments to authenticated;
grant maintain, references, trigger, truncate on public.svc_sports_tournaments to service_role;
grant execute on function public.svc_admin_collections(p_status text, p_limit integer) to authenticated;
grant execute on function public.svc_admin_local_posts(p_status text, p_limit integer) to authenticated;
grant execute on function public.svc_admin_report_resolve(p_id uuid, p_status text, p_note text, p_reason text) to authenticated;
grant execute on function public.svc_admin_review_moderate(p_review uuid, p_hide boolean, p_reason text) to authenticated;
grant execute on function public.svc_commission_settlement_confirm(p_settlement uuid, p_gateway text, p_gateway_ref text, p_payload jsonb) to service_role;
grant execute on function public.svc_device_token_save(p_token text, p_platform text) to authenticated;
grant execute on function public.svc_me() to authenticated;
grant execute on function public.svc_my_commissions(p_limit integer) to authenticated;
grant execute on function public.svc_register_provider(p_category uuid, p_headline text, p_years integer, p_bio text, p_service_ids uuid[], p_village_ids uuid[], p_display_name text, p_phone text, p_travel_fee numeric) to authenticated;

commit;
