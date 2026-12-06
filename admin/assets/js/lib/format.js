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
  SERVICE_AREA_SET: "تحديد تغطية خدمة", SERVICE_AREA_CLEAR: "مسح تغطية خدمة",
  BAN: "حظر مستخدم", UNBAN: "فك حظر", BLOCK: "حظر", UNBLOCK: "فك حظر",
  ROLE_SET: "تعيين دور", ROLES_SET: "تعيين أدوار",
  APPROVE: "اعتماد", REJECT: "رفض", PUBLISH: "نشر",
  COLLECTION_APPROVE: "اعتماد تحصيل", COLLECTION_REJECT: "رفض تحصيل",
  PAYOUT_CREATE: "تكوين تسوية", PAYOUT_PAID: "تحويل تسوية",
  REFUND_APPROVE: "اعتماد استرداد", REFUND_REJECT: "رفض استرداد",
  DISPUTE_RESOLVE: "قرار نزاع", REVIEW_HIDE: "إخفاء تقييم", REVIEW_SHOW: "إظهار تقييم",
  PROVIDER_REVIEW: "مراجعة مزوّد", SETTINGS_PATCH: "تعديل إعدادات",
  CATEGORY_SAVE: "حفظ قسم", SERVICE_SAVE: "حفظ خدمة", FIELD_SAVE: "حفظ سؤال",
  FIELD_DELETE: "حذف سؤال", PLACE_SAVE: "حفظ مكان",
};

const ENTITY_AR = {
  svc_categories: "الأقسام", svc_services: "الخدمات", svc_service_fields: "الأسئلة",
  svc_service_areas: "تغطية الخدمات", svc_service_requirements: "مستندات الخدمات",
  svc_specializations: "التخصصات", svc_profiles: "المستخدمون", svc_providers: "المزوّدون",
  svc_provider_docs: "مستندات المزوّدين", svc_orders: "الطلبات", svc_jobs: "الشغلانات",
  svc_quotes: "العروض", svc_commissions: "العمولات", svc_collections: "التحصيل",
  svc_payouts: "التسويات", svc_refunds: "الاستردادات", svc_disputes: "النزاعات",
  svc_receipts: "الإيصالات", svc_settings: "الإعدادات", svc_local_posts: "المحتوى المحلي",
  svc_job_listings: "فرص العمل", svc_reviews: "التقييمات", svc_reports: "البلاغات",
  svc_areas: "المناطق", svc_villages: "القرى", svc_admins: "الإدارة",
  service: "الخدمات", category: "الأقسام", provider: "المزوّدون", order: "الطلبات",
  job: "الشغلانات", user: "المستخدمون", place: "الأماكن", setting: "الإعدادات",
};

export function actionLabel(raw) {
  const s = String(raw || "").trim();
  if (!s) return "—";
  const [op, ...rest] = s.split(/[:·]/).map((x) => x.trim()).filter(Boolean);
  const head = ACTION_AR[op.toUpperCase()] || op.replace(/_/g, " ");
  const tail = rest.map((x) => ENTITY_AR[x] || x).filter(Boolean);
  return tail.length ? `${head} · ${tail.join(" · ")}` : head;
}

export function entityLabel(raw) {
  const s = String(raw || "").trim();
  if (!s) return "—";
  return ENTITY_AR[s] || s;
}
