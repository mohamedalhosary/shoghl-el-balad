/* لوحة التحكم — أرقام حقيقية من قاعدة البيانات */
import { RPCS } from "../config.js";
import { rpc } from "../lib/api.js";
import { h, icon, areaChart, barList, donut, emptyState, errorState } from "../lib/ui.js";
import { kpiCard, sectionCard } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { num, money, pct, date, actionLabel, entityLabel } from "../lib/format.js";

const COLORS = ["#E2603A", "#2F6BE0", "#1B9A66", "#B8791A", "#7A5AF8", "#D5443F"];

export default {
  title: "لوحة التحكم",
  subtitle: "نظرة سريعة على حركة المنصة",
  async render({ navigate }) {
    let d = {}, fin = {}, jobs = [], auditRows = [];
    try {
      const [dash, summary, jobRows, audit] = await Promise.all([
        rpc(RPCS.dashboard, {}),
        rpc(RPCS.financeSummary, {}).catch(() => ({})),
        rpc(RPCS.jobs, { p_status: "all", p_limit: 500 }).catch(() => []),
        rpc(RPCS.audit, { p_limit: 8 }).catch(() => []),
      ]);
      d = dash || {};
      fin = summary || {};
      jobs = asArray(jobRows, ["jobs"]);
      auditRows = asArray(audit, ["audit"]);
    } catch (e) {
      return errorState(e, () => location.reload());
    }

    const ACTIVE = ["agreed", "in_progress", "provider_done"];
    const jobsActive = jobs.filter((j) => ACTIVE.includes(j.status)).length;
    const jobsCancelled = jobs.filter((j) => j.status === "cancelled").length;
    const jobsDisputed = jobs.filter((j) => j.status === "disputed" || j.commission_status === "disputed").length;

    const wrap = h("div", { class: "stack" });

    /* ---- مؤشرات ---- */
    wrap.append(h("div", { class: "kpis" },
      kpiCard({ label: "المستخدمون", value: num(d.users), icon: "users", tone: "blue", foot: `${num(d.residents)} عميل · ${num(d.providers)} مزوّد` }),
      kpiCard({ label: "الطلبات", value: num(d.orders), icon: "inbox", tone: "purple", foot: `${num(d.orders_open)} مفتوح دلوقتي` }),
      kpiCard({ label: "الشغلانات", value: num(d.jobs), icon: "check", tone: "", foot: `${num(d.jobs_completed)} مكتملة` }),
      kpiCard({ label: "معدل الإتمام", value: pct(d.completion_rate || 0), icon: "trend", tone: "green", foot: "من إجمالي الشغلانات" }),
      kpiCard({ label: "حجم التعاملات", value: money(d.gmv, { suffix: false }), icon: "trend", tone: "amber", foot: "قيمة الشغلانات" }),
      kpiCard({ label: "العمولات المستحقة", value: money(d.commission_accrued, { suffix: false }), icon: "wallet", tone: "", foot: `${money(d.commission_pending, { suffix: false })} لسه معلّقة` }),
      kpiCard({ label: "العمولات المحصّلة", value: money(d.commission_collected, { suffix: false }), icon: "wallet", tone: "green", foot: `نسبة العمولة ${pct((d.commission_rate || 0) * 100, { decimals: 0 })}` }),
      kpiCard({ label: "نزاعات مفتوحة", value: num(d.disputes_open), icon: "alert", tone: d.disputes_open ? "" : "green", foot: `${num(d.reports_open)} بلاغ مفتوح` }),
    ));

    wrap.append(h("div", { class: "kpis" },
      kpiCard({ label: "طلبات توثيق معلّقة", value: num(d.providers_pending), icon: "doc", tone: d.providers_pending ? "amber" : "green", foot: "مزوّدين بانتظار الاعتماد" }),
      kpiCard({ label: "شغلانات جارية", value: num(jobsActive), icon: "clock", tone: "blue", foot: "متفق عليها أو جاري تنفيذها" }),
      kpiCard({ label: "شغلانات ملغية", value: num(jobsCancelled), icon: "close", tone: "", foot: "من إجمالي الشغلانات" }),
      kpiCard({ label: "شغلانات عليها نزاع", value: num(jobsDisputed), icon: "alert", tone: jobsDisputed ? "" : "green", foot: `${num(d.disputes_open)} نزاع مفتوح` }),
    ));

    /* ---- تنبيهات ---- */
    const alerts = [];
    if (d.collections_pending) alerts.push({ text: `${num(d.collections_pending)} تحصيل بانتظار المراجعة`, route: "finance", tone: "warn" });
    if (d.refunds_pending) alerts.push({ text: `${num(d.refunds_pending)} طلب استرداد محتاج قرار`, route: "finance", tone: "err" });
    if (d.disputes_open) alerts.push({ text: `${num(d.disputes_open)} نزاع محتاج قرار`, route: "finance", tone: "err" });
    if (d.providers_pending) alerts.push({ text: `${num(d.providers_pending)} مزوّد بانتظار الاعتماد`, route: "providers", tone: "warn" });
    if (d.posts_pending) alerts.push({ text: `${num(d.posts_pending)} منشور بانتظار المراجعة`, route: "community", tone: "warn" });
    if (d.listings_pending) alerts.push({ text: `${num(d.listings_pending)} فرصة عمل بانتظار المراجعة`, route: "community", tone: "warn" });
    if (d.reports_open) alerts.push({ text: `${num(d.reports_open)} بلاغ محتوى مفتوح`, route: "moderation", tone: "warn" });
    if (d.hide_test_data === false) alerts.push({ text: "البيانات الاختبارية ظاهرة للمستخدمين — اخفيها قبل الإطلاق", route: "settings", tone: "warn" });
    if (alerts.length) {
      wrap.append(h("div", { class: "grid grid--3" },
        ...alerts.map((a) => h("div", {
          class: "card card--pad",
          style: { borderInlineStart: `4px solid ${a.tone === "err" ? "var(--red)" : "var(--amber)"}`, cursor: "pointer" },
          onclick: () => navigate(a.route),
        },
          h("div", { class: "row" },
            h("span", { html: icon("alert", 18), style: { color: a.tone === "err" ? "var(--red)" : "var(--amber)" } }),
            h("span", { style: { fontWeight: 600 } }, a.text))))));
    }

    /* ---- رسوم ---- */
    const monthly = asArray(fin.monthly);
    const series = monthly.length
      ? {
          labels: monthly.map((m) => {
            const [y, mo] = String(m.month).split("-");
            const dt = new Date(Number(y), Number(mo) - 1, 1);
            return new Intl.DateTimeFormat("ar-EG", { month: "short" }).format(dt);
          }),
          values: monthly.map((m) => Number(m.gmv || 0)),
        }
      : null;

    const methods = asArray(fin.by_method);
    const methodSegs = methods.map((m, i) => ({
      label: m.method === "instapay" ? "إنستاباي" : m.method === "vodafone" ? "فودافون كاش" : m.method === "cash" ? "كاش" : m.method || "—",
      value: Number(m.amount || 0),
      color: COLORS[i % COLORS.length],
    }));

    wrap.append(h("div", { class: "grid grid--main" },
      sectionCard({
        title: "حجم التعاملات",
        subtitle: series ? "شهر بشهر" : "لسه مفيش بيانات كفاية",
        body: h("div", { class: "card__body" },
          series
            ? areaChart(series.values, { labels: series.labels, color: "#E2603A", valueFmt: (v) => money(v) })
            : emptyState({ icon: "chart", title: "مفيش حركة مسجّلة", text: "أول ما تبدأ الشغلانات تتقفل هتظهر هنا." })),
      }),
      sectionCard({
        title: "طرق التحصيل",
        body: h("div", { class: "card__body" },
          methodSegs.length ? donut(methodSegs) : emptyState({ icon: "wallet", title: "مفيش تحصيلات مسجّلة" })),
      })
    ));

    /* ---- مناطق + مالية ---- */
    const areas = asArray(d.top_areas).slice(0, 6);
    wrap.append(h("div", { class: "grid grid--3" },
      sectionCard({
        title: "أكثر المناطق نشاطًا",
        subtitle: "حسب عدد الطلبات",
        body: h("div", { class: "card__body" },
          areas.length ? barList(areas.map((a) => ({ label: a.name || "—", value: Number(a.orders || 0) }))) : emptyState({ icon: "pin", title: "مفيش بيانات" })),
      }),
      sectionCard({
        title: "الملخص المالي",
        body: h("div", { class: "card__body" },
          h("div", { class: "kv" }, h("span", {}, "إجمالي العمولات"), h("b", {}, money(fin.commission_total))),
          h("div", { class: "kv" }, h("span", {}, "محصّلة"), h("b", {}, money(fin.commission_collected))),
          h("div", { class: "kv" }, h("span", {}, "معلّقة"), h("b", {}, money(fin.commission_pending))),
          h("div", { class: "kv" }, h("span", {}, "اتحوّل للمزوّدين"), h("b", {}, money(fin.payouts_paid))),
          h("div", { class: "kv" }, h("span", {}, "استردادات مدفوعة"), h("b", {}, money(fin.refunds_paid))),
          h("div", { class: "kv" }, h("span", {}, "تحصيلات بانتظار المراجعة"), h("b", {}, `${num(fin.collections_pending_count)} · ${money(fin.collections_pending_amount)}`))
        ),
      }),
      sectionCard({
        title: "أرقام النهاردة",
        body: h("div", { class: "card__body" },
          h("div", { class: "kv" }, h("span", {}, "نسبة العمولة الحالية"), h("b", {}, pct((fin.commission_rate_now || d.commission_rate || 0) * 100, { decimals: 0 }))),
          h("div", { class: "kv" }, h("span", {}, "عمولات معفاة"), h("b", {}, money(fin.commission_waived))),
          h("div", { class: "kv" }, h("span", {}, "طلبات مفتوحة"), h("b", {}, num(d.orders_open))),
          h("div", { class: "kv" }, h("span", {}, "شغلانات مكتملة"), h("b", {}, num(d.jobs_completed))),
          h("div", { class: "kv" }, h("span", {}, "مزوّدون معتمدون"), h("b", {}, num(d.providers)))
        ),
      })
    ));

    /* ---- آخر النشاط ---- */
    if (auditRows.length) {
      const head = h("tr", {}, h("th", {}, "الوقت"), h("th", {}, "الموظف"), h("th", {}, "الإجراء"), h("th", {}, "الكيان"));
      const trs = auditRows.map((a) => h("tr", {},
        h("td", { class: "small muted" }, date(a.created_at || a.meta?.at, { withTime: true })),
        h("td", {}, a.actor_name || "النظام"),
        h("td", {}, h("b", {}, actionLabel(a.action))),
        h("td", { class: "small muted" }, entityLabel(a.entity))));
      wrap.append(sectionCard({
        title: "آخر النشاط",
        subtitle: "أحدث العمليات الإدارية",
        body: h("div", { class: "tableWrap" },
          h("table", { class: "table" }, h("thead", {}, head), h("tbody", {}, ...trs))),
      }));
    }

    return wrap;
  },
};
