/* HTTP + جلسة الدخول + طبقة البيانات */
import { CONFIG } from "../config.js";

const url = (p) => CONFIG.SUPABASE_URL.replace(/\/$/, "") + p;

export class ApiError extends Error {
  constructor(message, { status = 0, code = "", details = "", hint = "" } = {}) {
    super(message);
    this.name = "ApiError";
    this.status = status;
    this.code = code;
    this.details = details;
    this.hint = hint;
  }
}

/* بجرّب أول دالة متاحة من قايمة أسماء (للدوال اللي لسه هتنزل) */
export async function rpcAny(names, params) {
  let last = null;
  for (const name of names) {
    try { return { ok: true, name, data: await rpc(name, params) }; }
    catch (e) {
      last = e;
      if (e.code !== "PGRST202" && e.status !== 404) throw e;
    }
  }
  return { ok: false, error: last };
}

/* ---------------- تعريب رسائل الخطأ ---------------- */
const PG_AR = {
  "23502": "فيه حقل مطلوب ناقص. كمّله وجرّب تاني.",
  "23503": "مش قادرين نحفظ: العنصر ده مربوط بحاجة مش موجودة.",
  "23505": "الاسم أو الكود مستخدم قبل كده. غيّره وجرّب تاني.",
  "23514": "القيمة دي مش مسموحة في الحقل. راجع القواعد.",
  "42501": "مش مسموح لك بالإجراء ده.",
  "42P01": "حصلت مشكلة في النظام. بلّغ الدعم.",
  "42703": "حصلت مشكلة في النظام. بلّغ الدعم.",
  "PGRST202": "حصلت مشكلة في النظام. بلّغ الدعم.",
  "PGRST204": "حصلت مشكلة في النظام. بلّغ الدعم.",
  "PGRST205": "الحاجة دي لسه مش متاحة في النظام. حدّث الصفحة، ولو فضلت المشكلة كلّم الدعم.",
};

const hasArabic = (t) => /[\u0600-\u06FF]/.test(String(t || ""));

export function arabizeError(message, code = "") {
  const msg = String(message || "");
  if (hasArabic(msg)) return msg;                       // رسالة الباك اند عربية أصلًا
  if (PG_AR[code]) return PG_AR[code];
  if (/permission denied|not authorized|row-level security/i.test(msg)) return "مش مسموح لك بالإجراء ده.";
  if (/JWT expired|invalid JWT|invalid claim/i.test(msg)) return "انتهت الجلسة. سجّل الدخول تاني.";
  if (/Could not find the function/i.test(msg)) return "الحاجة دي لسه مش متاحة في النظام. حدّث الصفحة، ولو فضلت المشكلة كلّم الدعم.";
  if (/Could not find the table/i.test(msg)) return "الحاجة دي لسه مش متاحة في النظام. حدّث الصفحة، ولو فضلت المشكلة كلّم الدعم.";
  if (/violates not-null/i.test(msg)) return "فيه حقل مطلوب ناقص. كمّله وجرّب تاني.";
  if (/violates check constraint/i.test(msg)) return "القيمة دي مش مسموحة في الحقل. راجع القواعد.";
  if (/violates foreign key/i.test(msg)) return "مش قادرين نحفظ: العنصر ده مربوط بحاجة مش موجودة.";
  if (/duplicate key|violates unique/i.test(msg)) return "العنصر موجود بالفعل. غيّر الاسم أو الكود.";
  if (/Failed to fetch|NetworkError|Load failed/i.test(msg)) return "مش قادرين نوصل للسيرفر. اتأكد من النت وجرّب تاني.";
  if (/invalid login credentials/i.test(msg)) return "الإيميل أو كلمة السر مش صح. راجعهم وجرّب تاني.";
  if (/Email not confirmed/i.test(msg)) return "الإيميل لسه ما اتأكدش.";
  return code ? `مش عارفين إيه اللي حصل (كود ${code}). جرّب تاني، ولو كرر ابعت الكود ده للدعم.` : "مش عارفين إيه اللي حصل. جرّب تاني.";
}

/* ---------------- الجلسة ---------------- */
export const session = {
  data: null,

  load() {
    try {
      const raw = localStorage.getItem(CONFIG.SESSION_KEY);
      this.data = raw ? JSON.parse(raw) : null;
    } catch {
      this.data = null;
    }
    return this.data;
  },

  save(data) {
    this.data = data;
    if (data) localStorage.setItem(CONFIG.SESSION_KEY, JSON.stringify(data));
    else localStorage.removeItem(CONFIG.SESSION_KEY);
  },

  clear() {
    this.data = null;
    localStorage.removeItem(CONFIG.SESSION_KEY);
  },

  get token() {
    return this.data?.access_token || "";
  },

  get expired() {
    if (!this.data?.expires_at) return false;
    return Date.now() / 1000 > this.data.expires_at - 45;
  },
};

/* ---------------- طلب أساسي ---------------- */
async function raw(path, { method = "GET", body, headers = {}, auth = true, timeout = 20000 } = {}) {
  const ctrl = new AbortController();
  const t = setTimeout(() => ctrl.abort(), timeout);
  const h = {
    apikey: CONFIG.SUPABASE_KEY,
    Accept: "application/json",
    ...headers,
  };
  if (body !== undefined) h["Content-Type"] = "application/json";
  if (auth) h.Authorization = `Bearer ${session.token || CONFIG.SUPABASE_KEY}`;

  let res;
  try {
    res = await fetch(url(path), {
      method,
      headers: h,
      body: body === undefined ? undefined : JSON.stringify(body),
      signal: ctrl.signal,
    });
  } catch (e) {
    clearTimeout(t);
    throw new ApiError(
      e.name === "AbortError" ? "السيرفر اتأخر في الرد. جرّب تاني." : "مش قادرين نوصل للسيرفر. اتأكد من النت وجرّب تاني.",
      { code: "network" }
    );
  }
  clearTimeout(t);

  const text = await res.text();
  let data = null;
  if (text) {
    try { data = JSON.parse(text); } catch { data = text; }
  }

  if (!res.ok) {
    const rawMsg = data?.message || data?.error_description || data?.msg || `خطأ ${res.status}`;
    const code = data?.code || data?.error || "";
    const msg = arabizeError(rawMsg, code);
    const err = new ApiError(msg, {
      status: res.status,
      code,
      details: data?.details || "",
      hint: data?.hint || "",
    });
    err.rawMessage = rawMsg;
    throw err;
  }
  return { data, headers: res.headers, status: res.status };
}

/* ---------------- مصادقة ---------------- */
function normalizeSession(payload) {
  const now = Math.floor(Date.now() / 1000);
  return {
    access_token: payload.access_token,
    refresh_token: payload.refresh_token,
    expires_at: payload.expires_at || now + (payload.expires_in || 3600),
    user: payload.user || null,
  };
}

export async function signIn(email, password) {
  const { data } = await raw("/auth/v1/token?grant_type=password", {
    method: "POST",
    body: { email: email.trim(), password },
    auth: false,
  });
  const s = normalizeSession(data);
  session.save(s);
  return s;
}

export async function refreshSession() {
  if (!session.data?.refresh_token) return null;
  try {
    const { data } = await raw("/auth/v1/token?grant_type=refresh_token", {
      method: "POST",
      body: { refresh_token: session.data.refresh_token },
      auth: false,
    });
    const s = normalizeSession({ ...data, user: data.user || session.data.user });
    session.save(s);
    return s;
  } catch (e) {
    /* ٤٠٠/٤٠١ = الـrefresh token نفسه بايظ → امسح الجلسة.
       شبكة أو ٥٠٠ = معرفناش نسأل → سيب الجلسة، والفشل يطلع لفوق كخطأ مواصلات. */
    const st = Number(e?.status || 0);
    if (st === 400 || st === 401 || st === 403) { session.clear(); return null; }
    throw e;
  }
}

export async function ensureFresh() {
  if (session.data && session.expired) {
    const s = await refreshSession();
    if (!s) throw new ApiError("انتهت الجلسة. سجّل الدخول من جديد.", { status: 401 });
  }
}

/* الخروج: الجلسة المحلية بتتقفل فورًا — مش مستنية شبكة.
   تبليغ السيرفر بيحصل بعدها بالتوكن المحفوظ، ولو فشل الخروج بيبقى تم برضه. */
export async function signOut({ token = session.token } = {}) {
  session.clear();
  if (!token) return;
  try {
    await fetch(url("/auth/v1/logout"), {
      method: "POST",
      headers: { apikey: CONFIG.SUPABASE_KEY, Authorization: `Bearer ${token}` },
      keepalive: true,
    });
  } catch { /* السيرفر مش شرط للخروج */ }
}

/* ---------------- PostgREST ---------------- */
function qs(params = {}) {
  const sp = new URLSearchParams();
  for (const [k, v] of Object.entries(params)) {
    if (v === undefined || v === null || v === "") continue;
    sp.set(k, String(v));
  }
  const s = sp.toString();
  return s ? `?${s}` : "";
}

export async function select(table, { columns = "*", filters = {}, order, limit, offset, count = false, single = false } = {}) {
  await ensureFresh();
  const query = { select: columns, ...filters };
  if (order) query.order = order;
  if (limit != null) query.limit = limit;
  if (offset != null) query.offset = offset;
  const headers = {};
  if (count) headers.Prefer = "count=exact";
  if (single) headers.Accept = "application/vnd.pgrst.object+json";

  const { data, headers: resHeaders } = await raw(`/rest/v1/${table}${qs(query)}`, { headers });
  let total = null;
  const cr = resHeaders.get("content-range");
  if (cr && cr.includes("/")) {
    const part = cr.split("/")[1];
    if (part !== "*") total = Number(part);
  }
  return { rows: Array.isArray(data) ? data : data ? [data] : [], total };
}

export async function rpc(name, args = {}) {
  await ensureFresh();
  const { data } = await raw(`/rest/v1/rpc/${name}`, { method: "POST", body: args });
  return data;
}

export async function update(table, id, patch) {
  await ensureFresh();
  const { data } = await raw(`/rest/v1/${table}?id=eq.${encodeURIComponent(id)}`, {
    method: "PATCH",
    body: patch,
    headers: { Prefer: "return=representation" },
  });
  return data;
}

export async function insert(table, row) {
  await ensureFresh();
  const { data } = await raw(`/rest/v1/${table}`, {
    method: "POST",
    body: row,
    headers: { Prefer: "return=representation" },
  });
  return data;
}

export async function remove(table, id) {
  await ensureFresh();
  await raw(`/rest/v1/${table}?id=eq.${encodeURIComponent(id)}`, { method: "DELETE" });
}

/* ---------------- تصدير CSV ---------------- */
export function toCsv(rows, columns) {
  const esc = (v) => {
    const s = v === null || v === undefined ? "" : String(v);
    return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  const head = columns.map((c) => esc(c.label || c.key)).join(",");
  const body = rows.map((r) => columns.map((c) => esc(typeof c.value === "function" ? c.value(r) : r[c.key])).join(",")).join("\n");
  // BOM عشان Excel يقرأ العربي صح
  return "\uFEFF" + head + "\n" + body;
}

export function downloadCsv(filename, csv) {
  const blob = new Blob([csv], { type: "text/csv;charset=utf-8;" });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 2000);
}

/* ---------------- رفع صور الكتالوج (bucket: svc-catalog-images) ---------------- */
export const CATALOG_BUCKET = "svc-catalog-images";
const MIME_EXT = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp" };
export const MAX_IMAGE_BYTES = 2 * 1024 * 1024;

export function checkImage(file) {
  if (!file) return "اختار صورة الأول.";
  if (!MIME_EXT[file.type]) return "نوع الملف مش مسموح — المسموح: JPG أو PNG أو WebP";
  if (file.size > MAX_IMAGE_BYTES) return `حجم الصورة ${(file.size / 1048576).toFixed(2)} ميجا — الحد الأقصى ٢ ميجا`;
  return "";
}

export async function uploadCatalogImage(file, { prefix = "categories", slug = "img" } = {}) {
  const bad = checkImage(file);
  if (bad) throw new ApiError(bad);
  if (session.expired) { try { await refreshSession(); } catch { /* الرفع هيرجّع الخطأ */ } }
  const ext = MIME_EXT[file.type];
  const safe = String(slug || "img").toLowerCase().replace(/[^a-z0-9-]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 40) || "img";
  const path = `${prefix}/${safe}-${Date.now()}.${ext}`;
  const res = await fetch(url(`/storage/v1/object/${CATALOG_BUCKET}/${path}`), {
    method: "POST",
    headers: {
      apikey: CONFIG.SUPABASE_KEY,
      Authorization: `Bearer ${session.token}`,
      "Content-Type": file.type,
      "x-upsert": "false",
      "cache-control": "3600",
    },
    body: file,
  });
  if (!res.ok) {
    let msg = "";
    try { const j = await res.json(); msg = j.message || j.error || ""; } catch { msg = ""; }
    throw new ApiError(`فشل رفع الصورة: ${msg || "خطأ " + res.status}`, { status: res.status });
  }
  return { path, publicUrl: url(`/storage/v1/object/public/${CATALOG_BUCKET}/${path}`) };
}
