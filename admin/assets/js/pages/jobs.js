/* الشغلانات والعمولات */
import { RPCS, STATUS, statusOf } from "../config.js";
import { rpc } from "../lib/api.js";
import { h, pill, emptyState, toast, modal, errorState, textarea, field } from "../lib/ui.js";
import { kpiCard, sectionCard, listController } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { money, date, num, pct } from "../lib/format.js";
import { can } from "../lib/me.js";
import { recordSoftFailure } from "../lib/soft.js";

/* التدخّل الإداري على الشغلانة: إلغاء بسبب إلزامي بيتسجل في التدقيق */
function jobInterveneDialog(j, parentModal) {
  const reason = textarea({ rows: 3, placeholder: "سبب إلغاء الشغلانة (إلزامي)…" });
  const m = modal({
    title: "إلغاء الشغلانة",
    body: h("div", {},
      h("p", { class: "small muted" },
        `الشغلانة: ${j.code || "—"}. الإجراء بيتسجل في سجل التدقيق باسمك ووقته، والقيم قبل وبعد بتتحفظ.`),
      field("السبب", reason)),
    footer: [
      h("button", { class: "btn btn--ghost", onclick: () => m.close() }, "رجوع"),
      h("button", {
        class: "btn btn--danger",
        onclick: async () => {
          const note = reason.value.trim();
          if (note.length < 5) { toast("اكتب سبب واضح (٥ حروف على الأقل)", "error"); return; }
          try {
            await rpc(RPCS.jobIntervene, { p_job: j.id, p_action: "cancel", p_reason: note });
            toast("الشغلانة اتلغت", "ok");
            m.close();
            parentModal?.close?.();
            window.dispatchEvent(new HashChangeEvent("hashchange"));
          } catch (e) { toast(e.message, "error", 7000); }
        },
      }, "تأكيد الإلغاء"),
    ],
  });
}

const TABS = [
  { key: "all", label: "الكل" },
  { key: "agreed", label: "اتفقنا" },
  { key: "in_progress", label: "الشغل بدأ" },
  { key: "completed", label: "خلص" },
  { key: "cancelled", label: "ملغية" },
];

export default {
  title: "الشغلانات",
  subtitle: "الشغلانات اللي اتفقتوا عليها، وعمولتها.",
  async render() {
    let status = "all";
    let rows = [];
    const kpiBox = h("div", { class: "kpis" });

    function computeKpis() {
      const done = rows.filter((r) => r.status === "completed").length;
      const gmv = rows.reduce((s, r) => s + Number(r.final_price ?? r.agreed_price ?? 0), 0);
      const comm = rows.reduce((s, r) => s + Number(r.commission || 0), 0);
      const collected = rows.filter((r) => r.commission_status === "collected").reduce((s, r) => s + Number(r.commission || 0), 0);
      kpiBox.replaceChildren(
        kpiCard({ label: "شغلانات", value: num(rows.length), icon: "check", tone: "blue" }),
        kpiCard({ label: "خلصت", value: num(done), icon: "check", tone: "green", foot: rows.length ? pct((done / rows.length) * 100) : "" }),
        kpiCard({ label: "قيمة الشغلانات", value: money(gmv, { suffix: false }), icon: "trend", tone: "amber" }),
        kpiCard({ label: "العمولات", value: money(comm, { suffix: false }), icon: "wallet", tone: "", foot: `${money(collected, { suffix: false })} محصّلة` }),
      );
    }

    const tabs = h("div", { class: "seg", style: { marginBottom: "14px", flexWrap: "wrap" } },
      ...TABS.map((t) => h("button", {
        class: t.key === status ? "is-active" : "",
        onclick: (e) => {
          status = t.key;
          [...tabs.children].forEach((b) => b.classList.remove("is-active"));
          e.currentTarget.classList.add("is-active");
          list.reload();
        },
      }, t.label))
    );

    const list = listController({
      searchPlaceholder: "ابحث بكود الشغلانة أو اسم المزوّد…",
      load: async ({ search }) => {
        const payload = await rpc(RPCS.jobs, { p_status: status, p_limit: 300 });
        rows = asArray(payload, ["jobs"]);
        computeKpis();
        const f = search ? rows.filter((r) => JSON.stringify(r).toLowerCase().includes(search.toLowerCase())) : rows;
        return { rows: f, total: f.length };
      },
      columns: [
        { label: "الشغلانة", render: (j) => h("div", { class: "cellMain__text" }, h("b", {}, j.description || "شغلانة"), h("small", {}, `${j.code || ""} · ${j.order_code || ""}`)) },
        { label: "المزوّد", render: (j) => j.provider_name || "—" },
        { label: "العميل", render: (j) => j.resident_name || "—" },
        { label: "المتفق", align: "end", render: (j) => j.agreed_price != null ? money(j.agreed_price) : "—" },
        { label: "النهائي", align: "end", render: (j) => j.final_price != null ? money(j.final_price) : "—" },
        { label: "العمولة", align: "end", render: (j) => j.commission != null ? money(j.commission) : "—" },
        { label: "الحالة", render: (j) => pill(j.status, { [j.status]: statusOf(STATUS.order, j.status) }) },
        { label: "العمولة", render: (j) => pill(j.commission_status, { [j.commission_status]: statusOf(STATUS.commission, j.commission_status) }) },
      ],
      onRowClick: async (j) => {
        let detail = null;
        try { detail = await rpc(RPCS.jobDetail, { p_job: j.id }); } catch (e) { recordSoftFailure(e); detail = null; }
        const canCancel = can("jobs.intervene") && !["completed", "cancelled"].includes(String(j.status || ""));
        const m = modal({
          title: "تفاصيل الشغلانة",
          footer: [
            canCancel ? h("button", { class: "btn btn--danger", onclick: () => jobInterveneDialog(j, m) }, "إلغاء الشغلانة") : null,
            h("button", { class: "btn btn--ghost", onclick: () => m.close() }, "إغلاق"),
          ].filter(Boolean),
          body: h("div", { class: "stack" },
            h("div", { style: { fontSize: "16px", fontWeight: 800 } }, j.description || "شغلانة"),
            h("div", { class: "card card--pad" },
              h("div", { class: "kv" }, h("span", {}, "الكود"), h("b", {}, j.code || "—")),
              h("div", { class: "kv" }, h("span", {}, "الطلب"), h("b", {}, j.order_code || "—")),
              h("div", { class: "kv" }, h("span", {}, "المزوّد"), h("b", {}, j.provider_name || "—")),
              h("div", { class: "kv" }, h("span", {}, "العميل"), h("b", {}, j.resident_name || "—")),
              h("div", { class: "kv" }, h("span", {}, "العنوان"), h("b", {}, j.address_text || "—")),
              h("div", { class: "kv" }, h("span", {}, "السعر المتفق"), h("b", {}, j.agreed_price != null ? money(j.agreed_price) : "—")),
              h("div", { class: "kv" }, h("span", {}, "السعر النهائي"), h("b", {}, j.final_price != null ? money(j.final_price) : "—")),
              h("div", { class: "kv" }, h("span", {}, "العمولة"), h("b", {}, j.commission != null ? money(j.commission) : "—")),
              h("div", { class: "kv" }, h("span", {}, "حالة العمولة"), h("b", {}, statusOf(STATUS.commission, j.commission_status).label)),
              h("div", { class: "kv" }, h("span", {}, "اكتملت"), h("b", {}, date(j.completed_at, { withTime: true })))),
            detail ? h("pre", { class: "small", style: { background: "#F8FAFD", padding: "12px", borderRadius: "10px", overflow: "auto", maxHeight: "220px", direction: "ltr" } }, JSON.stringify(detail, null, 1)) : null),
        });
      },
      empty: emptyState({ icon: "check", title: "مفيش شغلانات في الحالة دي · غيّر الفلتر أو استنى شغلانة جديدة." }),
    });

    return h("div", { class: "stack" }, kpiBox, tabs, list.node);
  },
};
