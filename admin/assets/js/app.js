/* التطبيق: الدخول، التنقل، التوجيه */
import { CONFIG, RPCS } from "./config.js";
import { session, signIn, signOut, rpc, select } from "./lib/api.js";
import { $, $$, h, clear, toast, mountIcons, errorState, icon } from "./lib/ui.js";
import { initials } from "./lib/format.js";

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

const PAGES = { dashboard, users, providers, docs, catalog, locations, orders, jobs, finance, payments, community, moderation, audit, errors: errorsPage, reports, settings, cms, retention, analytics, suggestions };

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

async function bootSession() {
  const s = session.load();
  if (!s?.access_token) return false;

  // نتأكد إن الجلسة لسه شغالة، ونجيب دور المدير
  try {
    const me = await loadMe();
    state.admin = me;
    setMe(me);
    return true;
  } catch (e) {
    if (e.status === 401) { session.clear(); return false; }
    // خطأ شبكة: نكمل بالجلسة المحفوظة ونعرض بيانات المستخدم من التوكن
    state.admin = meFromToken(s);
    setMe(state.admin);
    return !!state.admin;
  }
}

function meFromToken(s) {
  const u = s?.user;
  if (!u) return null;
  const meta = u.user_metadata || {};
  return {
    id: u.id,
    name: meta.full_name || meta.name || u.email?.split("@")[0] || "مدير",
    email: u.email || "",
    role: meta.role || "admin",
  };
}

async function loadMe() {
  // دالة الإدارة إن وُجدت
  try {
    const me = await rpc(RPCS.me, {});
    if (me) return normalizeMe(me);
  } catch { /* نكمل بالبديل */ }

  // البديل: جدول الملفات الشخصية
  try {
    const uid = session.data?.user?.id;
    if (uid) {
      const { rows } = await select("svc_profiles", { columns: "*", filters: { user_id: `eq.${uid}` }, limit: 1 });
      if (rows[0]) return normalizeMe(rows[0]);
    }
  } catch { /* تجاهل */ }

  const s = session.data;
  if (!s?.user) throw new Error("no session");
  return meFromToken(s);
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
    h("span", {}, h("b", {}, state.admin.name), h("small", {}, roleLabel(state.admin.role)))
  );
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
      if (state.admin?.isAdmin === false) {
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

  const ok = await bootSession();
  if (ok) {
    showApp();
    renderWhoami();
    renderRoute();
  } else {
    showLogin();
  }
}

main();
