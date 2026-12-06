/* هوية الأدمن الحالية وصلاحياته الظاهرة في الواجهة.
   الصلاحية النهائية دايمًا على السيرفر — ده بس لإظهار/إخفاء الأزرار. */
export const me = { current: null };

export function setMe(admin) { me.current = admin || null; }

export function adminLevel() {
  const a = me.current;
  return String(a?.adminLevel || a?.raw?.admin_level || a?.role || "").toLowerCase();
}

/* التسوية المالية اليدوية: مدير عام أو مالي بس (قرار محمد ٦ ديسمبر) */
export function canSettleManually() {
  if (Array.isArray(me.current?.permissions) && me.current.permissions.length) {
    return can("finance.settlements");
  }
  return ["super", "super_admin", "owner", "finance", "finance_admin"].includes(adminLevel());
}

/* صلاحية من قايمة permissions الحقيقية اللي بترجع من svc_me */
export function can(perm) {
  const list = me.current?.permissions || [];
  return Array.isArray(list) && list.includes(perm);
}

export function isSuper() {
  return ["super", "super_admin", "owner"].includes(adminLevel());
}
