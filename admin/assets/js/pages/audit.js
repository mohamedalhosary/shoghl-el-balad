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

const META_AR = {
  reason: "السبب", note: "ملاحظة", status: "الحالة", amount: "المبلغ", p_points: "النقاط",
  village_id: "القرية", service_id: "الخدمة", category_id: "القسم", provider_id: "المزوّد",
  order_id: "الطلب", job_id: "الشغلانة", doc_kind: "نوع المستند", is_required: "إلزامي",
  needs_review: "محتاج مراجعة", is_active: "مفعّل", is_hidden: "مخفي", code: "الكود",
  kind: "النوع", name: "الاسم", title: "العنوان", key: "المفتاح", enabled: "مفعّل",
  settlement_id: "التسوية", collection_id: "التحصيل", commission_id: "العمولة",
};
const skipMeta = new Set(["at", "before", "after", "old", "new"]);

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
    const typeSel = selectEl([
      { value: "", label: "كل الإجراءات" },
      { value: "insert", label: "إضافات" },
      { value: "update", label: "تعديلات" },
      { value: "delete", label: "حذف" },
      { value: "custom", label: "إجراءات مخصّصة" },
    ]);
    const searchEl = input({ placeholder: "ابحث في التفاصيل أو اسم الموظف…" });
    const rowsBox = h("div", { class: "stack" });
    const kpiBox = h("div", { class: "kpis" });
    let rows = [];

    function render() {
      const q = searchEl.value.trim().toLowerCase();
      const t = typeSel.value;
      let filtered = q ? rows.filter((r) => JSON.stringify(r).toLowerCase().includes(q)) : rows;
      if (t) {
        filtered = filtered.filter((r) => {
          const a = String(r.action || "").toLowerCase();
          if (t === "custom") return !a.startsWith("insert") && !a.startsWith("update") && !a.startsWith("delete");
          return a.startsWith(t);
        });
      }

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
      const metaKv = Object.entries(meta).filter(([k, v]) => !skipMeta.has(k) && v !== null && v !== "" && typeof v !== "object");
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
          metaKv.length
            ? h("div", { class: "card card--pad" }, h("h4", { style: { fontSize: "13px", marginBottom: "8px" } }, "تفاصيل العملية"),
                ...metaKv.map(([k, v]) => h("div", { class: "kv" },
                  h("span", {}, META_AR[k] || k),
                  h("b", { dir: "auto" }, String(v)))))
            : null,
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
    typeSel.addEventListener("change", render);
    searchEl.addEventListener("input", render);

    const wrap = h("div", { class: "stack" },
      kpiBox,
      sectionCard({
        title: "فلتر",
        body: h("div", { class: "card__body" },
          h("div", { class: "grid grid--3" },
            h("div", {}, h("div", { class: "field__label" }, "الكيان"), entitySel),
            h("div", {}, h("div", { class: "field__label" }, "نوع الإجراء"), typeSel),
            h("div", {}, h("div", { class: "field__label" }, "بحث"), searchEl))),
      }),
      rowsBox);

    await load();
    return wrap;
  },
};
