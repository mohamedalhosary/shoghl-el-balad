/* سجل التدقيق: مين عمل إيه وامتى — من svc_admin_audit_list بقبل/بعد */
import { RPCS } from "../config.js";
import { rpc } from "../lib/api.js";
import { h, emptyState, modal, selectEl, input, toast } from "../lib/ui.js";
import { kpiCard, sectionCard } from "../lib/parts.js";
import { denialOf, permissionCard, errorState } from "../lib/ui.js";
import { asArray } from "../lib/data.js";
import { date, num, actionLabel, entityLabel, STORAGE_AR } from "../lib/format.js";
import { can } from "../lib/me.js";
import { permissionState } from "../lib/parts.js";

const PAGE = 100;

/* أسماء الكيانات بقت موحّدة على اسم الجدول الكامل (062) — الفلتر سيرفر بـp_entity */
const ENTITIES = [
  { value: "", label: "كل الكيانات" },
  { value: "svc_orders", label: "الطلبات" },
  { value: "svc_jobs", label: "الشغلانات" },
  { value: "svc_providers", label: "المزوّدين" },
  { value: "svc_profiles", label: "المستخدمين" },
  { value: "svc_categories", label: "الأقسام" },
  { value: "svc_services", label: "الخدمات" },
  { value: "svc_category_fields", label: "حقول الأقسام" },
  { value: "svc_service_requirements", label: "متطلبات الخدمة" },
  { value: "svc_service_areas", label: "نطاق الخدمة" },
  { value: "svc_specializations", label: "التخصصات" },
  { value: "svc_provider_docs", label: "مستندات المزوّدين" },
  { value: "svc_disputes", label: "الشكاوى" },
  { value: "svc_settings", label: "الإعدادات" },
  { value: "svc_notifications", label: "الإشعارات" },
];

const META_AR = {
  reason: "السبب", note: "ملاحظة", status: "الحالة", amount: "المبلغ", points: "النقاط",
  village_id: "القرية", service_id: "الخدمة", category_id: "القسم", provider_id: "المزوّد",
  order_id: "الطلب", job_id: "الشغلانة", doc_kind: "نوع المستند", is_required: "إلزامي",
  needs_review: "محتاج مراجعة", is_active: "مفعّل", is_hidden: "مخفي", code: "الكود",
  kind: "النوع", name: "الاسم", title: "العنوان", key: "المفتاح", enabled: "مفعّل",
  settlement_id: "التسوية", collection_id: "التحصيل", commission_id: "العمولة",
  action: "الإجراء",
  storage_objects_deleted: "كائنات التخزين المحذوفة",
  storage_error: "فشل محو التخزين",
};
const skipMeta = new Set(["at", "before", "after", "old", "new", "reason", "storage_objects_deleted", "storage_error"]);

function actionParts(a = "") {
  return { op: actionLabel(a), entity: entityLabel(String(a).split(":")[1] || "") };
}

/* محو التخزين: القيم ممكن تكون على الصف نفسه أو جوه meta أو after */
export function storageFacts(r = {}) {
  const bags = [r, r.meta || {}, r.after || {}, r.before || {}];
  const pick = (k) => {
    for (const b of bags) {
      if (!b || typeof b !== "object") continue;
      const v = b[k];
      if (v === undefined || v === null || v === "") continue;
      return v;
    }
    return null;
  };
  const deleted = pick("storage_objects_deleted");
  const error = pick("storage_error");
  return {
    deleted: deleted === null ? null : Number(deleted),
    error: error ? String(error) : "",
  };
}

/* شارة في صف السجل: الرقم لو موجود، والفشل بلون واضح لو موجود */
export function storageBadges(r) {
  const { deleted, error } = storageFacts(r);
  if (deleted === null && !error) return null;
  return h("div", { style: { marginTop: "4px", display: "flex", gap: "6px", flexWrap: "wrap" } },
    deleted !== null && Number.isFinite(deleted)
      ? h("span", { class: "pill pill--gray" }, `${STORAGE_AR.storage_objects_deleted}: ${num(deleted)}`)
      : null,
    error
      ? h("span", { class: "pill pill--red", title: error }, STORAGE_AR.storage_error)
      : null);
}

/* عرض قيمة واحدة بشكل مقروء */
function val(v) {
  if (v === null || v === undefined) return "—";
  if (typeof v === "object") return JSON.stringify(v);
  if (typeof v === "boolean") return v ? "أيوه" : "لأ";
  return String(v);
}

/* مقارنة قبل/بعد: بنعرض الحقول اللي اتغيّرت بس */
function diffRows(before, after) {
  const b = before && typeof before === "object" ? before : {};
  const a = after && typeof after === "object" ? after : {};
  const keys = [...new Set([...Object.keys(b), ...Object.keys(a)])]
    .filter((k) => JSON.stringify(b[k]) !== JSON.stringify(a[k]));
  return keys.map((k) => ({ k, before: b[k], after: a[k] }));
}

function jsonBlock(v) {
  return h("pre", { class: "small", style: { direction: "ltr", whiteSpace: "pre-wrap", maxHeight: "220px", overflow: "auto", margin: 0 } },
    JSON.stringify(v ?? null, null, 1));
}

export default {
  title: "سجل التدقيق",
  subtitle: "كل إجراء إداري: مين عمله، وامتى، وعلى أنهي سجل.",
  async render() {
    if (!can("audit.read")) return permissionState("audit.read", { title: "سجل التدقيق مقفول عليك" });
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
    const searchEl = input({ placeholder: "ابحث في التفاصيل أو اسم اللي عمل العملية…" });
    const fromEl = h("input", { type: "date", class: "input", style: { maxWidth: "160px" } });
    const toEl = h("input", { type: "date", class: "input", style: { maxWidth: "160px" } });
    const rowsBox = h("div", { class: "stack" });
    const kpiBox = h("div", { class: "kpis" });
    const pagerBox = h("div", { class: "row", style: { justifyContent: "space-between", alignItems: "center", marginTop: "12px" } });

    let rows = [];
    let total = 0;
    let offset = 0;

    function filteredRows() {
      const q = searchEl.value.trim().toLowerCase();
      const t = typeSel.value;
      let out = rows.slice();
      if (q) out = out.filter((r) => JSON.stringify(r).toLowerCase().includes(q));
      if (t) {
        out = out.filter((r) => {
          const a = String(r.action || "").toLowerCase();
          if (t === "custom") return !a.startsWith("insert") && !a.startsWith("update") && !a.startsWith("delete");
          return a.startsWith(t);
        });
      }
      return out;
    }

    function drawPager() {
      const shown = filteredRows().length;
      const from = total ? offset + 1 : 0;
      const to = Math.min(offset + shown, total);
      pagerBox.replaceChildren(
        h("span", { class: "small muted" }, total ? `بيظهر ${num(from)}–${num(to)} من ${num(total)}` : "مفيش عمليات"),
        h("div", { class: "row", style: { gap: "8px" } },
          h("button", {
            class: "btn btn--ghost btn--sm",
            disabled: offset === 0 ? "disabled" : null,
            onclick: () => load(Math.max(0, offset - PAGE)),
          }, "السابق"),
          h("button", {
            class: "btn btn--ghost btn--sm",
            disabled: offset + PAGE >= total ? "disabled" : null,
            onclick: () => load(offset + PAGE),
          }, "التالي")));
    }

    function render() {
      const filtered = filteredRows();

      kpiBox.replaceChildren(
        kpiCard({ label: "عمليات في الصفحة", value: num(filtered.length), icon: "shield", tone: "blue" }),
        kpiCard({ label: "تعديلات", value: num(filtered.filter((r) => String(r.action).startsWith("update")).length), icon: "edit", tone: "amber" }),
        kpiCard({ label: "إضافات", value: num(filtered.filter((r) => String(r.action).startsWith("insert")).length), icon: "plus", tone: "green" }),
        kpiCard({ label: "حذف", value: num(filtered.filter((r) => String(r.action).startsWith("delete")).length), icon: "close", tone: "red" }),
      );

      rowsBox.replaceChildren();
      if (!filtered.length) {
        rowsBox.append(sectionCard({
          title: "السجل",
          body: h("div", { class: "card__body" }, emptyState({ icon: "shield", title: "مفيش عمليات مطابقة للفلتر ده.", text: "غيّر الفلتر، أو وسّع الفترة." })),
        }));
        drawPager();
        return;
      }

      const trs = filtered.map((r) => {
        const { op } = actionParts(r.action);
        const changed = diffRows(r.before, r.after).length;
        return h("tr", {},
          h("td", { class: "small muted" }, date(r.created_at || r.meta?.at, { withTime: true })),
          h("td", {}, r.actor_name || (r.actor ? String(r.actor).slice(0, 8) : "النظام")),
          h("td", {}, h("b", {}, op), storageBadges(r)),
          h("td", { class: "small muted" }, entityLabel(r.entity),
            r.entity_raw && r.entity_raw !== r.entity
              ? h("div", { class: "small muted", dir: "ltr", style: { opacity: ".75" } }, r.entity_raw)
              : null),
          h("td", { class: "small muted", dir: "ltr" }, r.entity_id ? String(r.entity_id).slice(0, 8) : "—"),
          h("td", { class: "small muted" }, changed ? `${num(changed)} حقل` : "—"),
          h("td", {}, h("button", { class: "btn btn--ghost btn--sm", onclick: () => showDetail(r) }, "تفاصيل")));
      });

      const head = h("tr", {},
        h("th", {}, "التاريخ"), h("th", {}, "الموظف"), h("th", {}, "الإجراء"),
        h("th", {}, "الكيان"), h("th", {}, "رقم السجل"), h("th", {}, "التغيير"), h("th", {}, ""));

      const table = h("table", { class: "table" }, h("thead", {}, head), h("tbody", {}, ...trs));

      rowsBox.append(sectionCard({
        title: "السجل",
        subtitle: total ? `إجمالي ${num(total)} عملية — الصفحة الحالية ${num(filtered.length)}` : `${num(filtered.length)} عملية`,
        body: h("div", { class: "tableWrap" }, table),
      }));
      drawPager();
    }

    function showDetail(r) {
      const meta = r.meta || {};
      const { deleted, error } = storageFacts(r);
      const before = r.before ?? meta.before ?? meta.old ?? null;
      const after = r.after ?? meta.after ?? meta.new ?? null;
      const reason = r.reason ?? meta.reason ?? meta.note ?? null;
      const diffs = diffRows(before, after);
      const metaKv = Object.entries(meta).filter(([k, v]) => !skipMeta.has(k) && v !== null && v !== "" && typeof v !== "object");

      modal({
        title: "تفاصيل العملية",
        body: h("div", { class: "stack" },
          error ? h("div", { class: "alert alert--error" }, `${STORAGE_AR.storage_error}: ${error}`) : null,
          h("div", { class: "card card--pad" },
            h("div", { class: "kv" }, h("span", {}, "التاريخ"), h("b", {}, date(r.created_at, { withTime: true }))),
            h("div", { class: "kv" }, h("span", {}, "الموظف"), h("b", {}, r.actor_name || "النظام")),
            h("div", { class: "kv" }, h("span", {}, "الإجراء"), h("b", {}, actionParts(r.action).op)),
            h("div", { class: "kv" }, h("span", {}, "الكيان"), h("b", {}, entityLabel(r.entity))),
            h("div", { class: "kv" }, h("span", {}, "رقم السجل"), h("b", { dir: "ltr" }, r.entity_id || "—")),
            reason ? h("div", { class: "kv" }, h("span", {}, "السبب"), h("b", {}, reason)) : null,
            deleted !== null && Number.isFinite(deleted)
              ? h("div", { class: "kv" }, h("span", {}, STORAGE_AR.storage_objects_deleted), h("b", {}, num(deleted)))
              : null,
            error
              ? h("div", { class: "kv" }, h("span", {}, STORAGE_AR.storage_error), h("b", { style: { color: "#B42318" } }, error))
              : null),

          diffs.length
            ? sectionCard({
                title: "اللي اتغيّر",
                subtitle: "القيم قبل وبعد جنب بعض",
                body: h("div", { class: "tableWrap" }, h("table", { class: "table" },
                  h("thead", {}, h("tr", {}, h("th", {}, "الحقل"), h("th", {}, "قبل"), h("th", {}, "بعد"))),
                  h("tbody", {}, ...diffs.map((d) => h("tr", {},
                    h("td", {}, h("b", {}, META_AR[d.k] || d.k)),
                    h("td", { class: "small", style: { color: "#B42318" } }, val(d.before)),
                    h("td", { class: "small", style: { color: "#067647" } }, val(d.after)))))))
              })
            : null,

          (before || after) && !diffs.length
            ? h("div", { class: "grid grid--2" },
                h("div", { class: "card card--pad" }, h("h4", { style: { fontSize: "13px", marginBottom: "8px" } }, "قبل"), jsonBlock(before)),
                h("div", { class: "card card--pad" }, h("h4", { style: { fontSize: "13px", marginBottom: "8px" } }, "بعد"), jsonBlock(after)))
            : null,

          !before && !after
            ? h("div", { class: "note" }, "العملية دي مش مسجّل فيها قيم قبل وبعد — بيتسجّلوا في العمليات اللي بتغيّر بيانات.")
            : null,

          metaKv.length
            ? h("div", { class: "card card--pad" }, h("h4", { style: { fontSize: "13px", marginBottom: "8px" } }, "تفاصيل العملية"),
                ...metaKv.map(([k, v]) => h("div", { class: "kv" },
                  h("span", {}, META_AR[k] || k),
                  h("b", { dir: "auto" }, String(v)))))
            : null,

          h("details", {},
            h("summary", { class: "small muted" }, "البيانات الخام"),
            h("pre", { class: "small", style: { direction: "ltr", whiteSpace: "pre-wrap", marginTop: "8px" } }, JSON.stringify({ before, after, meta }, null, 1)))),
      });
    }

    function isoDay(v, endOfDay = false) {
      if (!v) return null;
      return new Date(`${v}T${endOfDay ? "23:59:59" : "00:00:00"}`).toISOString();
    }

    async function load(nextOffset = 0) {
      offset = nextOffset;
      rowsBox.replaceChildren(h("div", { class: "skel skel--row", style: { height: "120px" } }));
      try {
        const payload = await rpc(RPCS.auditList, {
          p_entity: entitySel.value || null,
          p_entity_id: null,
          p_from: isoDay(fromEl.value),
          p_to: isoDay(toEl.value, true),
          p_limit: PAGE,
          p_offset: offset,
        });
        rows = asArray(payload, ["rows", "audit"]);
        total = Number(payload?.total ?? rows.length) || 0;
      } catch (e) {
        rows = [];
        total = 0;
        /* رفض صلاحية → كارت، وفشل نداء → «مش قادر» + جرّب تاني. مفيش صمت. */
        const dn = denialOf(e);
        rowsBox.replaceChildren(dn
          ? permissionCard({ permission: dn.permission || "audit.read", title: "سجل التدقيق مقفول عليك", text: dn.message })
          : errorState(e, () => load(offset)));
        return;
      }
      render();
    }

    entitySel.addEventListener("change", () => load(0));
    fromEl.addEventListener("change", () => load(0));
    toEl.addEventListener("change", () => load(0));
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
            h("div", {}, h("div", { class: "field__label" }, "بحث"), searchEl)),
          h("div", { class: "row", style: { gap: "8px", alignItems: "center", marginTop: "10px", flexWrap: "wrap" } },
            h("span", { class: "small muted" }, "من"), fromEl,
            h("span", { class: "small muted" }, "إلى"), toEl)),
      }),
      rowsBox,
      pagerBox);

    await load(0);
    return wrap;
  },
};
