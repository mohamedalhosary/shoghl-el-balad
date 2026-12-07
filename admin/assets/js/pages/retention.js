/* سياسة الاحتفاظ: قراءة السياسة (جدول svc_retention_policy) + معاينة الأعداد فقط. التنفيذ الفعلي معطّل. */
import { RPCS } from "../config.js";
import { rpc, select } from "../lib/api.js";
import { h, toast, errorState, emptyState, pill } from "../lib/ui.js";
import { kpiCard, sectionCard } from "../lib/parts.js";
import { num } from "../lib/format.js";
import { can } from "../lib/me.js";

const ACTIONS = {
  delete_rows: { label: "مسح الصفوف", tone: "red" },
  delete_files: { label: "مسح الملفات", tone: "red" },
  anonymize: { label: "إخفاء الهوية", tone: "amber" },
  keep: { label: "احتفاظ دائم", tone: "green" },
};
const actionPill = (a) => pill(a, { [a]: ACTIONS[a] || { label: a || "—", tone: "gray" } });
const months = (m) => (Number(m) > 0 ? `${num(m)} شهر` : "دائم");

export default {
  title: "سياسة الاحتفاظ",
  subtitle: "مدد الاحتفاظ بالبيانات، ومعاينة اللي هيتأثر. أعداد بس، من غير تنفيذ.",
  async render() {
    let rows = [], preview = null;
    try {
      const res = await Promise.all([
        select("svc_retention_policy", { order: "code.asc" }),
        rpc(RPCS.retentionPreview, {}),
      ]);
      rows = Array.isArray(res[0]) ? res[0] : (res[0]?.data || res[0]?.rows || []);
      preview = res[1];
    } catch (e) { return errorState(e, () => location.reload()); }

    const canWrite = can("settings.write");
    const box = h("div", {});
    const kpiBox = h("div", { class: "kpis" });
    let data = preview;

    const affected = () => {
      const m = {};
      for (const it of (data?.items || [])) m[it.code] = it.would_affect;
      return m;
    };

    function draw() {
      const aff = affected();
      const enabled = !!data?.retention_enabled;
      kpiBox.replaceChildren(
        kpiCard({ label: "سويتش التنفيذ", value: enabled ? "مفتوح" : "مقفول", icon: "shield", tone: enabled ? "green" : "amber", foot: "retention_enabled" }),
        kpiCard({ label: "هيتأثر لو اتنفّذ", value: num(data?.total_would_affect ?? 0), icon: "chart", tone: "blue", foot: data?.dry_run === false ? "" : "معاينة فقط" }),
        kpiCard({ label: "صلاحية المعاينة", value: canWrite ? "متاحة" : "غير متاحة", icon: "check", tone: canWrite ? "green" : "gray", foot: "settings.write" }));
      if (!rows.length) { box.replaceChildren(emptyState({ title: "مفيش قواعد احتفاظ", text: "ضيف قاعدة الأول عشان النظام يعرف يمسح إيه وامتى." })); return; }
      box.replaceChildren(h("div", { class: "tableWrap" }, h("table", { class: "table" },
        h("thead", {}, h("tr", {}, ...["نوع البيانات", "الجدول/المخزن", "الإجراء", "المدة", "مفعّلة", "هيتأثر", "ملاحظات"].map((t) => h("th", {}, t)))),
        h("tbody", {}, ...rows.map((r) => h("tr", {},
          h("td", {}, h("b", {}, r.data_class || r.code)),
          h("td", { dir: "ltr", class: "small muted" }, r.target || "—"),
          h("td", {}, actionPill(r.action)),
          h("td", {}, months(r.months)),
          h("td", {}, r.enabled ? "نعم" : "لأ"),
          h("td", { class: "num" }, aff[r.code] === undefined ? "—" : num(aff[r.code])),
          h("td", { class: "small muted" }, r.notes || "")))))));
    }
    draw();

    const dryBtn = h("button", { class: "btn btn--primary btn--sm", onclick: async () => {
      dryBtn.setAttribute("disabled", "disabled"); dryBtn.textContent = "بيحسب…";
      try {
        data = await rpc(RPCS.retentionRun, { p_dry_run: true });
        draw();
        toast("المعاينة خلصت، ومفيش حاجة اتمسحت.", "ok");
      } catch (e) { toast(e.message, "error", 7000); }
      dryBtn.removeAttribute("disabled"); dryBtn.textContent = "معاينة";
    } }, "معاينة");
    if (!canWrite) dryBtn.setAttribute("disabled", "disabled");
    const runBtn = h("button", { class: "btn btn--danger btn--sm", disabled: "disabled", title: "السويتش retention_enabled مقفول" }, "تنفيذ فعلي");

    return h("div", { class: "stack" }, kpiBox,
      sectionCard({
        title: "القواعد",
        subtitle: "«معاينة» بتحسب الأعداد بس ومش بتمسح حاجة. التنفيذ الفعلي معطّل لحد ما الباك اند يفتح السويتش.",
        actions: [dryBtn, runBtn],
        body: box,
      }));
  },
};
