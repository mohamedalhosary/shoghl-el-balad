/* المراجعة والبلاغات */
import { RPCS, TABLES, STATUS, statusOf } from "../config.js";
import { rpc, select } from "../lib/api.js";
import { h, pill, emptyState, toast, modal, textarea, field, selectEl, errorState } from "../lib/ui.js";
import { sectionCard, kpiCard } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { date, num } from "../lib/format.js";
import { can } from "../lib/me.js";
import { permissionState } from "../lib/parts.js";
import { denialOf } from "../lib/ui.js";

const REPORT_STATUS = {
  open: { label: "مفتوح", tone: "amber" },
  reviewing: { label: "بانتظار المراجعة", tone: "blue" },
  resolved: { label: "اتحلّ", tone: "green" },
  dismissed: { label: "مرفوض", tone: "gray" },
  escalated: { label: "مُصعَّد", tone: "purple" },
};

/* تعريب أكواد البلاغات وأنواع الهدف — الباك اند بيرجع أكواد إنجليزي */
const REASON_AR = {
  wrong_info: "معلومة غلط",
  wrong_price: "سعر غلط",
  wrong_phone: "رقم تليفون غلط",
  wrong_address: "عنوان غلط",
  wrong_service: "خدمة غلط",
  fake: "حساب وهمي",
  scam: "نصب",
  spam: "سبام",
  abuse: "إساءة",
  offensive: "محتوى مسيء",
  inappropriate: "محتوى غير لائق",
  harassment: "تحرّش",
  duplicate: "مكرر",
  no_show: "ماجاش",
  late: "اتأخر",
  quality: "جودة الشغل",
  other: "سبب تاني",
};
const TARGET_AR = {
  provider: "مزوّد",
  user: "مستخدم",
  resident: "عميل",
  post: "منشور",
  local_post: "منشور",
  listing: "فرصة عمل",
  job: "شغلانة",
  job_listing: "فرصة عمل",
  order: "طلب",
  review: "تقييم",
  service: "خدمة",
  comment: "تعليق",
};
const reasonAr = (c) => (c ? REASON_AR[c] || String(c) : "—");
const targetAr = (t) => (t ? TARGET_AR[t] || String(t) : "—");

export default {
  title: "المراجعة والبلاغات",
  subtitle: "بلاغات المحتوى والشكاوى والتقييمات",
  async render() {
    if (!can("moderation.reports") && !can("moderation.content")) {
      return permissionState(["moderation.reports", "moderation.content"], { title: "المراجعة والبلاغات مقفولة عليك" });
    }
    const wrap = h("div", { class: "stack" });
    const kpiBox = h("div", { class: "kpis" });
    let reports = [];
    let reviews = [];
    let disputes = [];

    /* تلات مصادر مستقلة: فشل واحد مش بيحوّل التانيين لأصفار،
       ورفض الصلاحية بيطلع كارت صلاحية مش «مفيش بلاغات». */
    const [repR, revR, disR] = await Promise.allSettled([
      rpc(RPCS.reportsList, { p_status: "all", p_limit: 200 }),
      select(TABLES.reviews, { columns: "*", order: "created_at.desc", limit: 100 }),
      rpc(RPCS.disputes, { p_status: "open" }),
    ]);
    const denied = [repR, revR, disR]
      .filter((r) => r.status === "rejected")
      .map((r) => denialOf(r.reason))
      .filter(Boolean);
    if (denied.length) {
      return permissionState(denied.map((d) => d.permission).filter(Boolean), { title: "المراجعة والبلاغات مقفولة عليك" });
    }
    const hardError = [repR, revR, disR].find((r) => r.status === "rejected");
    if (hardError) return errorState(hardError.reason, () => location.reload());
    reports = asArray(repR.value, ["reports"]);
    reviews = (revR.value && revR.value.rows) || [];
    disputes = asArray(disR.value, ["disputes"]);

    const openReports = reports.filter((r) => r.status === "open" || r.status === "reviewing").length;

    kpiBox.append(
      kpiCard({ label: "بلاغات مفتوحة", value: num(openReports), icon: "shield", tone: openReports ? "" : "green", foot: `${num(reports.length)} بلاغ إجمالًا` }),
      kpiCard({ label: "شكاوى مفتوحة", value: num(disputes.length), icon: "alert", tone: disputes.length ? "" : "green", foot: "القرار من صفحة المالية" }),
      kpiCard({ label: "تقييمات", value: num(reviews.length), icon: "star", tone: "amber", foot: "آخر 100 تقييم" }),
    );
    wrap.append(kpiBox);

    /* ---------- بلاغات ---------- */
    function resolveReport(r, status) {
      const note = textarea({ placeholder: "الإجراء اللي اتاخد وسببه (إلزامي)…", rows: 3 });
      const m = modal({
        title: "معالجة بلاغ",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { class: "kv" }, h("span", {}, "الهدف"), h("b", {}, targetAr(r.target_type))),
            h("div", { class: "kv" }, h("span", {}, "السبب"), h("b", {}, reasonAr(r.reason_code))),
            h("div", { class: "kv" }, h("span", {}, "المُبلّغ"), h("b", {}, r.reporter_name || "—")),
            h("div", { class: "kv" }, h("span", {}, "تليفون المُبلّغ"), h("b", { dir: "ltr" }, r.reporter_phone || "—")),
            h("div", { class: "kv" }, h("span", {}, "المحتوى"), h("b", { dir: "ltr" }, r.target_type ? `${r.target_type} · ${String(r.target_id || "").slice(0, 8)}` : "—")),
            r.handled_at ? h("div", { class: "kv" }, h("span", {}, "اتعالج"), h("b", {}, date(r.handled_at, { withTime: true }))) : null,
            r.action_note ? h("div", { class: "kv" }, h("span", {}, "الإجراء السابق"), h("b", {}, r.action_note)) : null,
            h("p", { class: "small muted", style: { marginTop: "8px" } }, r.body || "")),
          field("الإجراء", note, "الملاحظة بتتحفظ في سجل البلاغ.")),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            if (note.value.trim().length < 5) { toast("اكتب السبب أو الإجراء الأول.", "error"); return; }
            try {
              await rpc(RPCS.reportResolve, { p_id: r.id, p_status: status, p_note: note.value.trim() });
              toast("البلاغ اتحدّث", "ok"); m.close(); location.reload();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "حفظ")],
      });
    }

    /* رد على المُبلّغ — إشعار داخل التطبيق */
    function replyReport(r) {
      const body = textarea({ placeholder: "الرد اللي هيوصل للمُبلّغ كإشعار…", rows: 4 });
      const m = modal({
        title: "رد على المُبلّغ",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { class: "kv" }, h("span", {}, "المُبلّغ"), h("b", {}, r.reporter_name || "—")),
            h("div", { class: "kv" }, h("span", {}, "البلاغ"), h("b", {}, reasonAr(r.reason_code)))),
          field("نص الرد", body)),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            if (body.value.trim().length < 3) { toast("اكتب نص الرد الأول.", "error"); return; }
            try {
              await rpc(RPCS.reportReply, { p_id: r.id, p_body: body.value.trim() });
              toast("الرد اتبعت للمُبلّغ", "ok"); m.close();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "إرسال")],
      });
    }

    /* تصعيد البلاغ */
    function escalateReport(r) {
      const note = textarea({ placeholder: "سبب التصعيد ولمين…", rows: 3 });
      const m = modal({
        title: "تصعيد بلاغ",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { class: "kv" }, h("span", {}, "البلاغ"), h("b", {}, reasonAr(r.reason_code))),
            h("div", { class: "kv" }, h("span", {}, "المُبلّغ"), h("b", {}, r.reporter_name || "—"))),
          field("سبب التصعيد", note)),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            if (note.value.trim().length < 5) { toast("اكتب سبب التصعيد", "error"); return; }
            try {
              await rpc(RPCS.reportEscalate, { p_id: r.id, p_note: note.value.trim() });
              toast("البلاغ اتصعّد", "ok"); m.close(); location.reload();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "تصعيد")],
      });
    }

    wrap.append(sectionCard({
      title: "بلاغات المحتوى",
      subtitle: `${num(reports.length)} بلاغ · ${num(openReports)} مفتوح — نفس الاستعلام اللي بيغذّي الكارت`,
      body: reports.length
        ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
            h("thead", {}, h("tr", {}, h("th", {}, "البلاغ"), h("th", { class: "nowrap" }, "على مين"), h("th", { class: "nowrap" }, "المُبلّغ"), h("th", { class: "nowrap" }, "الحالة"), h("th", { class: "nowrap" }, "التاريخ"), h("th", {}, ""))),
            h("tbody", {}, ...reports.map((r) => h("tr", {},
              h("td", {}, h("div", { class: "cellMain__text" }, h("b", {}, reasonAr(r.reason_code)), h("small", {}, (r.body || "").slice(0, 45)))),
              h("td", { class: "nowrap" }, targetAr(r.target_type)),
              h("td", { class: "nowrap" }, r.reporter_name || "—"),
              h("td", { class: "nowrap" }, pill(r.status, { [r.status]: REPORT_STATUS[r.status] || { label: r.status, tone: "gray" } })),
              h("td", { class: "small muted nowrap" }, date(r.created_at)),
              h("td", {}, (r.status === "open" || r.status === "reviewing")
                ? h("div", { class: "row", style: { gap: "6px", flexWrap: "wrap" } },
                    h("button", { class: "btn btn--primary btn--sm", onclick: () => resolveReport(r, "resolved") }, "اتحلّ"),
                    h("button", { class: "btn btn--ghost btn--sm", onclick: () => resolveReport(r, "dismissed") }, "رفض"),
                    h("button", { class: "btn btn--soft btn--sm", onclick: () => replyReport(r) }, "رد"),
                    h("button", { class: "btn btn--ghost btn--sm", onclick: () => escalateReport(r) }, "تصعيد"))
                : null)
            )))))
        : h("div", { class: "card__body" }, emptyState({ icon: "shield", title: "مفيش بلاغات", text: "مفيش حاجة محتاجة مراجعة دلوقتي." })),
    }));

    /* ---------- نزاعات ---------- */
    wrap.append(sectionCard({
      title: "شكاوى الشغلانات المفتوحة",
      actions: h("a", { class: "btn btn--ghost btn--sm", href: "#/finance" }, "افتح المالية"),
      body: disputes.length
        ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
            h("thead", {}, h("tr", {}, h("th", {}, "السبب"), h("th", {}, "الطلب"), h("th", {}, "التاريخ"))),
            h("tbody", {}, ...disputes.map((d) => h("tr", {},
              h("td", {}, d.reason || "—"),
              h("td", {}, d.code || d.order_code || "—"),
              h("td", { class: "small muted" }, date(d.created_at)),
            )))))
        : h("div", { class: "card__body" }, emptyState({ icon: "shield", title: "مفيش شكاوى مفتوحة دلوقتي · الشكوى بتظهر هنا أول ما عميل أو مزوّد يفتح واحدة." })),
    }));

    /* إخفاء/إظهار تقييم — بسبب إلزامي في سجل التدقيق، ومفيش حذف نهائي */
    function moderateReview(r) {
      const hide = !r.is_hidden;
      const reason = textarea({ placeholder: hide ? "سبب الإخفاء (إلزامي) — بيتسجل في سجل التدقيق" : "سبب الإظهار (اختياري)", rows: 3 });
      const m = modal({
        title: hide ? "إخفاء تقييم" : "إظهار تقييم",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { class: "kv" }, h("span", {}, "التقييم"), h("b", {}, (r.comment || "بدون تعليق").slice(0, 80))),
            h("div", { class: "kv" }, h("span", {}, "النجوم"), h("b", {}, `${num(r.stars)} ★`)),
            h("div", { class: "kv" }, h("span", {}, "الحالة الحالية"), h("b", {}, r.is_hidden ? "مخفي" : "ظاهر"))),
          field(hide ? "سبب الإخفاء" : "سبب الإظهار", reason, "الإخفاء مش بيمسح التقييم — بيتخفي بس، وبيرجع بأمر إداري.")),
        footer: [h("button", {
          class: hide ? "btn btn--danger" : "btn btn--primary",
          onclick: async () => {
            if (hide && reason.value.trim().length < 5) { toast("سبب الإخفاء إلزامي", "error"); return; }
            try {
              await rpc(RPCS.reviewModerate, { p_review: r.id, p_hide: hide, p_reason: reason.value.trim() || null });
              toast(hide ? "التقييم اتخفي" : "التقييم ظهر تاني", "ok");
              m.close(); r.is_hidden = hide; location.reload();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, hide ? "إخفاء" : "إظهار")],
      });
    }

    /* ---------- تقييمات ---------- */
    wrap.append(sectionCard({
      title: "أحدث التقييمات",
      subtitle: "إخفاء تقييم مخالف من هنا",
      body: reviews.length
        ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
            h("thead", {}, h("tr", {}, h("th", {}, "التقييم"), h("th", {}, "النجوم"), h("th", {}, "الحالة"), h("th", {}, "التاريخ"), h("th", {}, ""))),
            h("tbody", {}, ...reviews.slice(0, 30).map((r) => h("tr", {},
              h("td", {}, h("div", { class: "cellMain__text" }, h("b", {}, (r.comment || "بدون تعليق").slice(0, 40)))),
              h("td", {}, `${num(r.stars)} ★`),
              h("td", {}, r.is_hidden ? h("span", { class: "pill pill--red" }, "مخفي") : h("span", { class: "pill pill--green" }, "ظاهر")),
              h("td", { class: "small muted" }, date(r.created_at)),
              h("td", {}, h("button", {
                class: "btn btn--ghost btn--sm",
                onclick: () => moderateReview(r),
              }, r.is_hidden ? "إظهار" : "إخفاء"))
            )))))
        : h("div", { class: "card__body" }, emptyState({ icon: "star", title: "مفيش تقييمات لسه · التقييمات بتظهر بعد ما الشغلانة تخلص." })),
    }));

    return wrap;
  },
};
