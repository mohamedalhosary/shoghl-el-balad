/* المالية: العمولات والتحصيل والتسويات والاستردادات والنزاعات */
import { RPCS, STATUS, statusOf } from "../config.js";
import { rpc, toCsv, downloadCsv } from "../lib/api.js";
import { h, pill, emptyState, toast, modal, field, input, selectEl, textarea, icon, errorState, clear } from "../lib/ui.js";
import { kpiCard, sectionCard, permissionState, failureBody } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { money, date, num, pct } from "../lib/format.js";
import { canSettleManually, can } from "../lib/me.js";
import { denialOf } from "../lib/ui.js";

const methodLabel = (m) => (m === "manual" ? "تحصيل يدوي" : m === "gateway" ? "بوابة دفع" : (m || "—"));

const TABS = [
  { key: "summary", label: "ملخص" },
  { key: "commissions", label: "العمولات" },
  { key: "collections", label: "التحصيل" },
  { key: "payouts", label: "التسويات" },
  { key: "cs", label: "تسويات العمولة" },
  { key: "refunds", label: "الاستردادات" },
  { key: "disputes", label: "النزاعات" },
];

function tableCard({ title, subtitle, columns, rows, emptyText, actions }) {
  return sectionCard({
    title, subtitle, actions,
    body: rows.length
      ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
          h("thead", {}, h("tr", {}, ...columns.map((c) => h("th", { class: c.align === "end" ? "num" : "" }, c.label)))),
          h("tbody", {}, ...rows.map((r) => h("tr", {}, ...columns.map((c) =>
            h("td", { class: c.align === "end" ? "num" : "" }, c.render ? c.render(r) : (r[c.key] ?? "—"))))))))
      : h("div", { class: "card__body" }, emptyState({ icon: "wallet", title: emptyText || "مفيش بيانات في الفترة دي." })),
  });
}

export default {
  title: "المالية",
  subtitle: "العمولات والمستحقات والتحصيل والتسويات",
  async render() {
    let tab = "summary";
    const box = h("div");
    const kpiBox = h("div", { class: "kpis" });
    const cache = {};

    async function load(key, fn) {
      if (cache[key]) return cache[key];
      const v = await fn();
      cache[key] = v;
      return v;
    }

    const api = {
      summary: () => load("summary", () => rpc(RPCS.financeSummary, {})),
      commissions: () => load("commissions", () => rpc(RPCS.commissions, { p_status: "all", p_limit: 200 }).then((x) => asArray(x, ["commissions"]))),
      collections: () => load("collections", () => rpc(RPCS.collections, { p_status: "all", p_limit: 200 }).then((x) => asArray(x, ["collections"]))),
      payouts: () => load("payouts", () => rpc(RPCS.payouts, { p_status: "all", p_limit: 200 }).then((x) => asArray(x, ["payouts"]))),
      refunds: () => load("refunds", () => rpc(RPCS.refunds, { p_status: "all", p_limit: 200 }).then((x) => asArray(x, ["refunds"]))),
      disputes: () => load("disputes", () => rpc(RPCS.disputes, { p_status: "all" }).then((x) => asArray(x, ["disputes"]))),
    };

    function reset(key) { delete cache[key]; }

    /* ---------- شاشات ---------- */
    async function renderSummary() {
      const s = await api.summary();
      kpiBox.replaceChildren(
        kpiCard({ label: "حجم التعاملات", value: money(s.gmv, { suffix: false }), icon: "trend", tone: "amber" }),
        kpiCard({ label: "إجمالي العمولات", value: money(s.commission_total, { suffix: false }), icon: "wallet", tone: "" }),
        kpiCard({ label: "محصّلة", value: money(s.commission_collected, { suffix: false }), icon: "check", tone: "green" }),
        kpiCard({ label: "معلّقة", value: money(s.commission_pending, { suffix: false }), icon: "clock", tone: "blue" }),
        kpiCard({ label: "تحويلات للمزوّدين", value: money(s.payouts_paid, { suffix: false }), icon: "users", tone: "purple" }),
        kpiCard({ label: "استردادات مدفوعة", value: money(s.refunds_paid, { suffix: false }), icon: "alert", tone: "" }),
      );
      const monthly = asArray(s.monthly);
      const methods = asArray(s.by_method);
      box.replaceChildren(h("div", { class: "stack" },
        tableCard({
          title: "شهر بشهر",
          columns: [
            { label: "الشهر", render: (m) => m.month },
            { label: "حجم التعاملات", align: "end", render: (m) => money(m.gmv) },
            { label: "العمولات", align: "end", render: (m) => money(m.commission) },
          ],
          rows: monthly,
          emptyText: "مفيش شهور لسه. تظهر أول ما تتحصّل عمولة.",
        }),
        tableCard({
          title: "حسب طريقة الدفع",
          columns: [
            { label: "الطريقة", render: (m) => m.method },
            { label: "عدد العمليات", align: "end", render: (m) => num(m.cnt) },
            { label: "الإجمالي", align: "end", render: (m) => money(m.amount) },
          ],
          rows: methods,
          emptyText: "مفيش تحصيلات لسه. بتظهر أول ما المزوّد يسجّل.",
        })
      ));
    }

    /* ---------- التزامات العمولة ---------- */
    const COMM_FILTERS = [
      { key: "all", label: "الكل" },
      { key: "pending", label: "مستحقة" },
      { key: "collected", label: "محصّلة" },
      { key: "waived", label: "معفاة" },
      { key: "cancelled", label: "ملغية" },
    ];
    let commFilter = "all";

    function overdueDays(c) {
      if (c.status !== "pending" || !c.due_at) return 0;
      const d = Math.floor((Date.now() - new Date(c.due_at).getTime()) / 86400000);
      return d > 0 ? d : 0;
    }

    async function renderCommissions() {
      const all = await api.commissions();
      const rows = commFilter === "all" ? all : all.filter((c) => c.status === commFilter);
      const sum = (k) => all.filter((c) => c.status === k).reduce((t, c) => t + Number(c.amount || 0), 0);
      kpiBox.replaceChildren(
        kpiCard({ label: "التزامات مستحقة", value: money(sum("pending"), { suffix: false, decimals: 2 }), icon: "clock", tone: "amber" }),
        kpiCard({ label: "محصّلة", value: money(sum("collected"), { suffix: false, decimals: 2 }), icon: "check", tone: "green" }),
        kpiCard({ label: "معفاة", value: money(sum("waived"), { suffix: false, decimals: 2 }), icon: "wallet", tone: "" }),
        kpiCard({ label: "متأخرة عن الاستحقاق", value: num(all.filter((c) => overdueDays(c) > 0).length), icon: "alert", tone: "red" }),
      );
      const chips = h("div", { class: "seg", style: { flexWrap: "wrap", marginBottom: "14px" } },
        ...COMM_FILTERS.map((f) => h("button", {
          class: f.key === commFilter ? "is-active" : "",
          onclick: (e) => {
            commFilter = f.key;
            [...e.currentTarget.parentNode.children].forEach((b) => b.classList.remove("is-active"));
            e.currentTarget.classList.add("is-active");
            renderTab();
          },
        }, f.label)));
      const card = tableCard({
        title: "التزامات العمولة",
        subtitle: "كل عمولة مربوطة بشغلانة — مفيش احتساب مكرر ومفيش خصم تلقائي أو غرامة",
        actions: h("button", {
          class: "btn btn--ghost btn--sm",
          onclick: () => downloadCsv(`commissions-${new Date().toISOString().slice(0, 10)}.csv`, toCsv(all, [
            { key: "job_code", label: "الشغلانة" }, { key: "provider_name", label: "المزوّد" },
            { key: "provider_phone", label: "الموبايل" },
            { key: "base_amount", label: "قيمة الشغل" }, { key: "rate", label: "النسبة" },
            { key: "amount", label: "العمولة" }, { key: "status", label: "الحالة" },
            { key: "due_at", label: "الاستحقاق" }, { key: "collected_at", label: "تاريخ التحصيل" },
          ])),
        }, "تصدير CSV"),
        columns: [
          { label: "الشغلانة", render: (c) => h("div", { class: "cellMain__text" }, h("b", {}, c.job_code || "—"), h("small", {}, c.provider_name || "")) },
          { label: "قيمة الشغل", align: "end", render: (c) => money(c.base_amount, { decimals: 2 }) },
          { label: "النسبة", align: "end", render: (c) => pct((c.rate || 0) * 100, { decimals: 0 }) },
          { label: "العمولة", align: "end", render: (c) => h("b", {}, money(c.amount, { decimals: 2 })) },
          { label: "الاستحقاق", render: (c) => {
              const late = overdueDays(c);
              return h("div", { class: "cellMain__text" },
                h("span", { class: "small" }, date(c.due_at)),
                late ? h("small", { style: { color: "#c0392b" } }, `متأخر ${num(late)} يوم`) : null);
            } },
          { label: "التحصيل", render: (c) => c.collected_at ? h("span", { class: "small muted" }, date(c.collected_at)) : h("span", { class: "small muted" }, "—") },
          { label: "الحالة", render: (c) => pill(c.status, { [c.status]: statusOf(STATUS.commission, c.status) }) },
          { label: "", render: (c) => c.status === "pending"
              ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => setCommissionStatus(c, "waived") }, "إعفاء")
              : (c.status === "waived"
                  ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => setCommissionStatus(c, "pending") }, "إرجاع")
                  : null) },
        ],
        rows,
        emptyText: "مفيش عمولات بالحالة دي. جرّب فلتر تاني.",
      });
      box.replaceChildren(h("div", { class: "stack" }, chips, card));
    }

    async function renderCollections() {
      kpiBox.replaceChildren();
      const rows = await api.collections();
      const pending = rows.filter((c) => c.status === "pending");
      const cols = [
        { label: "التحصيل", render: (c) => h("div", { class: "cellMain__text" }, h("b", {}, c.job_code || "—"), h("small", {}, c.provider_name || "")) },
        { label: "المبلغ", align: "end", render: (c) => h("b", {}, money(c.amount, { decimals: 2 })) },
        { label: "الطريقة", render: (c) => c.method || "—" },
        { label: "المرجع", render: (c) => c.reference || "—" },
        { label: "الإثبات", render: (c) => c.proof_path
            ? h("span", { class: "tag", title: c.proof_path }, "مرفق")
            : h("span", { class: "small muted" }, c.proof_note || "بدون إثبات") },
        { label: "سُجّل في", render: (c) => h("span", { class: "small muted" }, date(c.submitted_at, { withTime: true })) },
        { label: "الحالة", render: (c) => pill(c.status, { [c.status]: statusOf(STATUS.collection, c.status) }) },
        { label: "", render: (c) => h("div", { class: "row", style: { gap: "6px" } },
            c.status === "pending"
              ? h("span", { class: "row", style: { gap: "6px" } },
                  h("button", { class: "btn btn--primary btn--sm", onclick: () => reviewCollection(c, true) }, "اعتماد"),
                  h("button", { class: "btn btn--danger btn--sm", onclick: () => reviewCollection(c, false) }, "رفض"))
              : (c.status === "approved" && can("finance.settlements")
                  ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => reverseCollection(c) }, "عكس")
                  : h("span", { class: "small muted" }, c.reviewed_at ? date(c.reviewed_at) : ""))) },
      ];
      box.replaceChildren(h("div", { class: "stack" },
        sectionCard({
          title: "تسوية يدوية للعمولة",
          subtitle: "المكتب قبض العمولة نقدًا أو بتحويل؟ سجّلها هنا، وبتتسجل في سجل التدقيق.",
          body: h("div", { class: "row", style: { gap: "10px", flexWrap: "wrap", alignItems: "center" } },
            canSettleManually()
              ? h("button", { class: "btn btn--primary btn--sm", onclick: openManualSettlement }, "+ تسجيل تسوية يدوية")
              : null,
            h("span", { class: "small muted" },
              pending.length ? `${num(pending.length)} تحصيل بانتظار المراجعة` : "مفيش تحصيلات بانتظار المراجعة"),
            canSettleManually() ? null : h("span", { class: "small muted" }, "التسوية اليدوية متاحة لمدير عام أو مالي بس")),
        }),
        tableCard({
          title: "التحصيل",
          subtitle: "المزوّد بيسجّل تحصيل بإثبات، والإدارة بتراجعه قبل ما يتحوّل لمحصّل",
          columns: cols, rows, emptyText: "مفيش تحصيلات مسجلة. أول ما مزوّد يسجّل تحصيل هتلاقيه هنا.",
        })
      ));
    }

    /* عكس تحصيل — بيرجّع العمولة مستحقة من غير ما يمسح الصف */
    function reverseCollection(c) {
      const reason = textarea({ placeholder: "سبب العكس (إلزامي) — بيتسجل في سجل التدقيق", rows: 3 });
      const m = modal({
        title: "عكس تحصيل",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { class: "kv" }, h("span", {}, "المزوّد"), h("b", {}, c.provider_name || "—")),
            h("div", { class: "kv" }, h("span", {}, "الشغلانة"), h("b", {}, c.job_code || "—")),
            h("div", { class: "kv" }, h("span", {}, "المبلغ"), h("b", {}, money(c.amount, { decimals: 2 }))),
            h("div", { class: "kv" }, h("span", {}, "الحالة"), h("b", {}, statusOf(STATUS.collection, c.status).label))),
          h("div", { class: "note", style: { marginBottom: "10px" } },
            "العكس مش بيمسح الصف — بيحوّله لـ«معكوس» ويرجّع العمولة مستحقة. لو العمولة اتسوّت، لازم تعكس التسوية الأول من تابّ «تسويات العمولة»."),
          field("سبب العكس", reason)),
        footer: [h("button", {
          class: "btn btn--danger",
          onclick: async () => {
            if (reason.value.trim().length < 5) { toast("سبب العكس إلزامي", "error"); return; }
            try {
              await rpc(RPCS.collectionReverse, { p_collection: c.id, p_reason: reason.value.trim() });
              toast("التحصيل اتعكس، والعمولة رجعت مستحقة", "ok");
              m.close(); reset("collections"); reset("commissions"); reset("summary"); renderTab();
            } catch (e) { toast(e.message, "error", 8000); }
          },
        }, "عكس")],
      });
    }

    /* إعفاء/إرجاع التزام عمولة — بقرار موثّق */
    function setCommissionStatus(c, status) {
      const waive = status === "waived";
      const note = textarea({ placeholder: waive ? "سبب الإعفاء (إلزامي) — بيتسجل في سجل التدقيق" : "سبب الإرجاع لمستحقة", rows: 3 });
      const m = modal({
        title: waive ? "إعفاء التزام عمولة" : "إرجاع الالتزام لمستحق",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { class: "kv" }, h("span", {}, "الشغلانة"), h("b", {}, c.job_code || "—")),
            h("div", { class: "kv" }, h("span", {}, "المزوّد"), h("b", {}, c.provider_name || "—")),
            h("div", { class: "kv" }, h("span", {}, "قيمة العمولة"), h("b", {}, money(c.amount, { decimals: 2 })))),
          field(waive ? "سبب الإعفاء" : "السبب", note)),
        footer: [h("button", {
          class: waive ? "btn btn--danger" : "btn btn--primary",
          onclick: async () => {
            if (note.value.trim().length < 5) { toast("اكتب سبب العكس الأول.", "error"); return; }
            try {
              await rpc(RPCS.commissionStatus, { p_id: c.id, p_status: status, p_note: note.value.trim() });
              toast(waive ? "تم إعفاء الالتزام" : "الالتزام رجع مستحق", "ok");
              m.close(); reset("commissions"); reset("summary"); renderTab();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, waive ? "إعفاء" : "إرجاع")],
      });
    }

    /* تسجيل تحصيل/تسوية يدوية من الإدارة على شغلانة اتعملت */
    async function openManualSettlement() {
      let jobs = [];
      try {
        jobs = await rpc(RPCS.jobs, { p_status: "all", p_limit: 200 }).then((x) => asArray(x, ["jobs"]));
      } catch (e) { toast("مش قادرين نجيب الشغلانات دلوقتي.", "error"); return; }
      const open = jobs.filter((j) => String(j.commission_status || "pending") === "pending" && Number(j.commission || 0) > 0);
      if (!open.length) { toast("مفيش شغلانات عليها عمولة مستحقة", "info"); return; }

      const jobSel = selectEl(open.map((j) => ({
        value: j.id,
        label: `${j.code || "—"} · ${j.provider_name || "مزوّد"} · عمولة ${money(j.commission, { suffix: false })}`,
      })));
      const amount = input({ type: "number", step: "0.01", min: "0", dir: "ltr" });
      const collectedOn = input({ type: "date" });
      collectedOn.value = new Date().toISOString().slice(0, 10);
      const method = selectEl([
        { value: "cash", label: "كاش" },
        { value: "vodafone_cash", label: "فودافون كاش" },
        { value: "instapay", label: "إنستاباي" },
        { value: "bank_transfer", label: "تحويل بنكي" },
        { value: "other", label: "طريقة تانية" },
      ]);
      const reference = input({ placeholder: "رقم مرجع التحصيل / إيصال", dir: "ltr" });
      const note = textarea({ placeholder: "ملاحظة التسوية (بتتحفظ في سجل التدقيق)", rows: 3 });
      const fill = () => {
        const j = open.find((x) => x.id === jobSel.value);
        if (j) amount.value = Number(j.commission || 0).toFixed(2);
      };
      jobSel.addEventListener("change", fill);
      fill();

      const m = modal({
        title: "تسجيل تسوية يدوية",
        body: h("div", {},
          h("div", { class: "note", style: { marginBottom: "12px" } },
            "المرحلة الحالية تسوية يدوية: بتسجّل المبلغ المحصّل على الشغلانة، والعمولة بتتحول لمحصّلة بعد الاعتماد. مفيش خصم تلقائي ولا غرامة."),
          field("الشغلانة", jobSel),
          field("قيمة العمولة المحصّلة", amount, "الرقم ده هو عمولة المنصة على الشغلانة، مش مبلغ العميل. افتراضيًا بيتعبّى بقيمة العمولة المستحقة."),
          field("تاريخ التحصيل", collectedOn),
          field("طريقة التحصيل", method),
          field("مرجع التحصيل", reference),
          field("ملاحظة", note)),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            const j = open.find((x) => x.id === jobSel.value);
            if (!j) { toast("اختار الشغلانة الأول", "error"); return; }
            const amt = Number(amount.value);
            if (!(amt > 0)) { toast("اكتب قيمة عمولة صحيحة", "error"); return; }
            try {
              await rpc(RPCS.collectionRecord, {
                p_job: j.id,
                p_amount: amt,
                p_method: method.value,
                p_reference: reference.value.trim() || null,
                p_collected_at: collectedOn.value ? `${collectedOn.value}T12:00:00Z` : null,
                p_note: note.value.trim() || null,
              });
              toast("التسوية اليدوية اتسجلت", "ok");
              m.close(); reset("collections"); reset("commissions"); reset("summary"); renderTab();
            } catch (e) {
              const msg = String(e.message || "");
              toast(/PGRST202|not find|does not exist/i.test(msg)
                ? "تسجيل التحصيل اليدوي لسه مش متاح. طلبناه من فريق الباك اند."
                : msg, "error", 8000);
            }
          },
        }, "تسجيل")],
      });
    }

    function reviewCollection(c, approve) {
      const note = textarea({ placeholder: "ملاحظة المراجعة…", rows: 3 });
      const m = modal({
        title: approve ? "اعتماد تحصيل" : "رفض تحصيل",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { class: "kv" }, h("span", {}, "الشغلانة"), h("b", {}, c.job_code || "—")),
            h("div", { class: "kv" }, h("span", {}, "المبلغ"), h("b", {}, money(c.amount))),
            h("div", { class: "kv" }, h("span", {}, "الإثبات"), h("b", {}, c.proof_path || c.proof_note || "—"))),
          field("ملاحظة", note)),
        footer: [h("button", {
          class: `btn ${approve ? "btn--primary" : "btn--danger"}`,
          onclick: async () => {
            try {
              await rpc(RPCS.collectionReview, { p_id: c.id, p_approve: approve, p_note: note.value || null });
              toast(approve ? "تم اعتماد التحصيل" : "تم رفض التحصيل", "ok");
              m.close(); reset("collections"); reset("summary"); renderTab();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, approve ? "اعتماد" : "رفض")],
      });
    }

    async function renderPayouts() {
      kpiBox.replaceChildren();
      const rows = await api.payouts();
      const cols = [
        { label: "التسوية", render: (p) => h("div", { class: "cellMain__text" }, h("b", {}, p.payout_no || "—"), h("small", {}, p.provider_name || "")) },
        { label: "الإجمالي", align: "end", render: (p) => money(p.gross) },
        { label: "العمولة", align: "end", render: (p) => money(p.commission) },
        { label: "الصافي", align: "end", render: (p) => h("b", {}, money(p.net)) },
        { label: "الحالة", render: (p) => pill(p.status, { [p.status]: statusOf(STATUS.payout, p.status) }) },
        { label: "", render: (p) => p.status !== "paid"
            ? (canSettleManually()
                ? h("div", { class: "row", style: { gap: "6px" } },
                    p.status === "pending" ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => setPayout(p, "approved") }, "اعتماد") : null,
                    h("button", { class: "btn btn--primary btn--sm", onclick: () => setPayout(p, "paid") }, "تم التحويل"))
                : h("span", { class: "small muted" }, "اعتماد التسوية والتحويل محتاجين صلاحية finance.settlements"))
            : h("span", { class: "small muted" }, date(p.paid_at)) },
      ];
      box.replaceChildren(tableCard({
        title: "التسويات",
        subtitle: "مستحقات المزوّدين بعد خصم العمولة",
        actions: h("button", { class: "btn btn--primary btn--sm", onclick: createPayout }, "+ تسوية جديدة"),
        columns: cols, rows, emptyText: "مفيش تسويات لسه. بتتكوّن لما العمولة تتحصّل.",
      }));
    }

    async function setPayout(p, status) {
      const ref = input({ placeholder: "رقم مرجع التحويل (اختياري)", dir: "ltr" });
      const reason = textarea({ placeholder: "سبب القرار (إلزامي — ٥ حروف على الأقل) وبيتسجل في سجل التدقيق", rows: 3 });
      const m = modal({
        title: status === "paid" ? "تأكيد التحويل" : "اعتماد التسوية",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { class: "kv" }, h("span", {}, "المزوّد"), h("b", {}, p.provider_name || "—")),
            h("div", { class: "kv" }, h("span", {}, "الصافي"), h("b", {}, money(p.net)))),
          field("مرجع التحويل", ref),
          field("السبب", reason)),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            if (reason.value.trim().length < 5) { toast("اكتب سبب القرار (٥ حروف على الأقل)", "error"); return; }
            try {
              await rpc(RPCS.payoutSet, { p_id: p.id, p_status: status, p_reference: ref.value.trim() || null, p_reason: reason.value.trim() });
              toast("اتحدّث", "ok"); m.close(); reset("payouts"); renderTab();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "حفظ")],
      });
    }

    async function createPayout() {
      /* لو قايمة المزوّدين مش مسموحة، بنقولها — مش بنفتح اختيار فاضي */
      let providers = [];
      try {
        providers = asArray(await rpc(RPCS.providers, { p_status: "approved" }), ["providers"]);
      } catch (e) {
        const dn = denialOf(e);
        toast(dn ? `صلاحية ناقصة: ${dn.permission || "قايمة المزوّدين"}` : e.message, "error", 6000);
        return;
      }
      const sel = selectEl(providers.map((p) => ({ value: p.id, label: p.display_name || p.phone || p.id.slice(0, 8) })));
      const from = input({ type: "date" });
      const to = input({ type: "date" });
      const m = modal({
        title: "تسوية جديدة",
        body: h("div", {},
          field("المزوّد", sel),
          field("من تاريخ", from),
          field("إلى تاريخ", to, "لو سيبتها فاضية بتاخد كل العمولات المحصّلة غير المسوّاة.")),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            try {
              await rpc(RPCS.payoutCreate, { p_provider: sel.value, p_from: from.value || null, p_to: to.value || null });
              toast("التسوية اتكوّنت", "ok"); m.close(); reset("payouts"); renderTab();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "تكوين")],
      });
    }

    /* تسويات العمولة: تجميع عمولات محصّلة لمزوّد في تسوية واحدة */
    async function renderCommissionSettlements() {
      kpiBox.replaceChildren();
      let providers = [], provErr = null;
      try { providers = asArray(await rpc(RPCS.providers, { p_status: "approved" }), ["providers"]); } catch (e) { provErr = e; }
      if (provErr) {
        /* من غير قايمة المزوّدين مفيش تسوية تتكوّن — بنقول السبب بدل اختيار فاضي */
        const dn = denialOf(provErr);
        box.replaceChildren(dn
          ? permissionState(dn.permission || "finance.read", { title: "تسويات العمولة مقفولة عليك" })
          : sectionCard({ title: "تسويات العمولة", body: h("div", { class: "card__body" }, errorState(provErr, () => location.reload())) }));
        return;
      }
      const provSel = selectEl(providers.map((p) => ({ value: p.id, label: p.display_name || p.phone || String(p.id).slice(0, 8) })));
      const dueBox = h("div", { class: "card__body" }, h("div", { class: "small muted" }, "اختار مزوّد لعرض العمولات المستحقة."));
      const listBox = h("div", { class: "card__body" }, h("div", { class: "small muted" }, "…"));
      const checks = [];

      async function loadProvider() {
        const pid = provSel.value;
        if (!pid) return;
        clear(dueBox); checks.length = 0;
        dueBox.append(h("div", { class: "small muted" }, "بنجيب المستحقات…"));
        let items = [], dueErr = null;
        try { items = asArray(await rpc(RPCS.commissionDue, { p_provider: pid }), ["items"]); } catch (e) { dueErr = e; }
        clear(dueBox);
        if (dueErr) {
          dueBox.append(failureBody(dueErr, "finance.read", "العمولات المستحقة مش بتتحمّل للحساب ده — مش إن مفيش مستحقات."));
        } else if (!items.length) {
          dueBox.append(h("div", { class: "note" }, "مفيش عمولات محصّلة غير مسوّاة للمزوّد ده. كل حاجة اتسوّت."));
        } else {
          const rows = items.map((it) => {
            const cb = h("input", { type: "checkbox", checked: true });
            cb.dataset.id = it.id;
            checks.push({ cb, item: it });
            return h("tr", {},
              h("td", {}, cb),
              h("td", {}, h("b", {}, it.job_code || "—")),
              h("td", { class: "num" }, money(it.amount, { decimals: 2 })),
              h("td", {}, pill(it.status, { [it.status]: statusOf(STATUS.commission, it.status) })),
              h("td", { class: "small muted" }, date(it.created_at || it.collected_at)));
          });
          dueBox.append(h("div", { class: "tableWrap" }, h("table", { class: "table" },
            h("thead", {}, h("tr", {}, h("th", {}, ""), h("th", {}, "الشغلانة"), h("th", {}, "العمولة"), h("th", {}, "الحالة"), h("th", {}, "التاريخ"))),
            h("tbody", {}, ...rows))));
        }
        await loadSettlements(pid);
      }

      async function loadSettlements(pid) {
        clear(listBox);
        listBox.append(h("div", { class: "small muted" }, "بنجيب التسويات…"));
        let items = [], settleErr = null;
        try {
          const payload = await rpc(RPCS.commissionSettlements, { p_provider: pid, p_status: null, p_limit: 100 });
          items = Array.isArray(payload) ? payload : asArray(payload, ["items", "settlements"]);
        } catch (e) { settleErr = e; }
        clear(listBox);
        if (settleErr) { listBox.append(failureBody(settleErr, "finance.read", "التسويات السابقة مش بتتحمّل للحساب ده — مش إن مفيش تسويات.")); return; }
        if (!items.length) { listBox.append(h("div", { class: "note" }, "مفيش تسويات سابقة للمزوّد ده.")); return; }
        const rows = items.map((st) => h("tr", {},
          h("td", {}, h("b", {}, st.settlement_no || st.reference || String(st.id).slice(0, 8)),
            st.reference && st.settlement_no ? h("div", { class: "small muted" }, st.reference) : null),
          h("td", { class: "num" }, money(st.amount ?? st.total, { decimals: 2 })),
          h("td", { class: "num" }, num(st.items ?? 0)),
          h("td", {}, methodLabel(st.method)),
          h("td", {}, pill(st.status, { [st.status]: statusOf(STATUS.commissionSettlement, st.status) })),
          h("td", { class: "small muted" }, date(st.recorded_at || st.created_at || st.confirmed_at, { withTime: true })),
          h("td", {}, st.status !== "reversed"
            ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => reverseSettlement(st, pid) }, "عكس")
            : h("span", { class: "small muted" }, "—"))));
        listBox.append(h("div", { class: "tableWrap" }, h("table", { class: "table" },
          h("thead", {}, h("tr", {}, h("th", {}, "التسوية"), h("th", {}, "المبلغ"), h("th", {}, "العمولات"), h("th", {}, "الطريقة"), h("th", {}, "الحالة"), h("th", {}, "التاريخ"), h("th", {}, ""))),
          h("tbody", {}, ...rows))));
      }

      function openSettle() {
        const pid = provSel.value;
        const picked = checks.filter((c) => c.cb.checked).map((c) => c.item.id);
        if (!pid) { toast("اختار المزوّد الأول", "error"); return; }
        if (!picked.length) { toast("اختار عمولة واحدة على الأقل", "error"); return; }
        const total = checks.filter((c) => c.cb.checked).reduce((t, c) => t + Number(c.item.amount || 0), 0);
        const method = selectEl([{ value: "manual", label: "تحصيل يدوي (كاش/تحويل بره النظام)" }, { value: "gateway", label: "بوابة دفع" }]);
        const reference = input({ placeholder: "رقم مرجع التحصيل/الإيصال", dir: "ltr" });
        const note = textarea({ placeholder: "ملاحظة التسوية (بتتحفظ في سجل التدقيق)", rows: 3 });
        const m = modal({
          title: "تسوية عمولة",
          body: h("div", {},
            h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
              h("div", { class: "kv" }, h("span", {}, "عدد العمولات"), h("b", {}, num(picked.length))),
              h("div", { class: "kv" }, h("span", {}, "إجمالي قيمة العمولة"), h("b", {}, money(total, { decimals: 2 })))),
            field("طريقة التحصيل", method),
            field("المرجع", reference),
            field("سبب التسوية (إلزامي — ٥ حروف على الأقل)", note)),
          footer: [h("button", {
            class: "btn btn--primary",
            onclick: async () => {
              if (note.value.trim().length < 5) { toast("اكتب سبب التسوية (٥ حروف على الأقل)", "error"); return; }
              try {
                await rpc(RPCS.commissionSettle, {
                  p_provider: pid,
                  p_commission_ids: picked,
                  p_method: method.value,
                  p_reference: reference.value.trim() || null,
                  p_note: note.value.trim(),
                  p_reason: note.value.trim(),
                });
                toast("تم تكوين التسوية", "ok"); m.close(); loadProvider(); reset("summary"); reset("commissions");
              } catch (e) { toast(e.message, "error", 7000); }
            },
          }, "تسوية")],
        });
      }

      function reverseSettlement(st, pid) {
        const reason = textarea({ placeholder: "سبب عكس التسوية (إلزامي)", rows: 3 });
        const m = modal({
          title: "عكس تسوية",
          body: h("div", {},
            h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
              h("div", { class: "kv" }, h("span", {}, "المرجع"), h("b", {}, st.settlement_no || st.reference || String(st.id).slice(0, 8))),
              h("div", { class: "kv" }, h("span", {}, "المبلغ"), h("b", {}, money(st.amount ?? st.total, { decimals: 2 })))),
            field("السبب", reason)),
          footer: [h("button", {
            class: "btn btn--danger",
            onclick: async () => {
              if (reason.value.trim().length < 5) { toast("اكتب السبب", "error"); return; }
              try {
                await rpc(RPCS.commissionSettleReverse, { p_settlement: st.id, p_reason: reason.value.trim() });
                toast("التسوية اتعكست", "ok"); m.close(); loadSettlements(pid); reset("summary");
              } catch (e) { toast(e.message, "error", 7000); }
            },
          }, "عكس")],
        });
      }

      provSel.addEventListener("change", loadProvider);
      box.replaceChildren(h("div", { class: "stack" },
        sectionCard({
          title: "تسويات العمولة",
          subtitle: "تجميع العمولات المحصّلة غير المسوّاة لمزوّد في تسوية واحدة. يدوي دلوقتي.",
          actions: h("button", { class: "btn btn--primary btn--sm", onclick: openSettle }, "تكوين تسوية"),
          body: h("div", { class: "card__body" }, h("div", { class: "field__label" }, "المزوّد"), provSel, h("div", { style: { marginTop: "12px" } }, dueBox)),
        }),
        sectionCard({ title: "التسويات السابقة", body: listBox }),
      ));
      loadProvider();
    }

    async function renderRefunds() {
      kpiBox.replaceChildren();
      const rows = await api.refunds();
      box.replaceChildren(tableCard({
        title: "الاستردادات",
        subtitle: "طلب استرداد بيتحوّل لفلوس بس بعد قرار الإدارة",
        columns: [
          { label: "الطلب", render: (r) => h("div", { class: "cellMain__text" }, h("b", {}, r.order_code || "—"), h("small", {}, r.resident_name || "")) },
          { label: "المبلغ", align: "end", render: (r) => money(r.amount) },
          { label: "السبب", render: (r) => r.reason || "—" },
          { label: "الحالة", render: (r) => pill(r.status, { [r.status]: statusOf(STATUS.refund, r.status) }) },
          { label: "التاريخ", render: (r) => h("span", { class: "small muted" }, date(r.created_at)) },
          { label: "", render: (r) => r.status === "pending"
              ? h("div", { class: "row", style: { gap: "6px" } },
                  h("button", { class: "btn btn--primary btn--sm", onclick: () => decideRefund(r, true) }, "اعتماد"),
                  h("button", { class: "btn btn--danger btn--sm", onclick: () => decideRefund(r, false) }, "رفض"))
              : null },
        ],
        rows, emptyText: "مفيش طلبات استرداد لسه. العميل هو اللي بيطلبها.",
      }));
    }

    function decideRefund(r, approve) {
      const note = textarea({ placeholder: "القرار وسببه…", rows: 3 });
      const m = modal({
        title: approve ? "اعتماد استرداد" : "رفض استرداد",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { class: "kv" }, h("span", {}, "الطلب"), h("b", {}, r.order_code || "—")),
            h("div", { class: "kv" }, h("span", {}, "المبلغ"), h("b", {}, money(r.amount))),
            h("div", { class: "kv" }, h("span", {}, "السبب"), h("b", {}, r.reason || "—"))),
          field("سبب القرار", note)),
        footer: [h("button", {
          class: `btn ${approve ? "btn--primary" : "btn--danger"}`,
          onclick: async () => {
            if (note.value.trim().length < 5) { toast("اكتب سبب القرار (٥ حروف على الأقل)", "error"); return; }
            try {
              /* التوقيع الحقيقي على السيرفر: p_refund (مش p_id) — اتأكد بالفحص */
              await rpc(RPCS.refundDecide, { p_refund: r.id, p_approve: approve, p_note: note.value.trim() });
              toast("القرار اتسجل", "ok"); m.close(); reset("refunds"); reset("summary"); renderTab();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "حفظ")],
      });
    }

    async function renderDisputes() {
      kpiBox.replaceChildren();
      const rows = await api.disputes();
      box.replaceChildren(tableCard({
        title: "النزاعات",
        subtitle: "كل نزاع محتاج قرار موثّق",
        columns: [
          { label: "النزاع", render: (d) => h("div", { class: "cellMain__text" }, h("b", {}, d.reason || "نزاع"), h("small", {}, d.code || "")) },
          { label: "الحالة", render: (d) => pill(d.status, { [d.status]: statusOf(STATUS.dispute, d.status) }) },
          { label: "القرار", render: (d) => d.decision || "—" },
          { label: "التاريخ", render: (d) => h("span", { class: "small muted" }, date(d.created_at)) },
          { label: "", render: (d) => (d.status === "open" || d.status === "reviewing")
              ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => resolveDispute(d) }, "قرار") : null },
        ],
        rows, emptyText: "مفيش نزاعات مفتوحة. الشغل ماشي تمام.",
      }));
    }

    function resolveDispute(d) {
      const status = selectEl([
        { value: "resolved_refund", label: "استرداد للعميل" },
        { value: "resolved_release", label: "تحرير للمزوّد" },
        { value: "resolved_reject", label: "رفض الشكوى" },
      ]);
      const decision = textarea({ placeholder: "القرار وسببه (بيتسجّل في سجل النزاع)…", rows: 4 });
      const m = modal({
        title: "قرار نزاع",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { class: "kv" }, h("span", {}, "السبب"), h("b", {}, d.reason || "—")),
            h("div", { class: "kv" }, h("span", {}, "الطلب"), h("b", {}, d.code || d.order_code || "—"))),
          field("القرار", status),
          field("التفاصيل", decision)),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            if (decision.value.trim().length < 5) { toast("اكتب تفاصيل القرار (٥ حروف على الأقل)", "error"); return; }
            try {
              await rpc(RPCS.disputeResolve, { p_id: d.id, p_status: status.value, p_decision: decision.value.trim() });
              toast("تم تسجيل القرار", "ok"); m.close(); reset("disputes"); renderTab();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "حفظ القرار")],
      });
    }

    /* ---------- التبويبات ---------- */
    const tabBar = h("div", { class: "seg", style: { flexWrap: "wrap" } },
      ...TABS.map((t) => h("button", {
        class: t.key === tab ? "is-active" : "",
        onclick: (e) => {
          tab = t.key;
          [...tabBar.children].forEach((b) => b.classList.remove("is-active"));
          e.currentTarget.classList.add("is-active");
          renderTab();
        },
      }, t.label))
    );

    async function renderTab() {
      box.replaceChildren(h("div", { class: "skel skel--row", style: { height: "140px" } }));
      try {
        if (tab === "summary") await renderSummary();
        else if (tab === "commissions") await renderCommissions();
        else if (tab === "collections") await renderCollections();
        else if (tab === "payouts") await renderPayouts();
        else if (tab === "cs") await renderCommissionSettlements();
        else if (tab === "refunds") await renderRefunds();
        else await renderDisputes();
      } catch (e) {
        box.replaceChildren(errorState(e, renderTab));
      }
    }

    await renderTab();
    return h("div", { class: "stack" }, kpiBox, tabBar, box);
  },
};
