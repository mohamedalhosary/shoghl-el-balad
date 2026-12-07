/* كشف رفض الصلاحية من شكل رد الباك اند.
   ملف ورقة: مفيش أي import هنا، عشان أي خطأ في مكان تاني مايجرّش الملف ده معاه.
   الباك اند بيرمي الرفض كـ P0001 + status 400 برسالة عربية «مش عندك صلاحية: finance.read».
   اسم الصلاحية بيتقري من رسالة السيرفر نفسها — مفيش قايمة ثابتة في الواجهة،
   فأي صلاحية جديدة بتظهر باسمها من غير تعديل كود. */
export function denialOf(err) {
  const msg = String(err?.rawMessage || err?.message || "");
  const code = String(err?.code || "");
  const m = msg.match(/صلاحية\s*:?\s*([A-Za-z0-9_.]+)/);
  const isDenial = !!m || code === "42501" || Number(err?.status) === 403 || /permission denied|not authorized|row-level security/i.test(msg);
  if (!isDenial) return null;
  return { permission: m ? m[1] : "", message: msg };
}
