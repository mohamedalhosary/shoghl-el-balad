/* سياسة الاحتفاظ: قراءة السياسة + معاينة الأعداد فقط. التنفيذ الفعلي معطّل. */
import { RPCS } from "../config.js";
import { rpc } from "../lib/api.js";
import { h, toast, errorState, emptyState, pill } from "../lib/ui.js";
import { kpiCard, sectionCard } from "../lib/parts.js";
import { num } from "../lib/format.js";
import { can } from "../lib/me.js";

const LABELS = {
  retention_enabled: "تفعيل الاحتفاظ",
  retention_days: "مدة الاحتفاظ (يوم)",
  notifications: "الإشعارات", audit: "سجل التدقيق", chat: "رسائل المحادثة",
  messages: "الرسائل", logs: "السجلات", sessions: "الجلسات", reports: "البلاغات",
  orders: "الطلبات", docs: "المستندات", receipts: "الإيصالات",
};
const lab = (k) => LABELS[k] || String(k).replace(/_/g, " ");

function kvRows(obj) {
  const rows = [];
  const walk = (o, prefix) => {
    for (const [k, v] of Object.entries(o || {})) {
      const name = prefix ? `${prefix} · ${lab(k)}` : lab(k);
      if (v && typeof v === "object" && !Array.isArray(v)) walk(v, name);
      else rows.push([name, v]);
    }
  };
  walk(obj, "");
  return rows;
}

function show(v) {
  if (v === true) return "نعم";
  if (v === false) return "لأ";
  if (v === null || v === undefined || v === "") return "—";
  if (typeof v === "number") return num(v);
  if (Array.isArray(v)) return v.join("، ");
  return String(v);
}

function table(rows, head) {
  if (!rows.length) return h("div", { class: "card__body" }, emptyState({ title: "مفيش بيانات" }));
  return h("div", { class: "tableWrap" }, h("table", { class: "table" },
    h("thead", {}, h("tr", {}, h("th", {}, head[0]), h("th", {}, head[1]))),
    h("tbody", {}, ...rows.map(([k, v]) => h("tr", {}, h("td", {}, k), h("td", { class: "num" }, show(v)))))));
}

export default {
  title: "سياسة الاحتفاظ",
  subtitle: "مدد الاحتفاظ بالبيانات ومعاينة اللي هيتأثر (أعداد بس)",
  async render() {
    let policy = null, preview = null;
    try {
      [policy, preview] = await Promise.all([
        rpc(RPCS.retentionPolicy, {}),
        rpc(RPCS.retentionPreview, {}).catch((e) => ({ __error: e.message })),
      ]);
    } catch (e) { return errorState(e, () => location.reload()); }

    const canWrite = can("settings.write");
    const enabled = !!(policy?.retention_enabled ?? policy?.enabled);
    const previewBox = h("div", {});
    const drawPreview = (data) => {
      previewBox.replaceChildren(data?.__error
        ? h("div", { class: "note" }, data.__error)
        : table(kvRows(data), ["البند", "العدد"]));
    };
    drawPreview(preview);

    const dryBtn = h("button", { class: "btn btn--primary btn--sm", onclick: async () => {
      dryBtn.setAttribute("disabled", "disabled"); dryBtn.textContent = "بيحسب…";
      try {
        const r = await rpc(RPCS.retentionRun, { p_dry: true });
        drawPreview(r);
        toast("المعاينة تمت — مفيش حاجة اتمسحت", "ok");
      } catch (e) { toast(e.message, "error", 7000); }
      dryBtn.removeAttribute("disabled"); dryBtn.textContent = "معاينة";
    } }, "معاينة");
    if (!canWrite) dryBtn.setAttribute("disabled", "disabled");

    const runBtn = h("button", { class: "btn btn--danger btn--sm", disabled: "disabled", title: enabled ? "التنفيذ الفعلي متاح من الباك اند بس" : "السويتش retention_enabled مقفول" }, "تنفيذ فعلي");

    return h("div", { class: "stack" },
      h("div", { class: "kpis" },
        kpiCard({ label: "سويتش الاحتفاظ", value: enabled ? "مفتوح" : "مقفول", icon: "shield", tone: enabled ? "green" : "amber", foot: "retention_enabled" }),
        kpiCard({ label: "صلاحية التنفيذ", value: canWrite ? "متاحة" : "غير متاحة", icon: "check", tone: canWrite ? "green" : "gray", foot: "settings.write" })),
      sectionCard({ title: "السياسة الحالية", subtitle: "للقراءة فقط", body: table(kvRows(policy), ["الإعداد", "القيمة"]) }),
      sectionCard({
        title: "المعاينة",
        subtitle: "أعداد السجلات اللي ينطبق عليها الاحتفاظ. الزرار ده مش بيمسح حاجة.",
        actions: [dryBtn, runBtn],
        body: h("div", {}, previewBox,
          !enabled ? h("div", { class: "note", style: { margin: "12px" } }, "التنفيذ الفعلي معطّل لأن سويتش الاحتفاظ مقفول. فتحه قرار من الباك اند.") : null),
      }));
  },
};
