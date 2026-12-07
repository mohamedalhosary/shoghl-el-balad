/* المدفوعات: كل عملية دفع إلكتروني على طلب — الحالة والمرجع والعمولة */
import { TABLES, RPCS, STATUS, statusOf } from "../config.js";
import { select, rpc, toCsv, downloadCsv } from "../lib/api.js";
import { asArray } from "../lib/data.js";
import { h, pill, emptyState, toast, modal, icon } from "../lib/ui.js";
import { sectionCard, kpiCard, listController, kvList } from "../lib/parts.js";
import { denialOf } from "../lib/denial.js";
import { money, date, num } from "../lib/format.js";
import { can } from "../lib/me.js";
import { permissionState } from "../lib/parts.js";

const TABS = [
  { key: "all", label: "الكل" },
  { key: "paid", label: "مدفوع" },
  { key: "pending", label: "بانتظار التأكيد" },
  { key: "created", label: "مستني الدفع" },
  { key: "failed", label: "الدفع مامشيش" },
  { key: "refunded", label: "اترد" },
];

const PROVIDER_AR = { paymob: "Paymob", fawry: "فوري" };
const providerLabel = (p) => PROVIDER_AR[p] || p || "—";
const payPill = (s) => pill(s, { [s]: statusOf(STATUS.payment, s) });

/* كل المدفوعات (آخر 300) — الجدول مقروء للأدمن عن طريق RLS */
async function loadPayments() {
  const { rows } = await select(TABLES.payments, {
    columns: "*",
    order: "created_at.desc",
    limit: 300,
  });
  return rows || [];
}

/* كود الطلب لكل عملية — من نفس RPC الطلبات اللي باقي الصفحات بتستخدمه (svc_admin_orders).
   مفيش أي قراءة مباشرة من svc_orders، ولو النداء فشل بنقولها صريح بدل ما نعرض «—» كأن مفيش بيانات. */
async function orderIndex(ids) {
  const uniq = [...new Set(ids.filter(Boolean))];
  if (!uniq.length) return { map: {}, failed: false, missing: [] };
  try {
    const payload = await rpc(RPCS.orders, { p_status: "all", p_limit: 500 });
    const rows = asArray(payload, ["orders", "requests"]);
    const map = {};
    for (const r of rows) if (r && r.id) map[r.id] = r;
    return { map, failed: false, missing: uniq.filter((id) => !map[id]) };
  } catch (e) {
    return { map: {}, failed: true, error: e, missing: uniq };
  }
}

function paymentDetail(p, order, codeFailed = false) {
  const body = h("div", { class: "stack" },
    h("div", { class: "row row--between" },
      h("div", {},
        h("div", { style: { fontSize: "17px", fontWeight: 800 } }, `دفعة ${money(p.amount)}`),
        h("div", { class: "small muted" }, `الطلب: ${order?.code || (codeFailed ? "كود الطلب مش متاح" : p.order_id || "—")}`)),
      payPill(p.status)),
    h("div", { class: "card card--pad" },
      kvList([
        ["المزوّد", providerLabel(p.provider)],
        ["المبلغ", money(p.amount)],
        ["العملة", p.currency || "EGP"],
        ["العمولة", p.commission != null ? money(p.commission) : "—"],
        ["مرجع المزوّد", p.provider_ref || "—"],
        ["رقم العملية", p.provider_txn || "—"],
        ["رقم الطلب عند المزوّد", p.merchant_order_id || "—"],
        ["اتعملت", p.created_at ? date(p.created_at, { withTime: true }) : "—"],
        ["اتدفعت", p.paid_at ? date(p.paid_at, { withTime: true }) : "—"],
        ["آخر تحديث", p.updated_at ? date(p.updated_at, { withTime: true }) : "—"],
        ["كود الطلب", order?.code || (codeFailed ? "مش متاح" : "—")],
      ])),
    p.raw
      ? sectionCard({
          title: "رد المزوّد الخام",
          subtitle: "زي ما وصل من بوابة الدفع — للمراجعة عند أي خلاف",
          body: h("div", { class: "card__body" },
            h("pre", { class: "small", style: { whiteSpace: "pre-wrap", margin: 0 } },
              JSON.stringify(p.raw, null, 2))),
        })
      : null);
  const m = modal({
    title: "تفاصيل الدفعة",
    body,
    footer: [h("button", { class: "btn btn--ghost", onclick: () => m.close() }, "إغلاق")],
  });
}

export default {
  title: "المدفوعات",
  subtitle: "الدفع أونلاين على الطلبات: الحالة والمرجع والعمولة.",
  async render() {
    if (!can("finance.read")) return permissionState("finance.read", { title: "المدفوعات مقفولة عليك" });
    const all = await loadPayments();
    const idx = await orderIndex(all.map((p) => p.order_id));
    const orders = idx.map;
    const codeOf = (p) => orders[p.order_id]?.code || (idx.failed ? "كود الطلب مش متاح" : String(p.order_id || "").slice(0, 8));

    const paid = all.filter((p) => p.status === "paid");
    const waiting = all.filter((p) => p.status === "pending" || p.status === "created");
    const failed = all.filter((p) => p.status === "failed");
    const sum = (rows, k) => rows.reduce((a, r) => a + (Number(r[k]) || 0), 0);

    const kpis = h("div", { class: "kpis" },
      kpiCard({ label: "إجمالي المدفوع", value: money(sum(paid, "amount")), icon: "wallet", tone: "green",
        foot: `${num(paid.length)} عملية مكتملة` }),
      kpiCard({ label: "بانتظار التأكيد", value: money(sum(waiting, "amount")), icon: "clock", tone: "amber",
        foot: `${num(waiting.length)} عملية مستنية رد المزوّد` }),
      kpiCard({ label: "عمولة التطبيق المدفوعة", value: money(sum(paid, "commission")), icon: "chart", tone: "",
        foot: "من العمليات المدفوعة" }),
      kpiCard({ label: "عمليات فاشلة", value: num(failed.length), icon: "alert", tone: failed.length ? "red" : "",
        foot: failed.length ? "راجعها من الجدول" : "مفيش عمليات فاشلة" }));

    let active = "all";
    const tabs = h("div", { class: "seg", style: { marginBottom: "14px", flexWrap: "wrap" } },
      ...TABS.map((t) => h("button", {
        class: t.key === active ? "is-active" : "",
        onclick: (e) => {
          active = t.key;
          [...tabs.children].forEach((b) => b.classList.remove("is-active"));
          e.currentTarget.classList.add("is-active");
          list.reload();
        },
      }, t.label)));

    const list = listController({
      pageSize: 20,
      searchPlaceholder: "ابحث بكود الطلب أو رقم العملية…",
      load: async ({ search }) => {
        let rows = all;
        if (active !== "all") rows = rows.filter((p) => p.status === active);
        if (search) {
          const q = search.toLowerCase();
          rows = rows.filter((p) => {
            const o = orders[p.order_id] || {};
            return [p.provider_txn, p.provider_ref, p.merchant_order_id, o.code, p.status]
              .filter(Boolean).join(" ").toLowerCase().includes(q);
          });
        }
        return { rows, total: rows.length };
      },
      columns: [
        { label: "الطلب", render: (p) => h("div", { class: "cellMain" },
            h("div", { class: "cellMain__text" },
              h("b", {}, codeOf(p)),
              h("small", {}, providerLabel(p.provider)))) },
        { label: "المبلغ", align: "end", render: (p) => money(p.amount) },
        { label: "العمولة", align: "end", render: (p) => (p.commission != null ? money(p.commission) : "—") },
        { label: "الحالة", render: (p) => payPill(p.status) },
        { label: "رقم العملية", render: (p) => h("span", { class: "small muted" }, p.provider_txn || "—") },
        { label: "التاريخ", render: (p) => h("span", { class: "small muted", title: date(p.created_at, { withTime: true }) },
            date(p.created_at)) },
      ],
      onRowClick: (p) => paymentDetail(p, orders[p.order_id], idx.failed),
      empty: emptyState({
        icon: "wallet",
        title: "مفيش عمليات في الحالة دي",
        text: "أول ما عميل يدفع أونلاين، العملية بتظهر هنا بحالتها.",
      }),
    });

    const exportBtn = h("button", {
      class: "btn btn--soft btn--sm",
      onclick: () => {
        const rows = list.rows.map((p) => ({
          code: codeOf(p),
          provider: p.provider,
          amount: p.amount,
          commission: p.commission,
          status: p.status,
          txn: p.provider_txn || "",
          created_at: p.created_at,
          paid_at: p.paid_at || "",
        }));
        if (!rows.length) { toast("مفيش بيانات تتصدّر.", "error"); return; }
        downloadCsv("payments.csv", toCsv(rows, [
          { key: "code", label: "كود الطلب" },
          { key: "provider", label: "المزوّد" },
          { key: "amount", label: "المبلغ" },
          { key: "commission", label: "العمولة" },
          { key: "status", label: "الحالة" },
          { key: "txn", label: "رقم العملية" },
          { key: "created_at", label: "اتعملت" },
          { key: "paid_at", label: "اتدفعت" },
        ]));
        toast("الملف اتنزّل");
      },
    }, "تصدير CSV");

    const note = all.length
      ? null
      : sectionCard({
          title: "الدفع الإلكتروني لسه متفعّلش",
          subtitle: "الطبقة جاهزة في التطبيق والسيرفر",
          body: h("div", { class: "card__body" },
            h("p", { class: "small muted", style: { margin: 0, lineHeight: "1.8" } },
              "لما مفاتيح Paymob تتحط في أسرار Supabase (ومفتاح الـwebhook)، الدفع بيتفعّل تلقائيًا " +
              "والعمليات بتظهر في الجدول ده. لحد ساعتها التطبيق بيقول للعميل إن الدفع غير مفعّل، والدفع كاش زي ما هو.")),
        });

    const codeDenial = idx.failed ? denialOf(idx.error) : null;
    const codeNote = idx.failed
      ? sectionCard({
          title: codeDenial ? "كود الطلب مقفول عليك — صلاحية ناقصة" : "كود الطلب مش متاح دلوقتي",
          subtitle: "مش قادرين نقرا الطلبات. الأرقام معروضة، وأسماء الطلبات لأ.",
          body: h("div", { class: "card__body" },
            h("p", { class: "small", style: { margin: "0 0 6px", lineHeight: "1.8" } },
              "كود الطلب مش هيظهر لحد ما قراءة الطلبات ترجع تشتغل. مش معناها إن الدفعة ناقصة."),
            h("div", { class: "small muted" }, String(idx.error?.message || idx.error || ""))),
        })
      : idx.missing.length
        ? sectionCard({
            title: `${num(idx.missing.length)} دفعة من غير كود طلب`,
            subtitle: "الطلب أقدم من آخر ٥٠٠ طلب ظاهرين",
            body: h("div", { class: "card__body" },
              h("p", { class: "small muted", style: { margin: 0, lineHeight: "1.8" } },
                "الدفعة معروضة بمعرّف الطلب المختصر — الكود الكامل موجود في صفحة الطلبات.")),
          })
        : null;

    return h("div", {},
      kpis,
      codeNote,
      note,
      tabs,
      sectionCard({
        title: "كل العمليات",
        subtitle: "اضغط على أي صف تشوف تفاصيله ورد المزوّد الخام",
        actions: exportBtn,
        body: list.node,
      }));
  },
};
