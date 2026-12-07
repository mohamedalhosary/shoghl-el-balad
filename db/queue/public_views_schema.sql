-- سكيما الـ3 views العامة كما هي على الحي (من pg_get_viewdef) — سكيما بس، مفيش داتا.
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
   FROM ((((public.svc_providers p
     LEFT JOIN public.svc_categories c ON ((c.id = p.category_id)))
     LEFT JOIN public.svc_villages v ON ((v.id = p.village_id)))
     LEFT JOIN public.svc_areas a ON ((a.id = v.area_id)))
     LEFT JOIN public.svc_governorates g ON ((g.id = a.governorate_id)))
  WHERE ((p.verification_status = 'approved'::text) AND (NOT (p.is_test AND COALESCE(( SELECT s.hide_test_data
           FROM public.svc_settings s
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
   FROM ((public.svc_reviews r
     LEFT JOIN public.svc_profiles pr ON ((pr.user_id = r.resident_id)))
     LEFT JOIN public.svc_providers p ON ((p.id = r.provider_id)))
  WHERE ((NOT r.is_hidden) AND (p.verification_status = 'approved'::text) AND (NOT (r.is_test AND COALESCE(( SELECT s.hide_test_data
           FROM public.svc_settings s
          WHERE (s.id = 1)), false))));

create or replace view public.svc_public_settings as
 SELECT provider_response_min,
    max_quote_targets,
    max_counters,
    support_phone,
    contact_email,
    contact_whatsapp,
    contact_address
   FROM public.svc_settings
  WHERE (id = 1);
