/* التقارير: ملخص المنصة + جداول قابلة للتصدير */
import { RPCS, STATUS, statusOf } from "../config.js";
import { rpc, toCsv, downloadCsv } from "../lib/api.js";
import { h, emptyState, icon, input, selectEl, toast } from "../lib/ui.js";
import { kpiCard, sectionCard } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { money, date, num, pct } from "../lib/format.js";
import { permissionState } from "../lib/parts.js";

/* أعمدة التصدير لكل نوع: المفتاح الحقيقي + العنوان العربي */
const EXPORTS = {
  orders: {
    label: "الطلبات",
    load: async () => asArray(await rpc(RPCS.orders, { p_status: "all", p_limit: 1000 }), ["orders"]),
    cols: [
      ["code", "الكود"], ["status", "الحالة"], ["service_name", "الخدمة"], ["village_name", "القرية"],
      ["resident_name", "العميل"], ["provider_name", "المزوّد"], ["agreed_price", "السعر المتفق"],
      ["final_price", "السعر النهائي"], ["created_at", "تاريخ الإنشاء"],
    ],
  },
  jobs: {
    label: "الشغلانات",
    load: async () => asArray(await rpc(RPCS.jobs, { p_status: "all", p_limit: 1000 }), ["jobs"]),
    cols: [
      ["code", "الكود"], ["order_code", "الطلب"], ["description", "الوصف"], ["status", "الحالة"],
      ["provider_name", "المزوّد"], ["resident_name", "العميل"], ["agreed_price", "المتفق"],
      ["final_price", "النهائي"], ["commission", "العمولة"], ["commission_status", "حالة العمولة"],
      ["completed_at", "تاريخ الإكمال"],
    ],
  },
  providers: {
    label: "المزوّدون",
    load: async () => asArray(await rpc(RPCS.providers, { p_status: "all" }), ["providers"]),
    cols: [
      ["name", "الاسم"], ["phone", "التليفون"], ["verification_status", "التوثيق"],
      ["is_available", "متاح"], ["rating_avg", "التقييم"], ["jobs_count", "الشغلانات"],
      ["points", "النقاط"], ["created_at", "تاريخ التسجيل"],
    ],
  },
  commissions: {
    label: "العمولات",
    load: async () => asArray(await rpc(RPCS.commissions, { p_status: "all", p_limit: 1000 }), ["commissions"]),
    cols: [
      ["job_code", "الشغلانة"], ["provider_name", "المزوّد"], ["amount", "العمولة"],
      ["status", "الحالة"], ["collected_at", "تاريخ التحصيل"], ["created_at", "تاريخ الاستحقاق"],
    ],
  },
  collections: {
    label: "سندات التحصيل",
    load: async () => asArray(await rpc(RPCS.collections, { p_status: "all", p_limit: 1000 }), ["collections"]),
    cols: [
      ["provider_name", "المزوّد"], ["amount", "المبلغ"], ["method", "الطريقة"],
      ["reference", "المرجع"], ["status", "الحالة"], ["created_at", "التاريخ"],
    ],
  },
};

/* كل عمود: قائمة أسماء بديلة بالترتيب + العنوان العربي.
   svc_admin_reports بيرجع: by_category[{category,orders,gmv}]،
   top_providers[{name,completed,rating,points}]، orders_by_month[{month,orders}] */
const REPORT_TABLES = [
  { key: "by_category", title: "الطلبات حسب القسم", cols: [
    [["category", "name_ar", "name"], "القسم"],
    [["orders", "orders_count"], "عدد الطلبات"],
    [["gmv"], "قيمة الأعمال"],
    [["commission", "commission_total"], "العمولات"],
  ] },
  { key: "top_providers", title: "أكتر المزوّدين شغلًا", cols: [
    [["name"], "المزوّد"],
    [["completed", "jobs_count"], "شغلانات مكتملة"],
    [["rating", "rating_avg"], "التقييم"],
    [["points"], "النقاط"],
    [["gmv"], "قيمة الأعمال"],
  ] },
  { key: "orders_by_month", title: "الطلبات شهريًا", cols: [
    [["month"], "الشهر"],
    [["orders", "orders_count"], "طلبات"],
    [["completed_count", "completed"], "مكتملة"],
    [["gmv"], "القيمة"],
  ] },
];

export default {
  title: "التقارير",
  subtitle: "أرقام المنصة، وتصديرها لـ Excel.",
  async render() {
    const wrap = h("div", { class: "stack" });

    /* ---------- المؤشرات ---------- */
    let fin = {}, rep = {};
    const [finRes, repRes] = await Promise.allSettled([
      rpc(RPCS.financeSummary, {}),
      rpc(RPCS.reports, {}),
    ]);
    if (finRes.status === "fulfilled") fin = finRes.value || {};
    if (repRes.status === "fulfilled") rep = repRes.value || {};
    /* فشل الصلاحية مش صفر: لو الأرقام المالية مش مسموح بيها، بنقولها صريح */
    const financeDenied = finRes.status === "rejected";

    /* أسماء الحقول الحقيقية من svc_admin_finance_summary، وبديل لكل واحد */
    const pick = (...keys) => { for (const k of keys) if (fin[k] !== undefined && fin[k] !== null) return fin[k]; return undefined; };

    if (financeDenied) {
      wrap.append(permissionState("finance.read", {
        title: "الأرقام المالية مقفولة عليك",
        text: "المؤشرات المالية في التقرير ده جاية من ملخص المالية، والحساب اللي داخل مش معاه finance.read. مش معناها إن الأرقام صفر.",
      }));
    } else {
    wrap.append(h("div", { class: "kpis" },
      kpiCard({ label: "قيمة الأعمال", value: money(pick("gmv", "total_gmv"), { suffix: false }), icon: "trend", tone: "blue", foot: "إجمالي المتفق عليه" }),
      kpiCard({ label: "العمولات المستحقة", value: money(pick("commission_pending", "commission_due", "due"), { suffix: false }), icon: "wallet", tone: "amber", foot: "لسه متحصّلتش" }),
      kpiCard({ label: "المحصّل", value: money(pick("commission_collected", "collected"), { suffix: false }), icon: "check", tone: "green", foot: "عمولات اتخصّلت" }),
      kpiCard({ label: "مستحقات المزوّدين", value: money(pick("payouts_pending_amount", "payouts_due", "provider_payable"), { suffix: false }), icon: "users", tone: "purple", foot: pick("payouts_pending_amount") === undefined ? "مستنية حقل payouts_pending_amount من الباك اند" : "لسه متحوّلتش" }),
      kpiCard({ label: "مدفوع للمزوّدين", value: money(pick("payouts_paid_amount", "payouts_paid"), { suffix: false }), icon: "check", tone: "green", foot: "تسويات اتحوّلت" }),
    ));

    }

    /* ---------- جداول التقارير ---------- */
    for (const t of REPORT_TABLES) {
      const rows = asArray(rep[t.key] || [], [t.key]);
      if (!rows.length) continue;
      const use = t.cols
        .map(([alts, label]) => [alts.find((k) => rows.some((r) => r[k] !== undefined && r[k] !== null)), label])
        .filter(([k]) => k);
      if (!use.length) {
        Object.keys(rows[0]).slice(0, 5).forEach((k) => use.push([k, k.replace(/_/g, " ")]));
      }
      wrap.append(sectionCard({
        title: t.title,
        subtitle: `${num(rows.length)} صف`,
        actions: h("button", {
          class: "btn btn--ghost btn--sm",
          onclick: () => {
            downloadCsv(`${t.key}-${new Date().toISOString().slice(0, 10)}.csv`,
              toCsv(rows, use.map(([key, label]) => ({ key, label }))));
            toast("اتصدّر", "ok");
          },
        }, "تصدير"),
        body: h("div", { class: "tableWrap" }, h("table", { class: "table" },
          h("thead", {}, h("tr", {}, ...use.map(([, label]) => h("th", {}, label)))),
          h("tbody", {}, ...rows.slice(0, 60).map((r) => h("tr", {}, ...use.map(([key, label]) => h("td", {
            class: typeof r[key] === "number" ? "num" : "",
          }, fmtCell(r[key], label))))))
        )),
      }));
    }

    /* ---------- التصدير ---------- */
    const fromEl = input({ type: "date" });
    const toEl = input({ type: "date" });
    const what = selectEl(Object.entries(EXPORTS).map(([k, v]) => ({ value: k, label: v.label })));

    const exportBtn = h("button", {
      class: "btn btn--primary",
      onclick: async () => {
        exportBtn.disabled = true;
        const old = exportBtn.textContent;
        exportBtn.textContent = "بنجهّز الملف…";
        try {
          const def = EXPORTS[what.value];
          let rows = await def.load();
          const dateKey = (r) => r.created_at || r.issued_at || r.completed_at;
          if (fromEl.value) rows = rows.filter((r) => dateKey(r) && new Date(dateKey(r)) >= new Date(fromEl.value));
          if (toEl.value) rows = rows.filter((r) => dateKey(r) && new Date(dateKey(r)) <= new Date(toEl.value + "T23:59:59"));
          if (!rows.length) { toast("مفيش بيانات في الفلتر ده.", "error"); return; }
          const cols = def.cols.map(([key, label]) => ({ key, label }));
          downloadCsv(`${what.value}-${new Date().toISOString().slice(0, 10)}.csv`, toCsv(rows, cols));
          toast(`تم تصدير ${num(rows.length)} صف`, "ok");
        } catch (e) {
          toast(e.message, "error", 6000);
        } finally {
          exportBtn.disabled = false;
          exportBtn.textContent = old;
        }
      },
    }, "تصدير CSV");

    wrap.append(sectionCard({
      title: "تصدير تقرير",
      subtitle: "الملف بينزل بترميز UTF-8 يفتح في Excel بالعربي صح",
      body: h("div", { class: "card__body" },
        h("div", { class: "grid grid--4" },
          h("div", {}, h("div", { class: "field__label" }, "التقرير"), what),
          h("div", {}, h("div", { class: "field__label" }, "من تاريخ"), fromEl),
          h("div", {}, h("div", { class: "field__label" }, "إلى تاريخ"), toEl),
          h("div", { style: { display: "flex", alignItems: "flex-end" } }, exportBtn)))
    }));

    if (!Object.keys(rep).length && !Object.keys(fin).length) {
      wrap.append(sectionCard({
        title: "ملخص المنصة",
        body: h("div", { class: "card__body" }, emptyState({
          icon: "chart", title: "مفيش ملخص جاهز",
          text: "دوال التقارير لسه مش راجعة ببيانات. التصدير شغال عادي.",
        })),
      }));
    }

    return wrap;
  },
};

function fmtCell(v, label) {
  if (v === null || v === undefined || v === "") return "—";
  if (typeof v === "number") {
    if (/عمولة|قيمة|مبلغ|سعر|المتفق|النهائي|gmv/i.test(label)) return money(v);
    if (/تقييم/.test(label)) return num(v, { decimals: 1 });
    return num(v);
  }
  if (/^\d{4}-\d{2}-\d{2}T/.test(String(v))) return date(v, { withTime: /created|completed/.test(label) });
  if (/^\d{4}-\d{2}(-\d{2})?$/.test(String(v)) && /الشهر/.test(label)) {
    const [y, m] = String(v).split("-");
    return new Intl.DateTimeFormat("ar-EG", { month: "long", year: "numeric" }).format(new Date(Number(y), Number(m) - 1, 1));
  }
  return String(v);
}
