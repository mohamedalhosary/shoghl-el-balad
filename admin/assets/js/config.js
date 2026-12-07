/* =========================================================
   إعدادات الاتصال والعقد مع الباك اند — شغل البلد
   مبنية على «عقد البيانات» نسخة 1 (2026-12-06).
   كل الكتابة بتحصل عن طريق دوال RPC، والجداول للقراءة بس.
   ========================================================= */

export const CONFIG = {
  SUPABASE_URL: "https://inunyrqprjwhgwzrvquw.supabase.co",
  SUPABASE_KEY: "sb_publishable_v_rKakc8M1IKZiwMZT7rHg_9RmxCkRR",
  APP_NAME: "شغل البلد",
  CURRENCY: "ج.م",
  PAGE_SIZE: 20,
  SESSION_KEY: "shoghl_admin_session_v1",
};

export const TABLES = {
  profiles: "svc_profiles",
  admins: "svc_admins",
  providers: "svc_providers",
  publicProviders: "svc_public_providers",
  providerServices: "svc_provider_services",
  providerAreas: "svc_provider_areas",
  providerHours: "svc_provider_hours",
  providerDocs: "svc_provider_docs",
  providerTimeoff: "svc_provider_timeoff",
  categories: "svc_categories",
  services: "svc_services",
  governorates: "svc_governorates",
  areas: "svc_areas",
  villages: "svc_villages",
  orders: "svc_orders",
  orderTargets: "svc_order_targets",
  quotes: "svc_quotes",
  quoteEvents: "svc_quote_events",
  receipts: "svc_receipts",
  reviews: "svc_reviews",
  publicReviews: "svc_public_reviews",
  disputes: "svc_disputes",
  messages: "svc_messages",
  notifications: "svc_notifications",
  referrals: "svc_referrals",
  settings: "svc_settings",
  audit: "svc_audit",
  discipline: "svc_discipline_events",
  fairPrices: "svc_fair_prices",
  offers: "svc_offers",
  payments: "svc_payments",
  localPosts: "svc_local_posts",
  localPostSaveV2: "svc_admin_local_post_save_v2",
  localPostsV2: "svc_admin_local_posts_v2",
  purgeTestContent: "svc_admin_purge_test_content",
};

export const RPCS = {
  // عام
  me: "svc_me",
  catalog: "svc_catalog",
  catalogFull: "svc_catalog_full",
  places: "svc_places",
  settings: "svc_setting",

  // لوحة التحكم
  dashboard: "svc_admin_dashboard",
  overview: "svc_admin_dashboard",

  // مستخدمون وأدوار
  users: "svc_admin_users",
  userSet: "svc_admin_user_set",
  userUpdate: "svc_admin_user_update",
  userRolesSet: "svc_admin_user_roles_set",
  userSetTest: "svc_admin_user_set_test",
  resetPassword: "svc_admin_reset_password",
  rolesList: "svc_admin_roles_list",
  audit: "svc_admin_audit",
  auditList: "svc_admin_audit_list",

  // مزوّدون
  providers: "svc_admin_providers",
  providerDetail: "svc_provider_detail",
  providerReview: "svc_admin_provider_review",
  docReview: "svc_admin_doc_review",
  docRequest: "svc_admin_doc_request",
  providerPoints: "svc_admin_points",

  // طلبات وشغلانات
  orders: "svc_admin_orders",
  orderDetail: "svc_order_detail",
  orderIntervene: "svc_admin_order_intervene",
  jobIntervene: "svc_admin_job_intervene",
  jobs: "svc_admin_jobs",
  jobDetail: "svc_job_detail",

  // كتالوج
  categories: "svc_admin_categories",
  categorySave: "svc_admin_category_save",
  serviceSave: "svc_admin_service_save",
  fieldSave: "svc_admin_field_save",
  fieldDelete: "svc_admin_field_delete",
  serviceAreas: "svc_admin_service_areas",
  serviceAreaSet: "svc_admin_service_area_set",
  serviceRequirements: "svc_admin_service_requirements",
  serviceRequirementSave: "svc_admin_service_requirement_save",
  specializations: "svc_admin_specializations",
  specializationSave: "svc_admin_specialization_save",
  providerSpecializations: "svc_admin_provider_specializations",
  providerSpecializationsGet: "svc_admin_provider_specializations_get",

  // أماكن
  adminPlaces: "svc_admin_places",
  placeSave: "svc_admin_place_save",
  areasTreeAudit: "svc_areas_tree_audit",
  areaOpenStatus: "svc_area_open_status",
  areaSetOpen: "svc_admin_area_set_open",
  areasAutoclose: "svc_admin_areas_autoclose",
  providersPerArea: "svc_admin_providers_per_area",
  placeSuggestions: "svc_admin_place_suggestions",
  placeSuggestionReview: "svc_admin_place_suggestion_review",
  errors: "svc_admin_errors",
  errorsSummary: "svc_admin_errors_summary",
  ordersRange: "svc_admin_orders_range",
  categoryMediaSet: "svc_admin_category_media_set",
  serviceMediaSet: "svc_admin_service_media_set",
  categoryMediaClear: "svc_admin_category_media_clear",
  serviceMediaClear: "svc_admin_service_media_clear",
  catalogImagePolicy: "svc_catalog_image_policy",
  retentionPolicy: "svc_retention_policy",
  retentionPreview: "svc_admin_retention_preview",
  retentionRun: "svc_admin_retention_run",
  analytics: "svc_admin_analytics",

  // مالية
  financeSummary: "svc_admin_finance_summary",
  commissions: "svc_admin_commissions",
  collections: "svc_admin_collections",
  collectionReview: "svc_admin_collection_review",
  collectionRecord: "svc_admin_collection_record",
  collectionReverse: "svc_admin_collection_reverse",
  commissionStatus: "svc_admin_commission_status",
  commissionDue: "svc_admin_commission_due",
  commissionSettle: "svc_admin_commission_settle",
  commissionSettlements: "svc_admin_commission_settlements",
  commissionSettleReverse: "svc_admin_commission_settlement_reverse",
  payouts: "svc_admin_payouts",
  payoutCreate: "svc_admin_payout_create",
  payoutSet: "svc_admin_payout_set",
  refunds: "svc_admin_refunds",
  refundDecide: "svc_admin_refund_decide",
  disputes: "svc_admin_disputes",
  disputeResolve: "svc_admin_dispute_resolve",
  commissionSet: "svc_admin_commission_set",

  // مجتمع ومراجعة
  localPosts: "svc_admin_local_posts",
  // V2: community.js بينادي RPCS.localPostsV2 / localPostSaveV2 / purgeTestContent —
  // كانوا متحطين في TABLES بس، فكانوا undefined والنداء بيرجع على v1 أو يفشل.
  localPostsV2: "svc_admin_local_posts_v2",
  localPostSaveV2: "svc_admin_local_post_save_v2",
  purgeTestContent: "svc_admin_purge_test_content",
  localPostSave: "svc_admin_local_post_save",
  localPostStatus: "svc_admin_local_post_set_status",
  jobListings: "svc_admin_job_listings",
  jobListingSave: "svc_admin_job_listing_save",
  jobListingStatus: "svc_admin_job_listing_set_status",
  reportsList: "svc_admin_reports_list",
  reportResolve: "svc_admin_report_resolve",
  reportEscalate: "svc_admin_report_escalate",
  reportReply: "svc_admin_report_reply",
  reviewModerate: "svc_admin_review_moderate",
  reports: "svc_admin_reports",

  // إشعارات وCMS
  notify: "svc_admin_notify",
  templates: "svc_admin_templates",
  templateSave: "svc_admin_template_save",
  notifyTemplate: "svc_admin_notify_template",
  cmsPages: "svc_admin_cms_pages",
  cmsPageSave: "svc_admin_cms_page_save",
  banners: "svc_admin_banners",
  bannerSave: "svc_admin_banner_save",
  faqs: "svc_admin_faqs",
  faqSave: "svc_admin_faq_save",
  featureFlags: "svc_admin_feature_flags",
  featureFlagSet: "svc_admin_feature_flag_set",

  // إعدادات
  settingsGet: "svc_admin_settings_get",
  settingsSet: "svc_admin_settings_set",
  settingsPatch: "svc_admin_settings_patch",
  testMode: "svc_admin_set_test_mode",
};

/* حالات حقيقية في قاعدة البيانات، مع fallback للنص الخام */
export const STATUS = {
  order: {
    sent: { label: "مستني عروض", tone: "blue" },
    quoted: { label: "وصلت عروض", tone: "blue" },
    open: { label: "مفتوح للعروض", tone: "blue" },
    agreed: { label: "اتفقنا", tone: "purple" },
    in_progress: { label: "شغال", tone: "amber" },
    provider_done: { label: "مستني تأكيد العميل", tone: "amber" },
    completed: { label: "خلص", tone: "green" },
    confirmed: { label: "اتأكد", tone: "green" },
    cancelled: { label: "ملغي", tone: "gray" },
    expired: { label: "انتهت مدته", tone: "gray" },
    disputed: { label: "عليه شكوى", tone: "red" },
  },
  quote: {
    sent: { label: "مستني رد العميل", tone: "blue" },
    accepted: { label: "اتقبل", tone: "green" },
    rejected: { label: "مترفض", tone: "gray" },
    withdrawn: { label: "مسحوب", tone: "gray" },
    expired: { label: "منتهي", tone: "gray" },
    countered: { label: "العميل رد بسعر", tone: "purple" },
  },
  verification: {
    draft: { label: "مسودة", tone: "gray" },
    pending: { label: "بانتظار المراجعة", tone: "amber" },
    approved: { label: "معتمد", tone: "green" },
    verified: { label: "موثّق", tone: "green" },
    rejected: { label: "مرفوض", tone: "red" },
    suspended: { label: "موقوف", tone: "red" },
  },
  commission: {
    pending: { label: "مستحقة", tone: "amber" },
    collected: { label: "اتحصّلت", tone: "green" },
    waived: { label: "معفاة", tone: "gray" },
    cancelled: { label: "ملغية", tone: "gray" },
  },
  commissionSettlement: {
    recorded: { label: "اتسجلت", tone: "blue" },
    confirmed: { label: "اتأكدت", tone: "green" },
    reversed: { label: "اتعكست", tone: "red" },
    cancelled: { label: "ملغية", tone: "gray" },
  },
  collection: {
    pending: { label: "بانتظار المراجعة", tone: "amber" },
    reversed: { label: "معكوس", tone: "red" },
    approved: { label: "معتمد", tone: "green" },
    rejected: { label: "مرفوض", tone: "red" },
  },
  payout: {
    pending: { label: "مستني الاعتماد", tone: "amber" },
    approved: { label: "معتمد", tone: "blue" },
    paid: { label: "اتحوّل", tone: "green" },
    cancelled: { label: "ملغي", tone: "gray" },
  },
  refund: {
    pending: { label: "مستني القرار", tone: "amber" },
    approved: { label: "معتمد", tone: "green" },
    rejected: { label: "مرفوض", tone: "red" },
    paid: { label: "اترد", tone: "purple" },
  },
  post: {
    draft: { label: "مسودة", tone: "gray" },
    pending_review: { label: "بانتظار المراجعة", tone: "amber" },
    pending: { label: "بانتظار المراجعة", tone: "amber" },
    published: { label: "منشور", tone: "green" },
    rejected: { label: "مرفوض", tone: "red" },
    archived: { label: "مؤرشف", tone: "gray" },
  },
  report: {
    open: { label: "مفتوح", tone: "amber" },
    escalated: { label: "مُصعَّد", tone: "purple" },
    reviewing: { label: "بانتظار المراجعة", tone: "blue" },
    resolved: { label: "اتحلّ", tone: "green" },
    dismissed: { label: "مرفوض", tone: "gray" },
  },
  dispute: {
    open: { label: "مفتوح", tone: "amber" },
    resolved_refund: { label: "اتحل — استرداد", tone: "purple" },
    resolved_release: { label: "اتحل — تحرير للمزوّد", tone: "green" },
    resolved_reject: { label: "اتحل — اترفض", tone: "gray" },
    reviewing: { label: "بانتظار المراجعة", tone: "blue" },
    resolved: { label: "اتحلّ", tone: "green" },
    rejected: { label: "مرفوض", tone: "gray" },
    refunded: { label: "اترد المبلغ", tone: "purple" },
  },
  payment: {
    paid: { label: "مدفوع", tone: "green" },
    pending: { label: "بانتظار التأكيد", tone: "amber" },
    created: { label: "مستني الدفع", tone: "blue" },
    failed: { label: "الدفع مامشيش", tone: "red" },
    refunded: { label: "اترد", tone: "purple" },
  },
  role: {
    resident: { label: "عميل", tone: "blue" },
    provider: { label: "مزوّد", tone: "purple" },
    admin: { label: "إدارة", tone: "green" },
  },
  doc: {
    pending: { label: "بانتظار المراجعة", tone: "amber" },
    approved: { label: "مقبول", tone: "green" },
    rejected: { label: "مرفوض", tone: "red" },
  },
};

export function statusOf(map, key) {
  return map[key] || { label: key ? "حالة مش معروفة" : "—", tone: "gray" };
}
