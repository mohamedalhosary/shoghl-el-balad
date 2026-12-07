/* لوحة التحكم — أرقام حقيقية من قاعدة البيانات */
import { RPCS } from "../config.js";
import { rpc, rpcAny } from "../lib/api.js";
import { h, icon, areaChart, barList, donut, emptyState, errorState, denialOf, input, field, clear } from "../lib/ui.js";
import { kpiCard, sectionCard, permissionState, permissionBody } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { num, money, pct, date, actionLabel, entityLabel } from "../lib/format.js";

const COLORS = ["#E2603A", "#2F6BE0", "#1B9A66", "#B8791A", "#7A5AF8", "#D5443F"];

export default {
  title: "لوحة التحكم",
  subtitle: "حركة المنصة النهاردة، على نظرة واحدة.",
  async render({ navigate }) {
    let d = {}, fin = {}, jobs = [], auditRows = [], orders = [], errTotal = NaN, errHour = NaN, errPrev = NaN;
    /* كل مصدر لوحده: فشل الملخص المالي أو سجل التدقيق مش بيسقّط الصفحة،
       ومش بيتحوّل لـ{} أو [] — بنحتفظ بالخطأ نفسه عشان نقوله صريح. */
    const [dashR, finR, jobsR, auditR, ordR, errR] = await Promise.allSettled([
      rpc(RPCS.dashboard, {}),
      rpc(RPCS.financeSummary, {}),
      rpc(RPCS.jobs, { p_status: "all", p_limit: 500 }),
      rpc(RPCS.audit, { p_limit: 200 }),
      rpc(RPCS.orders, { p_status: "all", p_limit: 500 }),
      rpcAny([RPCS.errorsSummary], {}),
    ]);
    if (dashR.status === "rejected") return errorState(dashR.reason, () => location.reload());
    d = dashR.value || {};
    const finError = finR.status === "rejected" ? finR.reason : null;
    const finDenial = finError ? denialOf(finError) : null;
    if (finR.status === "fulfilled") fin = finR.value || {};
    const auditDenial = auditR.status === "rejected" ? denialOf(auditR.reason) : null;
    if (auditR.status === "fulfilled") auditRows = asArray(auditR.value, ["audit"]);
    if (jobsR.status === "fulfilled") jobs = asArray(jobsR.value, ["jobs"]);
    if (ordR.status === "fulfilled") orders = asArray(ordR.value, ["orders"]);
    const errRes = errR.status === "fulfilled" ? errR.value : { ok: false };
    /* فرق بين مصدر مش موجود (404) ونداء فشل (شبكة/٥٠٠) — الرسالة بتختلف */
    const errCallFailed = errR.status === "rejected";
    if (errRes && errRes.ok) {
      const es = Array.isArray(errRes.data) ? (errRes.data[0] || {}) : (errRes.data || {});
      /* svc_admin_errors_summary بيرجع: last_hour, last_24h, repeated[], trend_pct */
      errTotal = Number(es.last_24h ?? es.last_24h_count ?? es.total ?? es.count ?? NaN);
      errHour = Number(es.last_hour ?? NaN);
      errPrev = Number(es.prev_24h_count ?? es.prev_24h ?? NaN);
    }

    const ACTIVE = ["agreed", "in_progress", "provider_done"];
    const jobsActive = jobs.filter((j) => ACTIVE.includes(j.status)).length;
    const jobsCancelled = jobs.filter((j) => j.status === "cancelled").length;
    const jobsDisputed = jobs.filter((j) => j.status === "disputed" || j.commission_status === "disputed").length;

    const wrap = h("div", { class: "stack" });

    /* كارت فشل قسم: رفض صلاحية → كارت صلاحية، أي فشل تاني → خطأ مع «جرّب تاني» */
    const sectionFail = (err, perm, title) => {
      const dn = denialOf(err);
      if (dn) return permissionState(dn.permission || perm, { title });
      return sectionCard({ title, body: h("div", { class: "card__body" }, errorState(err, () => location.reload())) });
    };

    /* ---- مؤشرات ---- */
    wrap.append(h("div", { class: "kpis kpis--4" },
      kpiCard({ label: "المستخدمين", value: num(d.users), icon: "users", tone: "blue", foot: `${num(d.residents)} عميل · ${num(d.providers)} مزوّد` }),
      kpiCard({ label: "الطلبات", value: num(d.orders), icon: "inbox", tone: "purple", foot: `${num(d.orders_open)} مفتوح دلوقتي` }),
      kpiCard({ label: "الشغلانات", value: num(d.jobs), icon: "check", tone: "", foot: `${num(d.jobs_completed)} مكتملة · ${num(jobsCancelled)} ملغية` }),
      kpiCard({ label: "معدل الإتمام", value: pct(d.completion_rate || 0), icon: "trend", tone: "green", foot: "من إجمالي الشغلانات" }),
      kpiCard({ label: "حجم التعاملات", value: money(d.gmv, { suffix: false }), icon: "trend", tone: "amber", foot: "قيمة الشغلانات" }),
      kpiCard({ label: "العمولات المستحقة", value: money(d.commission_accrued, { suffix: false }), icon: "wallet", tone: "", foot: `${money(d.commission_pending, { suffix: false })} لسه معلّقة` }),
      kpiCard({ label: "العمولات المحصّلة", value: money(d.commission_collected, { suffix: false }), icon: "wallet", tone: "green", foot: `نسبة العمولة ${pct((d.commission_rate || 0) * 100, { decimals: 0 })}` }),
      kpiCard({ label: "شكاوى مفتوحة", value: num(d.disputes_open), icon: "alert", tone: d.disputes_open ? "" : "green", foot: `${num(d.reports_open)} بلاغ مفتوح` }),
    ));

    wrap.append(h("div", { class: "kpis" },
      kpiCard({ label: "طلبات توثيق معلّقة", value: num(d.providers_pending), icon: "doc", tone: d.providers_pending ? "amber" : "green", foot: "مزوّدين بانتظار الاعتماد" }),
      kpiCard({ label: "شغلانات جارية", value: num(jobsActive), icon: "clock", tone: "blue", foot: "متفق عليها أو جاري تنفيذها" }),
      kpiCard({ label: "شغلانات عليها شكوى", value: num(jobsDisputed), icon: "alert", tone: jobsDisputed ? "" : "green", foot: `${num(d.disputes_open)} شكوى مفتوحة` }),
      kpiCard({
        label: "أخطاء التطبيق",
        value: Number.isFinite(errTotal) ? num(errTotal) : "—",
        icon: "alert",
        tone: Number.isFinite(errTotal) && errTotal > 0 ? "red" : "green",
        foot: Number.isFinite(errTotal)
          ? `آخر ٢٤ ساعة · ${num(errHour)} آخر ساعة · ${num(errPrev)} قبلها`
          : (errCallFailed ? "مش قادرين نحمّل مؤشر الأخطاء. حدّث الصفحة." : "مصدر الأخطاء نفسه مش متاح دلوقتي."),
        onclick: () => navigate("errors"),
      }),
    ));

    /* ---- تنبيهات ---- */
    const alerts = [];
    if (d.collections_pending) alerts.push({ text: `${num(d.collections_pending)} تحصيل بانتظار المراجعة`, route: "finance", tone: "warn" });
    if (d.refunds_pending) alerts.push({ text: `${num(d.refunds_pending)} طلب استرداد محتاج قرار`, route: "finance", tone: "err" });
    if (d.disputes_open) alerts.push({ text: `${num(d.disputes_open)} شكوى محتاجة قرار`, route: "finance", tone: "err" });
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

    if (finError) {
      wrap.append(sectionFail(finError, "finance.read", "الأرقام المالية مقفولة عليك"));
    } else {
    wrap.append(h("div", { class: "grid grid--main" },
      sectionCard({
        title: "حجم التعاملات",
        subtitle: series ? "شهر بشهر" : "لسه مفيش بيانات في الفترة دي · وسّع الفترة أو غيّر الفلتر. كفاية",
        body: h("div", { class: "card__body" },
          series
            ? areaChart(series.values, { labels: series.labels, color: "#E2603A", valueFmt: (v) => money(v) })
            : emptyState({ icon: "chart", title: "مفيش حركة مسجّلة", text: "أول ما تبدأ الشغلانات تتقفل هتظهر هنا." })),
      }),
      sectionCard({
        title: "طرق التحصيل",
        body: h("div", { class: "card__body" },
          methodSegs.length ? donut(methodSegs) : emptyState({ icon: "wallet", title: "مفيش تحصيلات مسجّلة · أول ما مزوّد يسجّل تحصيل هتلاقيه هنا." })),
      })
    ));
    }

    /* ---- مناطق + مالية ---- */
    const areas = asArray(d.top_areas).slice(0, 6);
    const areasCard = sectionCard({
      title: "أكثر المناطق نشاطًا",
      subtitle: "حسب عدد الطلبات",
      body: h("div", { class: "card__body" },
        areas.length ? barList(areas.map((a) => ({ label: a.name || "—", value: Number(a.orders || 0) }))) : emptyState({ icon: "pin", title: "مفيش بيانات" })),
    });

    /* كل الأرقام اللي تحت دي من ملخص المالية — بتختفي كوحدة واحدة لو الصلاحية ناقصة */
    const moneyCard = sectionCard({
      title: "الملخص المالي",
      body: h("div", { class: "card__body" },
        h("div", { class: "kv" }, h("span", {}, "إجمالي العمولات"), h("b", {}, money(fin.commission_total))),
        h("div", { class: "kv" }, h("span", {}, "محصّلة"), h("b", {}, money(fin.commission_collected))),
        h("div", { class: "kv" }, h("span", {}, "معلّقة"), h("b", {}, money(fin.commission_pending))),
        h("div", { class: "kv" }, h("span", {}, "اتحوّل للمزوّدين"), h("b", {}, money(fin.payouts_paid))),
        h("div", { class: "kv" }, h("span", {}, "استردادات مدفوعة"), h("b", {}, money(fin.refunds_paid))),
        h("div", { class: "kv" }, h("span", {}, "تحصيلات بانتظار المراجعة"), h("b", {}, `${num(fin.collections_pending_count)} · ${money(fin.collections_pending_amount)}`)),
        h("div", { class: "kv" }, h("span", {}, "نسبة العمولة الحالية"), h("b", {}, pct((fin.commission_rate_now || d.commission_rate || 0) * 100, { decimals: 0 }))),
        h("div", { class: "kv" }, h("span", {}, "عمولات معفاة"), h("b", {}, money(fin.commission_waived)))
      ),
    });

    /* أرقام تشغيل مش مالية — من لوحة التحكم نفسها، بتفضل ظاهرة */
    const todayCard = sectionCard({
      title: "أرقام النهاردة",
      body: h("div", { class: "card__body" },
        h("div", { class: "kv" }, h("span", {}, "طلبات مفتوحة"), h("b", {}, num(d.orders_open))),
        h("div", { class: "kv" }, h("span", {}, "شغلانات مكتملة"), h("b", {}, num(d.jobs_completed))),
        h("div", { class: "kv" }, h("span", {}, "مزوّدين معتمدين"), h("b", {}, num(d.providers))),
        h("div", { class: "kv" }, h("span", {}, "معدل الإتمام"), h("b", {}, pct(d.completion_rate || 0)))
      ),
    });

    wrap.append(h("div", { class: "grid grid--3" },
      areasCard,
      ...(finError ? [] : [moneyCard]),
      todayCard
    ));

    /* ---- فلتر الفترة ---- */
    const RANGES = [
      { key: "today", label: "النهاردة" },
      { key: "7", label: "٧ أيام" },
      { key: "30", label: "٣٠ يوم" },
      { key: "custom", label: "مخصص" },
    ];
    let rangeKey = "30";
    const fromEl = input({ type: "date", class: "input", style: { maxWidth: "170px" } });
    const toEl = input({ type: "date", class: "input", style: { maxWidth: "170px" } });
    const customWrap = h("div", { class: "row", style: { display: "none", gap: "10px" } },
      field("من تاريخ", fromEl), field("إلى تاريخ", toEl));
    const periodBox = h("div", { class: "stack" });

    const rangeBounds = () => {
      const now = new Date();
      if (rangeKey === "today") return { from: new Date(now.getFullYear(), now.getMonth(), now.getDate()), to: now };
      if (rangeKey === "7") return { from: new Date(now.getTime() - 7 * 864e5), to: now };
      if (rangeKey === "30") return { from: new Date(now.getTime() - 30 * 864e5), to: now };
      const f = fromEl.value ? new Date(fromEl.value + "T00:00:00") : null;
      const t = toEl.value ? new Date(toEl.value + "T23:59:59") : null;
      return { from: f, to: t };
    };
    const inRange = (v, b) => {
      if (!b.from && !b.to) return true;
      const t = v ? new Date(v).getTime() : NaN;
      if (isNaN(t)) return false;
      if (b.from && t < b.from.getTime()) return false;
      if (b.to && t > b.to.getTime()) return false;
      return true;
    };
    const rangeText = (b) => {
      if (!b.from && !b.to) return "اختار التاريخ الأول عشان الفلتر يشتغل.";
      const f = b.from ? new Intl.DateTimeFormat("ar-EG", { day: "numeric", month: "long", year: "numeric" }).format(b.from) : "البداية";
      const t = b.to ? new Intl.DateTimeFormat("ar-EG", { day: "numeric", month: "long", year: "numeric" }).format(b.to) : "النهاردة";
      return `من ${f} لحد ${t}`;
    };
    const KEY_AR = {
      gmv: "حجم التعاملات", orders: "الطلبات", jobs: "الشغلانات", jobs_completed: "شغلانات مكتملة",
      commission_accrued: "عمولات مستحقة", commission_collected: "عمولات محصّلة", commission_pending: "عمولات معلّقة",
      completion_rate: "معدل الإتمام", users: "المستخدمين", residents: "عملاء", providers: "مزوّدين",
      disputes_open: "شكاوى", reports_open: "بلاغات", collections_pending: "تحصيلات", refunds_pending: "استردادات",
      posts_pending: "منشورات", listings_pending: "فرص عمل", providers_pending: "توثيق", orders_open: "طلبات مفتوحة",
      commission_rate: "نسبة العمولة",
    };
    let rangeDash = null, rangeJobs = null, rangeAudit = null, rangeOrders = null, rangeServer = false;

    async function fetchRange(b) {
      rangeDash = rangeJobs = rangeAudit = rangeOrders = null;
      rangeServer = false;
      if (!b.from && !b.to) return;
      const p = { p_from: b.from ? b.from.toISOString() : null, p_to: b.to ? b.to.toISOString() : null };
      const [dashRes, jobsRes, auditRes, ordRes] = await Promise.all([
        rpcAny([RPCS.dashboard], p),
        rpcAny([RPCS.jobs], { ...p, p_status: "all", p_limit: 500 }),
        rpcAny([RPCS.audit], { ...p, p_limit: 200 }),
        rpcAny([RPCS.ordersRange], { ...p, p_limit: 500 }),
      ]);
      if (dashRes.ok) {
        rangeDash = Array.isArray(dashRes.data) ? (dashRes.data[0] || {}) : (dashRes.data || {});
        rangeServer = true;
      }
      if (jobsRes.ok) rangeJobs = asArray(jobsRes.data, ["jobs"]);
      if (auditRes.ok) rangeAudit = asArray(auditRes.data, ["audit"]);
      if (ordRes.ok) rangeOrders = asArray(ordRes.data, ["orders"]);
    }

    const renderPeriod = async () => {
      const b = rangeBounds();
      clear(periodBox);
      periodBox.append(h("div", { class: "small muted" }, rangeText(b)), h("div", { class: "small muted" }, "بنحدّث الأرقام…"));
      await fetchRange(b);
      clear(periodBox);

      const filteredKeys = Array.isArray(rangeDash?.filtered_keys) ? rangeDash.filtered_keys : [];
      const jobList = rangeJobs || jobs;
      const ordCount = rangeOrders ? rangeOrders.length : orders.filter((o) => inRange(o.created_at, b)).length;
      const jobIn = rangeJobs ? rangeJobs.length : jobs.filter((j) => inRange(j.created_at, b)).length;
      const doneList = rangeJobs ? rangeJobs.filter((j) => j.completed_at) : jobs.filter((j) => inRange(j.completed_at, b));
      const commIn = doneList.reduce((sum, j) => sum + Number(j.commission || 0), 0);
      const auditIn = rangeAudit || auditRows.filter((a) => inRange(a.created_at || a.meta?.at, b));

      const cards = [];
      if (filteredKeys.length) {
        cards.push(
          kpiCard({ label: "حجم التعاملات", value: money(rangeDash.gmv, { suffix: false }), icon: "trend", tone: "amber", foot: "مفلتر على الفترة" }),
          kpiCard({ label: "الطلبات", value: num(rangeDash.orders), icon: "inbox", tone: "blue", foot: "مفلتر على الفترة" }),
          kpiCard({ label: "الشغلانات", value: num(rangeDash.jobs), icon: "check", tone: "purple", foot: `${num(rangeDash.jobs_completed)} مكتملة` }),
          kpiCard({ label: "عمولات الفترة", value: money(rangeDash.commission_accrued, { suffix: false }), icon: "wallet", tone: "amber", foot: "من السيرفر" }),
        );
      } else {
        cards.push(
          kpiCard({ label: "طلبات اتعملت", value: num(ordCount), icon: "inbox", tone: "blue", foot: "خلال الفترة" }),
          kpiCard({ label: "شغلانات اتعملت", value: num(jobIn), icon: "check", tone: "purple", foot: "خلال الفترة" }),
          kpiCard({ label: "شغلانات اكتملت", value: num(doneList.length), icon: "trend", tone: "green", foot: "خلال الفترة" }),
          kpiCard({ label: "عمولات الفترة", value: money(commIn, { suffix: false }), icon: "wallet", tone: "amber", foot: "من الشغلانات المكتملة" }),
        );
      }

      const note = filteredKeys.length
        ? `الأرقام دي من السيرفر ومفلترة على الفترة: ${filteredKeys.map((k) => KEY_AR[k] || "مؤشر مش معروف").join(" · ")}`
        : (rangeServer
          ? "السيرفر رجّع الفترة من غير مؤشرات مفلترة — الأرقام محسوبة من أحدث السجلات."
          : "فلتر الفترة لسه مش متاح. الأرقام محسوبة من أحدث ٥٠٠ سجل.");

      periodBox.append(
        h("div", { class: "kpis" }, ...cards),
        h("div", { class: "small muted" }, note),
        auditIn.length ? h("div", { class: "tableWrap" },
          h("table", { class: "table" },
            h("thead", {}, h("tr", {}, h("th", {}, "الوقت"), h("th", {}, "الموظف"), h("th", {}, "الإجراء"), h("th", {}, "الكيان"))),
            h("tbody", {}, ...auditIn.map((a) => h("tr", {},
              h("td", { class: "small muted" }, date(a.created_at || a.meta?.at, { withTime: true })),
              h("td", {}, a.actor_name || "النظام"),
              h("td", {}, h("b", {}, actionLabel(a.action))),
              h("td", { class: "small muted" }, entityLabel(a.entity)))))))
          : auditDenial
            ? permissionBody(auditDenial.permission || "audit.read", { text: "سجل النشاط مش بيتحمّل للحساب ده — مش إن مفيش نشاط في الفترة." })
            : h("div", {}),
      );
    };
    const seg = h("div", { class: "seg" }, ...RANGES.map((r) => h("button", {
      class: r.key === rangeKey ? "is-active" : "",
      onclick: (e) => {
        rangeKey = r.key;
        [...seg.children].forEach((b2) => b2.classList.remove("is-active"));
        e.currentTarget.classList.add("is-active");
        customWrap.style.display = r.key === "custom" ? "flex" : "none";
        renderPeriod();
      },
    }, r.label)));
    fromEl.addEventListener("change", renderPeriod);
    toEl.addEventListener("change", renderPeriod);
    wrap.append(sectionCard({
      title: "حركة الفترة",
      subtitle: "محسوبة من أحدث ٥٠٠ طلب وشغلانة مسجّلة",
      body: h("div", { class: "card__body" },
        h("div", { class: "stack" },
          h("div", { class: "row", style: { flexWrap: "wrap", gap: "10px" } }, seg, customWrap),
          periodBox,
          h("div", { class: "small muted" }, "المؤشرات اللي فوق إجمالي كل الفترات من قاعدة البيانات؛ الفلتر ده بيخص الحركة وسجل النشاط."))),
    }));
    renderPeriod();

    return wrap;
  },
};
