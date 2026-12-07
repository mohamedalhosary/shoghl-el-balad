/* بيانات مساعدة: قوايم اختيار، كتالوج، أماكن، تخصصات.
   فشلها مش بيسقّط الشاشة، بس ممنوع يتحوّل لـ«فاضي» في صمت:
   كل فشل بيتسجّل، ورفض الصلاحية بيطلع تنبيه فوق الشاشة. */
import { denialOf } from "./denial.js";

let denials = new Map();

export function resetSoftDenials() { denials = new Map(); }

export function takeSoftDenials() {
  const out = [...denials.values()];
  denials = new Map();
  return out;
}

/* تسجيل فشل قراءة مساعدة عشان يطلع في تنبيه الشاشة */
export function recordSoftFailure(err) {
  const dn = denialOf(err);
  const key = dn ? (dn.permission || "denied") : "__error__";
  denials.set(key, { permission: dn ? dn.permission : "", message: dn ? dn.message : String(err?.message || err) });
}

export async function softData(promise, fallback) {
  try {
    return await promise;
  } catch (e) {
    recordSoftFailure(e);
    return fallback;
  }
}
