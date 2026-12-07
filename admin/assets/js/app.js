/* التطبيق: الدخول، التنقل، التوجيه */
import { CONFIG, RPCS } from "./config.js";
import { session, signIn, signOut, rpc, select } from "./lib/api.js";
import { $, $$, h, clear, toast, mountIcons, errorState, icon } from "./lib/ui.js";
import { initials } from "./lib/format.js";
import { VERSION } from "./version.js";
import { resetSoftDenials, takeSoftDenials } from "./lib/soft.js";
import { refsNotice } from "./lib/parts.js";
import { denialOf } from "./lib/denial.js";

import dashboard from "./pages/dashboard.js";
import users from "./pages/users.js";
import providers from "./pages/providers.js";
import docs from "./pages/docs.js";
import catalog from "./pages/catalog.js";
import locations from "./pages/locations.js";
import orders from "./pages/orders.js";
import jobs from "./pages/jobs.js";
import finance from "./pages/finance.js";
import payments from "./pages/payments.js";
import notifications from "./pages/notifications.js";
import community from "./pages/community.js";
import moderation from "./pages/moderation.js";
import audit from "./pages/audit.js";
import reports from "./pages/reports.js";
import settings from "./pages/settings.js";
import cms from "./pages/cms.js";
import retention from "./pages/retention.js";
import analytics from "./pages/analytics.js";
import suggestions from "./pages/place-suggestions.js";
import errorsPage from "./pages/errors.js";
import { setMe } from "./lib/me.js";

const PAGES = { dashboard, users, providers, docs, catalog, locations, orders, jobs, finance, payments, notifications, community, moderation, audit, errors: errorsPage, reports, settings, cms, retention, analytics, suggestions };

export const state = {
  admin: null,      // { id, name, email, role }
  route: "dashboard",
  online: true,
};

/* ---------------- الدخول ---------------- */
function showLogin(message) {
  $("#app-view").hidden = true;
  $("#login-view").hidden = false;
  /* زرار الخروج بيرجع لحالته لو دخلنا تاني */
  const lb = $("#logout-btn");
  if (lb) { lb.disabled = false; lb.textContent = "تسجيل الخروج"; }
  if (message) {
    const box = $("#login-error");
    box.textContent = message;
    box.hidden = false;
  }
}

function showApp() {
  $("#login-view").hidden = true;
  $("#app-view").hidden = false;
}

/* ٤٠١/٤٠٣/٤٢٥٠١ = المستخدم مش من حقه يكون هنا → امسح الجلسة.
   أي حاجة تانية (شبكة، ٥٠٠، timeout) = معرفناش نسأل → سيب الجلسة زي ما هي.

   ملاحظة مقصودة: ٤٠٠ مش في القايمة دي، ومش هتتضاف.
   الدالة دي بتشتغل على نداء RPC (svc_me) — والـ٤٠٠ هناك معناها الطلب نفسه غلط،
   مش إن التوكن ميت. مسح الجلسة عليه يطرد واحد توكنه سليم.
   الـ٤٠٠ مكانه في refreshSession (lib/api.js) لأن هناك ٤٠٠ = refresh token بايظ فعلًا. */
function isAuthFailure(e) {
  const st = Number(e?.status || 0);
  if (st === 401 || st === 403) return true;
  if (String(e?.code || "") === "42501") return true;
  return false;
}

async function bootSession() {
  const s = session.load();
  if (!s?.access_token) return { ok: false };

  // الدور من السيرفر بس: اللوحة ما بتتفتحش غير لما السيرفر يقول is_admin = true
  try {
    const me = await loadMe();
    if (me?.isAdmin !== true) {
      session.clear();
      state.admin = null;
      return { ok: false };
    }
    state.admin = me;
    setMe(me);
    return { ok: true };
  } catch (e) {
    if (isAuthFailure(e)) {
      session.clear();
      state.admin = null;
      return { ok: false };
    }
    /* رفض صلاحية مش فشل شبكة: لو السيرفر قال «مش عندك صلاحية»، الرسالة
       لازم تقول كده — مش «مش قادر أوصل للسيرفر» اللي بتخلي اللي بيصلّح
       يدوّر في المكان الغلط. */
    const dn = denialOf(e);
    if (dn) return { ok: false, denied: dn };
    /* فشل مواصلات: القشرة لسه مقفولة، بس الجلسة بتفضل مكانها عشان
       ما نطردش الأدمن على شبكة وحشة. */
    return { ok: false, error: e };
  }
}

/* رسالة فشل مواصلات + زرار «جرّب تاني» — من غير ما نمسح الجلسة */
function showTransient(message) {
  showLogin(message || "مش قادر أوصل للسيرفر. اتأكد من الشبكة وجرّب تاني.");
  const box = $("#login-error");
  if (!box) return;
  box.append(h("button", {
    class: "btn btn--soft btn--sm",
    type: "button",
    style: { marginTop: "10px" },
    onclick: () => location.reload(),
  }, "جرّب تاني"));
}

async function loadMe() {
  const me = await rpc(RPCS.me, {});
  if (!me) throw new Error("no me");
  const norm = normalizeMe(me);
  /* setMe هنا مش في مكان النداء: أي مسار بيعمل دخول لازم يحدّث صلاحيات الواجهة.
     زمان كانت بتتنادى في bootSession بس، فالدخول الجديد كان بيسيب me.current فاضي،
     وكل بوابة can() تفضل مقفولة لحد ما الصفحة تتعمل لها إعادة تحميل. */
  setMe(norm);
  return norm;
}

function normalizeMe(x) {
  const src = x.profile || x.user || x;
  return {
    isAdmin: x.is_admin ?? src.is_admin ?? undefined,
    id: src.id || src.user_id || session.data?.user?.id,
    name: src.full_name || src.name || src.display_name || session.data?.user?.email || "مدير",
    email: src.email || session.data?.user?.email || "",
    role: x.role || src.role || src.admin_role || "admin",
    adminLevel: x.admin_level || src.admin_level || null,
    permissions: Array.isArray(x.permissions) ? x.permissions : (Array.isArray(src.permissions) ? src.permissions : []),
    raw: x,
  };
}

function renderWhoami() {
  const box = $("#whoami");
  if (!box || !state.admin) return;
  clear(box);
  box.append(
    h("span", { class: "avatar" }, initials(state.admin.name)),
    h("span", {}, h("b", { title: state.admin.name }, state.admin.name), h("small", { title: roleLabel(state.admin.role) }, roleLabel(state.admin.role)))
  );
}

/* بصمة النسخة في تذييل القايمة — بتتحدّث من assets/js/version.js */
function renderVersion() {
  const box = $("#app-version");
  if (!box) return;
  const release = String(VERSION.release || "").trim();
  const when = VERSION.committed_at ? new Date(VERSION.committed_at) : null;
  const whenTxt = when && !isNaN(when)
    ? when.toLocaleString("ar-EG", { day: "numeric", month: "long", hour: "numeric", minute: "2-digit" })
    : "";
  // لو وقت الكوميت مش مسجّل، بنعرض اسم النشرة بس. مفيش وقت مزوّف ومفيش شرطة
  // بتوحي إن فيه رقم، لأن المرجع لازم يكون قابل للإثبات.
  box.textContent = whenTxt
    ? `${release || "بدون اسم نشرة"} · ${whenTxt}`
    : (release || "بدون اسم نشرة");
  box.title = `release (tag): ${release || "—"}\ncommitted_at: ${VERSION.committed_at || "مش مسجّل"}`;
}

function roleLabel(role) {
  const map = {
    super_admin: "مدير عام",
    admin: "مدير",
    manager: "مدير",
    supervisor: "مشرف",
    editor: "محرر",
    finance: "مالية",
    support: "دعم",
  };
  return map[role] || role || "إدارة";
}

/* ---------------- التنقل ---------------- */
function currentRoute() {
  const hash = location.hash.replace(/^#\/?/, "").split("?")[0];
  return PAGES[hash] ? hash : "dashboard";
}

function setActiveNav(route) {
  $$(".nav__item").forEach((a) => a.classList.toggle("is-active", a.dataset.route === route));
}

async function renderRoute() {
  const route = currentRoute();
  state.route = route;
  const page = PAGES[route] || PAGES.dashboard;
  setActiveNav(route);
  closeSidebar();

  const title = $("#page-title");
  const sub = $("#page-sub");
  title.textContent = page.title || "";
  sub.textContent = page.subtitle || "";
  document.title = `${page.title || "لوحة الإدارة"} — ${CONFIG.APP_NAME}`;

  const view = $("#view");
  clear(view);
  view.append(h("div", { class: "skel skel--row", style: { height: "120px" } }));
  view.append(h("p", { class: "small muted", style: { marginTop: "10px", textAlign: "center" } }, "بنجهّز الصفحة…"));

  resetSoftDenials();
  try {
    const node = await page.render({ state, navigate });
    clear(view);
    view.append(node);
    /* قوايم مساعدة فشلت في صمت؟ لازم تبان — مفيش «فاضي» بيغطي على رفض */
    let soft = [];
    try { soft = takeSoftDenials(); } catch { soft = []; }
    if (soft.length) {
      const perms = [...new Set(soft.map((d) => d.permission).filter(Boolean))];
      view.prepend(h("div", { class: "alert alert--warn", style: { marginBottom: "10px" } },
        perms.length
          ? `قوايم مساعدة في الشاشة دي مش اتحمّلت — صلاحية ناقصة: ${perms.join(" / ")}. البيانات الأساسية معروضة زي ما هي.`
          : "بعض القوايم المساعدة مش اتحمّلت. البيانات الأساسية معروضة زي ما هي."));
    }
    /* القراءة من الجداول بدل الدالة مش «عادي» — لازم تبان بسببها */
    const rf = refsNotice();
    if (rf) view.prepend(rf);
  } catch (e) {
    clear(view);
    view.append(errorState(e, () => renderRoute()));
  }
}

export function navigate(route) {
  location.hash = `#/${route}`;
}

/* ---------------- الشريط الجانبي على الموبايل ---------------- */
function openSidebar() {
  $("#sidebar").classList.add("is-open");
  $("#scrim").classList.add("is-open");
}
function closeSidebar() {
  $("#sidebar").classList.remove("is-open");
  $("#scrim").classList.remove("is-open");
}

/* ---------------- الاتصال ---------------- */
async function ping() {
  try {
    const res = await fetch(`${CONFIG.SUPABASE_URL}/auth/v1/health`, { headers: { apikey: CONFIG.SUPABASE_KEY } });
    state.online = res.ok;
  } catch { state.online = false; }
  const el = $("#live-indicator");
  if (el) {
    el.classList.toggle("is-off", !state.online);
    $("#live-text").textContent = state.online ? "متصل" : "انقطاع";
  }
}

/* الخروج بيقفل الجلسة فورًا في الصفحة، وبعدين يبلّغ السيرفر في الخلفية.
   الزرار مابيستناش شبكة: الضغطة الأولى بتخرج، مش التانية. */
function logoutNow(btn) {
  const token = session.token;
  if (btn) { btn.disabled = true; btn.textContent = "بنطلع…"; }
  state.admin = null;
  setMe(null);
  session.clear();            /* فورًا — حتى لو الشبكة واقفة */
  showLogin();
  signOut({ token }).catch(() => {});
}

/* ---------------- تشغيل ---------------- */
function bindGlobal() {
  $("#sidebar-open").addEventListener("click", openSidebar);
  $("#sidebar-close").addEventListener("click", closeSidebar);
  $("#scrim").addEventListener("click", closeSidebar);
  $("#refresh-btn").addEventListener("click", () => renderRoute());

  /* تفويض على مستوى المستند: الزرار بيخرج مهما كان وقت ربط المستمع */
  document.addEventListener("click", (e) => {
    const btn = e.target && e.target.closest ? e.target.closest("#logout-btn") : null;
    if (btn) { e.preventDefault(); logoutNow(btn); }
  });

  window.addEventListener("hashchange", renderRoute);

  // إظهار/إخفاء كلمة المرور
  $("#pw-toggle").addEventListener("click", () => {
    const p = $("#login-password");
    p.type = p.type === "password" ? "text" : "password";
  });

  $("#login-form").addEventListener("submit", async (e) => {
    e.preventDefault();
    const email = $("#login-email").value.trim();
    const password = $("#login-password").value;
    const errBox = $("#login-error");
    const btn = $("#login-submit");
    errBox.hidden = true;

    if (!email || !password) {
      errBox.textContent = "اكتب البريد وكلمة المرور.";
      errBox.hidden = false;
      return;
    }
    btn.disabled = true;
    btn.textContent = "بنعمل دخول…";
    try {
      await signIn(email, password);
      state.admin = await loadMe();
      if (state.admin?.isAdmin !== true) {
        await signOut();
        state.admin = null;
        errBox.textContent = "الحساب ده مش عليه صلاحية إدارة. كلّم مدير النظام.";
        errBox.hidden = false;
        return;
      }
      showApp();
      renderWhoami();
      renderVersion();
      renderRoute();
      toast("أهلاً بيك", "ok");
    } catch (err) {
      errBox.textContent = authMessage(err);
      errBox.hidden = false;
    } finally {
      btn.disabled = false;
      btn.textContent = "دخول";
    }
  });
}

function authMessage(err) {
  const dn = denialOf(err);
  if (dn) return `الحساب مش مصرّح${dn.permission ? ` — صلاحية ${dn.permission}` : ""}. كلّم مدير النظام.`;
  const m = (err?.message || "").toLowerCase();
  if (m.includes("invalid login") || m.includes("invalid_grant")) return "البريد أو كلمة المرور غلط.";
  if (m.includes("email not confirmed")) return "الحساب لسه مش متأكد. كلّم مدير النظام.";
  if (err?.code === "network") return err.message;
  return err?.message || "تعذّر تسجيل الدخول.";
}

async function main() {
  bindGlobal();
  mountIcons();
  ping();
  setInterval(ping, 60000);

  const boot = await bootSession();
  if (boot.ok) {
    showApp();
    renderWhoami();
    renderVersion();
    renderRoute();
    return;
  }
  if (boot.denied) {
    showTransient(`السيرفر رفض فتح اللوحة للحساب ده${boot.denied.permission ? ` — صلاحية ${boot.denied.permission}` : ""}. ده رفض صلاحية مش عطل شبكة.`);
  } else if (boot.error) showTransient();
  else showLogin();
}

main();
