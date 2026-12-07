/* التطبيق: الدخول، التنقل، التوجيه */
import { CONFIG, RPCS } from "./config.js";
import { session, signIn, signOut, rpc, select } from "./lib/api.js";
import { $, $$, h, clear, toast, mountIcons, errorState, icon } from "./lib/ui.js";
import { initials } from "./lib/format.js";
import { VERSION } from "./version.js";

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
   أي حاجة تانية (شبكة، ٥٠٠، timeout) = معرفناش نسأل → سيب الجلسة زي ما هي. */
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
  return normalizeMe(me);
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
    : "—";
  box.textContent = `${release || "بدون اسم نشرة"} · ${whenTxt}`;
  box.title = `release (tag): ${release || "—"}\ncommitted_at: ${VERSION.committed_at || "—"}`;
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

  try {
    const node = await page.render({ state, navigate });
    clear(view);
    view.append(node);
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

/* ---------------- تشغيل ---------------- */
function bindGlobal() {
  $("#sidebar-open").addEventListener("click", openSidebar);
  $("#sidebar-close").addEventListener("click", closeSidebar);
  $("#scrim").addEventListener("click", closeSidebar);
  $("#refresh-btn").addEventListener("click", () => renderRoute());

  $("#logout-btn").addEventListener("click", async () => {
    await signOut();
    state.admin = null;
    showLogin();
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
  if (boot.error) showTransient();
  else showLogin();
}

main();
