/* تنسيق الأرقام والتواريخ */
import { CONFIG } from "../config.js";

const nf = new Intl.NumberFormat("ar-EG");
const nf2 = new Intl.NumberFormat("ar-EG", { minimumFractionDigits: 2, maximumFractionDigits: 2 });

export function num(v, { decimals = 0 } = {}) {
  const n = Number(v);
  if (!isFinite(n)) return "—";
  return decimals ? nf2.format(n) : nf.format(n);
}

export function money(v, { decimals = 0, suffix = true } = {}) {
  const n = Number(v);
  if (v === null || v === undefined || !isFinite(n)) return "—";
  return `${decimals ? nf2.format(n) : nf.format(Math.round(n))}${suffix ? " " + CONFIG.CURRENCY : ""}`;
}

export function pct(v, { decimals = 1 } = {}) {
  const n = Number(v);
  if (!isFinite(n)) return "—";
  return `${new Intl.NumberFormat("ar-EG", { minimumFractionDigits: decimals, maximumFractionDigits: decimals }).format(n)}٪`;
}

export function shortNum(v) {
  const n = Number(v);
  if (!isFinite(n)) return "—";
  if (Math.abs(n) >= 1_000_000) return `${nf.format(Math.round(n / 100_000) / 10)}م`;
  if (Math.abs(n) >= 10_000) return `${nf.format(Math.round(n / 100) / 10)}ألف`;
  return nf.format(n);
}

export function date(v, { withTime = false } = {}) {
  if (!v) return "—";
  const d = new Date(v);
  if (isNaN(d)) return "—";
  const opts = { year: "numeric", month: "short", day: "numeric" };
  if (withTime) { opts.hour = "2-digit"; opts.minute = "2-digit"; }
  return new Intl.DateTimeFormat("ar-EG", opts).format(d);
}

export function relTime(v) {
  if (!v) return "—";
  const d = new Date(v);
  if (isNaN(d)) return "—";
  const diff = (Date.now() - d.getTime()) / 1000;
  if (diff < 60) return "الآن";
  if (diff < 3600) return `منذ ${num(Math.floor(diff / 60))} دقيقة`;
  if (diff < 86400) return `منذ ${num(Math.floor(diff / 3600))} ساعة`;
  if (diff < 86400 * 30) return `منذ ${num(Math.floor(diff / 86400))} يوم`;
  return date(v);
}

export function initials(name = "") {
  const parts = String(name).trim().split(/\s+/).filter(Boolean);
  if (!parts.length) return "؟";
  if (parts.length === 1) return parts[0].slice(0, 2);
  return (parts[0][0] || "") + (parts[1][0] || "");
}

export function phone(v = "") {
  const s = String(v).replace(/\D/g, "");
  if (s.length === 11 && s.startsWith("01")) return `${s.slice(0, 4)} ${s.slice(4, 7)} ${s.slice(7)}`;
  return v || "—";
}

export function titleCaseStatus(s = "") {
  return String(s).replace(/_/g, " ");
}

export function maskPhone(v = "") {
  const s = String(v);
  return s.length > 6 ? s.slice(0, 4) + "•••" + s.slice(-2) : s;
}

const ACTION_AR = {
  INSERT: "إضافة", UPDATE: "تعديل", DELETE: "حذف",
  CATEGORY_SAVE: "حفظ قسم", CATEGORIES_ACTIVATE: "تفعيل قسم", SERVICE_SAVE: "حفظ خدمة",
  FIELD_SAVE: "حفظ سؤال", FIELD_DELETE: "حذف سؤال",
  SERVICE_AREA_SET: "تحديد تغطية خدمة", SERVICE_AREA_CLEAR: "مسح تغطية خدمة",
  SERVICE_REQUIREMENT_SAVE: "حفظ مستند مطلوب للخدمة",
  SPECIALIZATION_SAVE: "حفظ تخصص", PROVIDER_SPECIALIZATIONS: "تعديل تخصصات مزوّد",
  CATEGORY_MEDIA_SET: "ربط صورة قسم", SERVICE_MEDIA_SET: "ربط صورة خدمة",
  CATEGORY_MEDIA_CLEAR: "إزالة صورة قسم", SERVICE_MEDIA_CLEAR: "إزالة صورة خدمة",
  PLACE_SAVE: "حفظ مكان",
  USER_SET: "تعديل مستخدم", USER_UPDATE: "تعديل مستخدم", USER_ROLES_SET: "تعيين أدوار",
  ROLE_SET: "تعيين دور", ROLES_SET: "تعيين أدوار",
  BAN: "حظر مستخدم", UNBAN: "فك حظر", BLOCK: "حظر", UNBLOCK: "فك حظر",
  SET_TEST_MODE: "تغيير وضع الاختبار",
  PROVIDER_REVIEW: "مراجعة مزوّد", PROVIDER_POINTS: "تعديل نقاط مزوّد",
  DOC_REVIEW: "مراجعة مستند", DOC_REQUEST: "طلب مستند من مزوّد",
  APPROVE: "اعتماد", REJECT: "رفض",
  COMMISSION_STATUS: "تغيير حالة عمولة", COMMISSION_SET: "تعديل نسبة العمولة",
  COLLECTION_RECORD: "تسجيل تحصيل", COLLECTION_REVERSE: "عكس تحصيل",
  COLLECTION_APPROVE: "اعتماد تحصيل", COLLECTION_REJECT: "رفض تحصيل",
  COMMISSION_SETTLE: "تكوين تسوية عمولة", COMMISSION_SETTLEMENT_RECORD: "تسجيل تسوية عمولة",
  COMMISSION_SETTLEMENT_REVERSE: "عكس تسوية عمولة",
  PAYOUT_CREATE: "تكوين تسوية مزوّد", PAYOUT_PAID: "تحويل تسوية مزوّد", PAYOUT_SET: "تعديل تسوية مزوّد",
  REFUND_APPROVE: "اعتماد استرداد", REFUND_REJECT: "رفض استرداد", REFUND_DECIDE: "قرار استرداد",
  DISPUTE_RESOLVE: "قرار شكوى",
  LOCAL_POST_SAVE: "حفظ منشور محلي", LOCAL_POST_SET_STATUS: "تغيير حالة منشور محلي",
  PUBLISH_DUE_POSTS: "نشر المنشورات المجدولة", PUBLISH: "نشر",
  JOB_LISTING_SAVE: "حفظ فرصة عمل", JOB_LISTING_SET_STATUS: "تغيير حالة فرصة عمل",
  REPORT_RESOLVE: "حل بلاغ", REPORT_REPLY: "رد على بلاغ", REPORT_ESCALATE: "تصعيد بلاغ",
  REVIEW_MODERATE: "مراجعة تقييم", REVIEW_HIDE: "إخفاء تقييم", REVIEW_SHOW: "إظهار تقييم",
  NOTIFY: "إرسال إشعار", NOTIFY_TEMPLATE: "إرسال إشعار من قالب",
  TEMPLATE_SAVE: "حفظ قالب إشعار", CMS_PAGE_SAVE: "حفظ صفحة محتوى",
  BANNER_SAVE: "حفظ بانر", FAQ_SAVE: "حفظ سؤال شائع", FEATURE_FLAG_SET: "تغيير مفتاح ميزة",
  SETTINGS_PATCH: "تعديل إعدادات", SETTINGS_SET: "حفظ إعدادات",
  RETENTION_RUN: "تشغيل سياسة الاحتفاظ",
  TEST_ROW_DELETE: "مسح صف اختبار", ORDER_INTERVENE: "تدخّل في طلب", JOB_INTERVENE: "تدخّل في شغلانة",
  ADMIN_ORDER_INTERVENE: "تدخّل في طلب", ADMIN_JOB_INTERVENE: "تدخّل في شغلانة",
  USER_SET_TEST: "تعليم حساب كاختباري",
};

const ENTITY_AR = {
  svc_categories: "الأقسام", svc_services: "الخدمات", svc_service_fields: "الأسئلة",
  svc_service_areas: "تغطية الخدمات", svc_service_requirements: "مستندات الخدمات",
  svc_specializations: "التخصصات", svc_profiles: "المستخدمين", svc_providers: "المزوّدين",
  svc_provider_docs: "مستندات المزوّدين", svc_orders: "الطلبات", svc_jobs: "الشغلانات",
  svc_quotes: "العروض", svc_commissions: "العمولات", svc_collections: "التحصيل",
  svc_payouts: "التسويات", svc_refunds: "الاستردادات", svc_disputes: "الشكاوى",
  svc_receipts: "الإيصالات", svc_settings: "الإعدادات", svc_local_posts: "المحتوى المحلي",
  svc_job_listings: "فرص العمل", svc_reviews: "التقييمات", svc_reports: "البلاغات",
  svc_areas: "المناطق", svc_villages: "القرى", svc_admins: "الإدارة",
  svc_notifications: "الإشعارات", svc_notification_templates: "قوالب الإشعارات",
  svc_cms_pages: "صفحات المحتوى", svc_banners: "البانرات", svc_faqs: "الأسئلة الشائعة",
  svc_feature_flags: "مفاتيح الميزات", svc_users: "المستخدمين",
  category_field: "أسئلة الأقسام", service_requirement: "مستندات الخدمات",
  service_area: "تغطية الخدمات", category_media: "صور الأقسام", service_media: "صور الخدمات",
  commission_settlement: "تسويات العمولات", commission_settlements: "تسويات العمولات",
  collection: "التحصيل", collections: "التحصيل", commission: "العمولات", commissions: "العمولات",
  report: "البلاغات", reports: "البلاغات", review: "التقييمات", reviews: "التقييمات",
  local_post: "المحتوى المحلي", local_posts: "المحتوى المحلي",
  notification_template: "قوالب الإشعارات", cms_page: "صفحات المحتوى", cms_pages: "صفحات المحتوى",
  banner: "البانرات", banners: "البانرات", faq: "الأسئلة الشائعة", faqs: "الأسئلة الشائعة",
  feature_flag: "مفاتيح الميزات", feature_flags: "مفاتيح الميزات",
  category: "الأقسام", categories: "الأقسام", service: "الخدمات", services: "الخدمات",
  provider: "المزوّدين", providers: "المزوّدين", order: "الطلبات", orders: "الطلبات",
  job: "الشغلانات", jobs: "الشغلانات", user: "المستخدمين", users: "المستخدمين",
  place: "الأماكن", places: "الأماكن", setting: "الإعدادات", settings: "الإعدادات",
  doc: "المستندات", docs: "المستندات", payout: "التسويات", payouts: "التسويات",
  refund: "الاستردادات", refunds: "الاستردادات", dispute: "الشكاوى", disputes: "الشكاوى",
  job_listing: "فرص العمل", job_listings: "فرص العمل", retention: "سياسة الاحتفاظ",
};
const ENTITY_EXTRA = {
  user_roles: "أدوار المستخدمين", users: "المستخدمين", profiles: "المستخدمين", roles: "الأدوار",
  orders: "الطلبات", jobs: "الشغلانات", quotes: "العروض", providers: "المزوّدين",
  provider_docs: "مستندات المزوّدين", reports: "البلاغات", settings: "الإعدادات",
  posts: "المنشورات", listings: "فرص العمل", offers: "العروض", complaints: "الشكاوى",
  contact_blocks: "سجل التواصل", services: "الخدمات", categories: "الأقسام",
  areas: "المناطق", villages: "القرى", reviews: "التقييمات", notifications: "الإشعارات",
};
Object.assign(ENTITY_AR, ENTITY_EXTRA);


/* ترجمة أكواد الإجراءات اللي مش في القاموس: بادئة/لاحقة معروفة + اسم الكيان */
const VERB_PREFIX = [
  [/^(ADD|INSERT|ATTACH)_TO_/, "إضافة إلى"],
  [/^(DELETE|REMOVE|DETACH)_FROM_/, "حذف من"],
  [/^(DELETE|REMOVE)_/, "حذف"],
  [/^(ADD|INSERT|CREATE)_/, "إضافة"],
  [/^(UPDATE|EDIT|PATCH)_/, "تعديل"],
  [/^(SET|TOGGLE)_/, "تغيير"],
  [/^(APPROVE|ACCEPT)_/, "اعتماد"],
  [/^(REJECT|DENY)_/, "رفض"],
  [/^(SEND|NOTIFY)_/, "إرسال إشعار"],
  [/^(PUBLISH|HIDE|ARCHIVE)_/, "تغيير حالة"],
];
function arabizeActionKey(key) {
  if (!key) return "";
  for (const [re, ar] of VERB_PREFIX) {
    if (re.test(key)) {
      const rest = key.replace(re, "");
      if (!rest) return ar;
      const ent = ENTITY_AR[rest.toLowerCase()] || ENTITY_AR[rest.toLowerCase().replace(/^svc_/, "")] || "";
      return ent ? `${ar} ${ent}` : ar;
    }
  }
  if (/_SEND$/.test(key)) return "إرسال إشعار";
  return "";
}

export function actionLabel(raw) {
  const s = String(raw || "").trim();
  if (!s) return "—";
  let [op, ...rest] = s.split(/[:·]/).map((x) => x.trim()).filter(Boolean);
  if (op.includes(".")) {           // زي admin.user_set — ناخد آخر جزء كإجراء
    const segs = op.split(".").map((x) => x.trim()).filter(Boolean);
    const last = segs.pop();
    if (ACTION_AR[last.toUpperCase()]) op = last;
  }
  const key = op.toUpperCase();
  const tailAsAction = rest.length && ACTION_AR[rest[0].toUpperCase()] ? rest.shift() : "";
  const head = (tailAsAction && ACTION_AR[tailAsAction.toUpperCase()]) || ACTION_AR[key] || arabizeActionKey(key) || op.replace(/_/g, " ");
  const tail = rest.map((x) => {
    const bare = x.toLowerCase().replace(/^svc_/, "");
    return ENTITY_AR[x.toLowerCase()] || ENTITY_AR[bare] || x;
  }).filter(Boolean);
  if (!tail.length) return head;
  if (key === "INSERT") return `إضافة في ${tail.join(" · ")}`;
  if (key === "UPDATE") return `تعديل في ${tail.join(" · ")}`;
  if (key === "DELETE") return `حذف من ${tail.join(" · ")}`;
  return `${head} · ${tail.join(" · ")}`;
}

export function entityLabel(raw) {
  const s = String(raw || "").trim();
  if (!s) return "—";
  const bare = s.replace(/^svc_/, "");
  return ENTITY_AR[s] || ENTITY_AR[bare] || ENTITY_AR[`svc_${s}`] || s;
}

/* محو التخزين في سجل التدقيق: عدّاد الكائنات المحذوفة، والفشل المسموح.
   الاتنين بيتعرضوا كحدث له معنى، مش كمفتاح خام. */
export const STORAGE_AR = {
  storage_objects_deleted: "كائنات التخزين المحذوفة",
  storage_error: "فشل محو التخزين",
};

export function storageLabel(key) {
  return STORAGE_AR[key] || String(key || "").replace(/_/g, " ");
}
