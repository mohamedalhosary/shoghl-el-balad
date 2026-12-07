/* التحليلات: بيانات svc_admin_analytics بفلاتر زمنية جاهزة */
import { RPCS } from "../config.js";
import { rpc } from "../lib/api.js";
import { h, toast, errorState, emptyState } from "../lib/ui.js";
import { kpiCard, sectionCard } from "../lib/parts.js";
import { money, num, pct } from "../lib/format.js";

const RANGES = [
  { key: "7", label: "آخر ٧ أيام" },
  { key: "30", label: "آخر ٣٠ يوم" },
  { key: "month", label: "الشهر الحالي" },
];

function rangeParams(key) {
  const to = new Date();
  let from;
  if (key === "month") from = new Date(to.getFullYear(), to.getMonth(), 1);
  else from = new Date(to.getTime() - Number(key) * 86400000);
  return { p_from: from.toISOString(), p_to: to.toISOString() };
}

/* نسبة: بتقبل 0..1 أو 0..100 زي ما السيرفر بيرجّع */
const rate = (v) => (v === null || v === undefined ? "—" : pct(Number(v) <= 1 ? Number(v) * 100 : Number(v)));
const n = (v) => (v === null || v === undefined ? "—" : num(v));
const pa = {};
const pick = (o, ...keys) => { for (const k of keys) if (o && o[k] !== undefined && o[k] !== null) return o[k]; return undefined; };

function topList(title, items, nameKeys) {
  const arr = Array.isArray(items) ? items : [];
  if (!arr.length) return sectionCard({ title, body: h("div", { class: "card__body" }, emptyState({ title: "مفيش حركة في الفترة دي · وسّع الفترة أو غيّر الفلتر." })) });
  const max = Math.max(...arr.map((x) => Number(pick(x, "count", "total", "requests", "orders", "providers") || 0)), 1);
  return sectionCard({ title, body: h("div", { class: "card__body stack", style: { gap: "8px" } },
    ...arr.map((x) => {
      const name = pick(x, ...nameKeys) || "—";
      const c = Number(pick(x, "count", "total", "requests", "orders", "providers") || 0);
      return h("div", {},
        h("div", { class: "row", style: { justifyContent: "space-between" } }, h("span", {}, String(name)), h("b", {}, num(c))),
        h("div", { style: { height: "6px", background: "#eef0f5", borderRadius: "6px" } },
          h("div", { style: { height: "6px", width: `${Math.round((c / max) * 100)}%`, background: "#E2603A", borderRadius: "6px" } })));
    })) });
}

export default {
  title: "التحليلات",
  subtitle: "أرقام التشغيل والتحويل والفلوس في الفترة اللي تختارها.",
  async render() {
    const box = h("div", { class: "stack" });
    const seg = h("div", { class: "seg" });
    let active = "30";
    let custom = null;

    async function load() {
      box.replaceChildren(h("div", { class: "skel skel--row", style: { height: "160px" } }));
      let d;
      try { d = await rpc(RPCS.analytics, custom || rangeParams(active)); }
      catch (e) { box.replaceChildren(errorState(e, load)); toast(e.message, "error", 6000); return; }
      draw(d || {});
    }

    function draw(d) {
      const u = d.users || {}, rq = d.requests || {}, of = d.offers || {}, jb = d.jobs || {};
      const ds = d.disputes || {}, tm = d.timing || {}, mn = d.money || {};
      const byStatus = rq.by_status || rq.status || {};
      const statusRows = Array.isArray(byStatus) ? byStatus : Object.entries(byStatus).map(([k, v]) => ({ name: k, count: v }));
      box.replaceChildren(
        h("div", { class: "kpis" },
          kpiCard({ label: "طلبات", value: n(pick(rq, "total", "count")), icon: "inbox", tone: "blue" }),
          kpiCard({ label: "معدل الإلغاء", value: rate(pick(rq, "cancel_rate", "cancellation_rate")), icon: "clock", tone: "amber" }),
          kpiCard({ label: "معدل تحويل العروض", value: rate(pick(of, "conversion_rate", "conversion")), icon: "check", tone: "green" }),
          kpiCard({ label: "معدل القبول", value: rate(pick(of, "accept_rate", "acceptance_rate")), icon: "check", tone: "green" }),
          kpiCard({ label: "معدل الإتمام", value: rate(pick(jb, "completion_rate", "complete_rate")), icon: "check", tone: "green" }),
          kpiCard({ label: "معدل النزاعات", value: rate(pick(ds, "dispute_rate", "rate")), icon: "shield", tone: "red" }),
          kpiCard({ label: "متوسط زمن أول عرض (دقيقة)", value: n(pick(tm, "avg_first_offer_minutes", "first_offer_minutes")), icon: "clock", tone: "" }),
          kpiCard({ label: "متوسط الإتمام (ساعة)", value: n(pick(tm, "avg_completion_hours", "completion_hours")), icon: "clock", tone: "" })),
        sectionCard({ title: "المستخدمون والمزوّدون", body: h("div", { class: "kpis", style: { padding: "12px" } },
          kpiCard({ label: "عملاء", value: n(u.customers), icon: "users", tone: "blue", foot: `جدد في الفترة: ${n(u.new_customers)}` }),
          kpiCard({ label: "مزوّدون", value: n(u.providers), icon: "users", tone: "purple", foot: `جدد في الفترة: ${n(u.new_providers)}` }),
          kpiCard({ label: "مزوّدون موثّقون", value: n(u.providers_verified), icon: "check", tone: "green" }),
          kpiCard({ label: "مزوّدون نشطون", value: n((d.provider_activity || {}).active_providers), icon: "users", tone: "", foot: `بشغلانات: ${n((d.provider_activity || {}).providers_with_jobs)}` }),
          kpiCard({ label: "شغلانات مكتملة", value: n(jb.completed), icon: "check", tone: "green", foot: `ملغية: ${n(jb.cancelled)}` }),
          kpiCard({ label: "نزاعات مفتوحة الآن", value: n(ds.open_now), icon: "shield", tone: "red", foot: `إجمالي: ${n(ds.total)}` })) }),
        sectionCard({ title: "المال", subtitle: "كل رقم من السيرفر، من غير حساب في الشاشة", body: h("div", { class: "kpis", style: { padding: "12px" } },
          kpiCard({ label: "المحصّل فعليًا", value: money(pick(mn, "collected_service_value", "collected", "collected_amount"), { suffix: false }), icon: "wallet", tone: "green" }),
          kpiCard({ label: "العمولة المحتسبة", value: money(pick(mn, "commission_charged", "commission_calculated"), { suffix: false, decimals: 2 }), icon: "wallet", tone: "" }),
          kpiCard({ label: "العمولة المستحقة", value: money(pick(mn, "commission_due"), { suffix: false, decimals: 2 }), icon: "clock", tone: "amber" }),
          kpiCard({ label: "العمولة المسوّاة", value: money(pick(mn, "commission_settled"), { suffix: false, decimals: 2 }), icon: "check", tone: "green" }),
          kpiCard({ label: "المتبقية", value: money(pick(mn, "commission_outstanding", "commission_remaining"), { suffix: false, decimals: 2 }), icon: "clock", tone: "blue" }),
          kpiCard({ label: "المعفاة", value: money(pick(mn, "commission_waived", "commission_held"), { suffix: false, decimals: 2 }), icon: "shield", tone: "gray" }),
          kpiCard({ label: "نسبة العمولة", value: rate(pick(mn, "commission_rate_now", "commission_rate")), icon: "chart", tone: "" })) }),
        h("div", { class: "grid grid--2" },
          topList("أعلى الأقسام طلبًا", rq.by_category || rq.top_categories, ["category", "name_ar", "name"]),
          topList("أعلى الأماكن طلبًا", rq.by_place || rq.top_places, ["place", "name_ar", "name", "village"])),
        topList("الطلبات حسب الحالة", statusRows, ["name", "status"]),
        topList("المزوّدون النشطون حسب المنطقة", d.providers_by_area, ["name_ar", "area", "name", "village"]));
    }

    for (const r of RANGES) {
      const b = h("button", { class: r.key === active ? "is-active" : "", onclick: () => {
        active = r.key; custom = null;
        [...seg.children].forEach((x) => x.classList.remove("is-active")); b.classList.add("is-active");
        fromEl.value = ""; toEl.value = "";
        load();
      } }, r.label);
      seg.append(b);
    }

    /* فترة مخصّصة — نفس الدالة بتقبل p_from و p_to */
    const fromEl = h("input", { type: "date", class: "input", style: { maxWidth: "170px" } });
    const toEl = h("input", { type: "date", class: "input", style: { maxWidth: "170px" } });
    const applyBtn = h("button", { class: "btn btn--soft btn--sm", onclick: () => {
      const f = fromEl.value, t = toEl.value;
      if (!f || !t) { toast("اختار تاريخ البداية والنهاية", "error", 5000); return; }
      const from = new Date(f + "T00:00:00"), to = new Date(t + "T23:59:59");
      if (from > to) { toast("تاريخ البداية بعد النهاية. راجع التواريخ.", "error", 5000); return; }
      custom = { p_from: from.toISOString(), p_to: to.toISOString() };
      [...seg.children].forEach((x) => x.classList.remove("is-active"));
      load();
    } }, "اعرض الفترة");
    const customBar = h("div", { class: "row", style: { gap: "8px", alignItems: "center", flexWrap: "wrap", marginBottom: "10px" } },
      h("span", { class: "small muted" }, "فترة مخصّصة:"), fromEl, h("span", { class: "small muted" }, "→"), toEl, applyBtn);

    await load();
    return h("div", { class: "stack" }, seg, customBar, box);
  },
};
