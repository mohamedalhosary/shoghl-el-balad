/* سجل التدقيق: مين عمل إيه وامتى */
import { RPCS } from "../config.js";
import { rpc } from "../lib/api.js";
import { h, emptyState, modal, selectEl, input, toast } from "../lib/ui.js";
import { kpiCard, sectionCard } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { date, num, actionLabel, entityLabel } from "../lib/format.js";

const ENTITIES = [
  { value: "", label: "كل الكيانات" },
  { value: "svc_commissions", label: "العمولات" },
  { value: "svc_collections", label: "التحصيل" },
  { value: "svc_receipts", label: "الإيصالات" },
  { value: "svc_payouts", label: "التسويات" },
  { value: "svc_refunds", label: "الاستردادات" },
  { value: "svc_profiles", label: "المستخدمون" },
  { value: "svc_providers", label: "المزوّدون" },
  { value: "svc_orders", label: "الطلبات" },
  { value: "svc_jobs", label: "الشغلانات" },
  { value: "svc_disputes", label: "النزاعات" },
  { value: "svc_settings", label: "الإعدادات" },
];

function actionParts(a = "") {
  return { op: actionLabel(a), entity: entityLabel(String(a).split(":")[1] || "") };
}

export default {
  title: "سجل التدقيق",
  subtitle: "كل إجراء إداري: مين عمله وامتى وعلى أنهي سجل",
  async render() {
    /* فلتر مبدئي من الرابط: #/audit?entity=svc_commissions */
    const hashQuery = (location.hash.split("?")[1] || "");
    const preset = new URLSearchParams(hashQuery).get("entity") || "";

    const entitySel = selectEl(ENTITIES.map((o) => ({ ...o, selected: o.value === preset })));
    const searchEl = input({ placeholder: "ابحث في التفاصيل أو اسم الموظف…" });
    const rowsBox = h("div", { class: "stack" });
    const kpiBox = h("div", { class: "kpis" });
    let rows = [];

    function render() {
      const q = searchEl.value.trim().toLowerCase();
      const filtered = q
        ? rows.filter((r) => JSON.stringify(r).toLowerCase().includes(q))
        : rows;

      kpiBox.replaceChildren(
        kpiCard({ label: "عمليات في القائمة", value: num(filtered.length), icon: "shield", tone: "blue" }),
        kpiCard({ label: "تعديلات", value: num(filtered.filter((r) => String(r.action).startsWith("update")).length), icon: "edit", tone: "amber" }),
        kpiCard({ label: "إضافات", value: num(filtered.filter((r) => String(r.action).startsWith("insert")).length), icon: "plus", tone: "green" }),
        kpiCard({ label: "حذف", value: num(filtered.filter((r) => String(r.action).startsWith("delete")).length), icon: "close", tone: "red" }),
      );

      rowsBox.replaceChildren();
      if (!filtered.length) {
        rowsBox.append(sectionCard({
          title: "السجل",
          body: h("div", { class: "card__body" }, emptyState({ icon: "shield", title: "مفيش عمليات مطابقة", text: "غيّر الفلتر أو الفترة." })),
        }));
        return;
      }

      const trs = filtered.map((r) => {
        const { op } = actionParts(r.action);
        return h("tr", {},
          h("td", { class: "small muted" }, date(r.created_at || r.meta?.at, { withTime: true })),
          h("td", {}, r.actor_name || (r.actor ? String(r.actor).slice(0, 8) : "النظام")),
          h("td", {}, h("b", {}, op)),
          h("td", { class: "small muted" }, entityLabel(r.entity)),
          h("td", { class: "small muted", dir: "ltr" }, r.entity_id ? String(r.entity_id).slice(0, 8) : "—"),
          h("td", {}, h("button", { class: "btn btn--ghost btn--sm", onclick: () => showDetail(r) }, "تفاصيل")));
      });

      const head = h("tr", {},
        h("th", {}, "التاريخ"), h("th", {}, "الموظف"), h("th", {}, "الإجراء"),
        h("th", {}, "الكيان"), h("th", {}, "رقم السجل"), h("th", {}, ""));

      const table = h("table", { class: "table" }, h("thead", {}, head), h("tbody", {}, ...trs));

      rowsBox.append(sectionCard({
        title: "السجل",
        subtitle: `${num(filtered.length)} عملية`,
        body: h("div", { class: "tableWrap" }, table),
      }));
    }

    function showDetail(r) {
      const meta = r.meta || {};
      const before = meta.before ?? meta.old ?? null;
      const after = meta.after ?? meta.new ?? null;
      const reason = meta.reason ?? meta.note ?? null;
      modal({
        title: "تفاصيل العملية",
        body: h("div", { class: "stack" },
          h("div", { class: "card card--pad" },
            h("div", { class: "kv" }, h("span", {}, "التاريخ"), h("b", {}, date(r.created_at, { withTime: true }))),
            h("div", { class: "kv" }, h("span", {}, "الموظف"), h("b", {}, r.actor_name || "النظام")),
            h("div", { class: "kv" }, h("span", {}, "الإجراء"), h("b", {}, actionParts(r.action).op)),
            h("div", { class: "kv" }, h("span", {}, "الكيان"), h("b", {}, entityLabel(r.entity))),
            h("div", { class: "kv" }, h("span", {}, "رقم السجل"), h("b", { dir: "ltr" }, r.entity_id || "—")),
            reason ? h("div", { class: "kv" }, h("span", {}, "السبب"), h("b", {}, reason)) : null),
          before || after
            ? h("div", { class: "grid grid--2" },
                h("div", { class: "card card--pad" }, h("h4", { style: { fontSize: "13px", marginBottom: "8px" } }, "قبل"),
                  h("pre", { class: "small", style: { direction: "ltr", whiteSpace: "pre-wrap", maxHeight: "240px", overflow: "auto" } }, JSON.stringify(before, null, 1))),
                h("div", { class: "card card--pad" }, h("h4", { style: { fontSize: "13px", marginBottom: "8px" } }, "بعد"),
                  h("pre", { class: "small", style: { direction: "ltr", whiteSpace: "pre-wrap", maxHeight: "240px", overflow: "auto" } }, JSON.stringify(after, null, 1))))
            : h("div", { class: "note" }, "السجل ده مش مسجّل فيه القيم قبل وبعد ولا سبب — الباك اند لسه بيضيفهم."),
          h("details", {},
            h("summary", { class: "small muted" }, "البيانات الخام"),
            h("pre", { class: "small", style: { direction: "ltr", whiteSpace: "pre-wrap", marginTop: "8px" } }, JSON.stringify(meta, null, 1)))),
      });
    }

    async function load() {
      rowsBox.replaceChildren(h("div", { class: "skel skel--row", style: { height: "120px" } }));
      try {
        const payload = await rpc(RPCS.audit, { p_entity: entitySel.value || null, p_limit: 300 });
        rows = asArray(payload, ["audit", "rows"]);
      } catch (e) {
        rows = [];
        toast(e.message, "error", 6000);
      }
      render();
    }

    entitySel.addEventListener("change", load);
    searchEl.addEventListener("input", render);

    const wrap = h("div", { class: "stack" },
      kpiBox,
      sectionCard({
        title: "فلتر",
        body: h("div", { class: "card__body" },
          h("div", { class: "grid grid--3" },
            h("div", {}, h("div", { class: "field__label" }, "الكيان"), entitySel),
            h("div", {}, h("div", { class: "field__label" }, "بحث"), searchEl))),
      }),
      rowsBox);

    await load();
    return wrap;
  },
};
