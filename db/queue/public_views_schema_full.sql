-- سكيما الـviews العامة كما هي على الحي (من pg_get_viewdef + pg_class + aclexplode).
-- سكيما وتراخيص بس — مفيش أي داتا. متولّد من الحالة الحقيقية بعد 146 و148.

-- ── svc_public_providers ──
CREATE OR REPLACE VIEW public.svc_public_providers WITH (security_barrier = true) AS  SELECT p.id,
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
            WHEN p.discipline_points >= 90 THEN 'committed'::text
            WHEN p.discipline_points >= 70 THEN 'normal'::text
            WHEN p.discipline_points >= 50 THEN 'warning'::text
            ELSE 'suspended'::text
        END AS badge
   FROM svc_providers p
     LEFT JOIN svc_profiles pr ON pr.user_id = p.user_id
     LEFT JOIN svc_categories c ON c.id = p.category_id
     LEFT JOIN svc_villages v ON v.id = p.village_id
     LEFT JOIN svc_areas a ON a.id = v.area_id
     LEFT JOIN svc_governorates g ON g.id = a.governorate_id
  WHERE p.verification_status = 'approved'::text AND NOT COALESCE(pr.is_blocked, false) AND pr.deleted_at IS NULL AND NOT (p.is_test AND COALESCE(( SELECT s.hide_test_data
           FROM svc_settings s
          WHERE s.id = 1), false));;
ALTER VIEW public.svc_public_providers OWNER TO postgres;
GRANT SELECT ON public.svc_public_providers TO anon;
GRANT SELECT ON public.svc_public_providers TO authenticated;

-- ── svc_public_reviews ──
CREATE OR REPLACE VIEW public.svc_public_reviews WITH (security_barrier = true) AS  SELECT r.id,
    r.provider_id,
    r.stars,
    r.tags,
    r.comment,
    r.provider_reply,
    r.replied_at,
    r.created_at,
    "left"(COALESCE(pr.full_name, 'مستخدم'::text), 12) AS resident_name
   FROM svc_reviews r
     LEFT JOIN svc_profiles pr ON pr.user_id = r.resident_id
     LEFT JOIN svc_providers p ON p.id = r.provider_id
  WHERE NOT r.is_hidden AND p.verification_status = 'approved'::text AND NOT (r.is_test AND COALESCE(( SELECT s.hide_test_data
           FROM svc_settings s
          WHERE s.id = 1), false));;
ALTER VIEW public.svc_public_reviews OWNER TO postgres;
GRANT SELECT ON public.svc_public_reviews TO anon;
GRANT SELECT ON public.svc_public_reviews TO authenticated;

-- ── svc_public_settings ──
CREATE OR REPLACE VIEW public.svc_public_settings WITH (security_barrier = true) AS  SELECT provider_response_min,
    max_quote_targets,
    max_counters,
    support_phone,
    contact_email,
    contact_whatsapp,
    contact_address
   FROM svc_settings
  WHERE id = 1;;
ALTER VIEW public.svc_public_settings OWNER TO postgres;
GRANT SELECT ON public.svc_public_settings TO anon;
GRANT SELECT ON public.svc_public_settings TO authenticated;

-- ── svc_public_jobs ──
CREATE OR REPLACE VIEW public.svc_public_jobs WITH (security_barrier = true) AS  SELECT id,
    title,
    employer_name,
    description,
    wage,
    wage_unit,
    governorate_id,
    area_id,
    village_id,
    work_date,
    seats,
    status,
    posted_by,
    reviewed_by,
    reviewed_at,
    review_note,
    expires_at,
    is_test,
    created_at
   FROM svc_job_listings
  WHERE true AND NOT is_test AND (expires_at IS NULL OR expires_at > now());;
ALTER VIEW public.svc_public_jobs OWNER TO postgres;
GRANT SELECT ON public.svc_public_jobs TO anon;
GRANT SELECT ON public.svc_public_jobs TO authenticated;
