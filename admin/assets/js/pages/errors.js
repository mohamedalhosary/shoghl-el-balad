/* الأخطاء — تجميع أخطاء التطبيق (svc_admin_errors) وملخصها (svc_admin_errors_summary) */
import { RPCS } from "../config.js";
import { rpcAny } from "../lib/api.js";
import { h, icon, emptyState, toast, field, input, selectEl, clear } from "../lib/ui.js";
import { kpiCard, sectionCard } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { num, date } from "../lib/format.js";

const COL_AR = {
  message: "الرسالة", error: "الخطأ", msg: "الرسالة", code: "الكود", kind: "النوع",
  level: "الخطورة", severity: "الخطورة", count: "العدد", occurrences: "العدد", total: "الإجمالي",
  first_seen: "أول ظهور", last_seen: "آخر ظهور", created_at: "الوقت", updated_at: "آخر تحديث",
  route: "الشاشة", page: "الشاشة", path: "المسار", source: "المصدر", platform: "المنصة",
  user_id: "المستخدم", device: "الجهاز", app_version: "الإصدار", stack: "التفاصيل",
  unique_errors: "أخطاء مختلفة", last_24h: "آخر ٢٤ ساعة", errors: "أخطاء",
};

const pick = (o, keys) => { for (const k of keys) { const v = o?.[k]; if (v !== null && v !== undefined && v !== "") return v; } return null; };
const sumOf = (o, keys) => {
  const v = pick(o, keys);
  const n = Number(v);
  return Number.isFinite(n) ? n : null;
};

export default {
  title: "الأخطاء",
  subtitle: "أكثر الأخطاء تكرارًا في التطبيق — عشان تتصلح من الجذر",
  async render() {
    const wrap = h("div", { class: "stack" });
    const kpiBox = h("div", { class: "kpis" });
    const listBox = h("div", { class: "stack" });
    const search = input({ placeholder: "دوّر في رسالة الخطأ…" });
    let rows = null;
    let summary = null;
    let q = "";

    async function load() {
      const [listRes, sumRes] = await Promise.all([
        rpcAny([RPCS.errors], { p_limit: 200 }),
        rpcAny([RPCS.errorsSummary], {}),
      ]);
      rows = listRes.ok ? asArray(listRes.data, ["errors", "rows", "items", "data"]) : null;
      summary = sumRes.ok ? (Array.isArray(sumRes.data) ? (sumRes.data[0] || {}) : sumRes.data) : null;
    }

    function draw() {
      clear(kpiBox);
      clear(listBox);

      if (rows === null && summary === null) {
        listBox.append(sectionCard({
          title: "شاشة الأخطاء",
          body: h("div", { class: "card__body" }, emptyState({
            icon: "clock",
            title: "الدوال لسه مش نازلة على السيرفر",
            text: "الشاشة مربوطة بـ svc_admin_errors و svc_admin_errors_summary (084). أول ما تنزل هتشتغل من غير أي تعديل.",
          })),
        }));
        return;
      }

      /* مفاتيح svc_admin_errors_summary الحقيقية: last_hour, last_24h, prev_24h_count, repeated[], trend_pct, top_rpc_24h[] */
      const last24 = sumOf(summary, ["last_24h", "last_24h_count", "today", "last_day"]);
      const lastHour = sumOf(summary, ["last_hour", "last_1h"]);
      const prev24 = sumOf(summary, ["prev_24h_count", "previous_24h_count"]);
      const repeated = Array.isArray(summary?.repeated) ? summary.repeated.length : null;
      const trend = Number(summary?.trend_pct);
      kpiBox.append(
        kpiCard({ label: "آخر ٢٤ ساعة", value: last24 === null ? "—" : num(last24), icon: "alert", tone: last24 ? "red" : "green", foot: prev24 === null ? "أخطاء جديدة" : `${num(prev24)} في الـ٢٤ اللي قبلها` }),
        kpiCard({ label: "آخر ساعة", value: lastHour === null ? "—" : num(lastHour), icon: "clock", tone: lastHour ? "amber" : "green", foot: "أحدث الأخطاء" }),
        kpiCard({ label: "أخطاء متكررة", value: repeated === null ? "—" : num(repeated), icon: "layers", tone: repeated ? "amber" : "", foot: Number.isFinite(trend) ? `الاتجاه ${num(trend, { decimals: 1 })}٪` : "نفس الخطأ أكتر من مرة" }),
      );

      const filtered = (rows || []).filter((r) => {
        if (!q) return true;
        const hay = `${pick(r, ["message", "error", "msg"]) || ""} ${pick(r, ["kind", "code", "route", "page"]) || ""}`.toLowerCase();
        return hay.includes(q.toLowerCase());
      });

      listBox.append(sectionCard({
        title: `الأكثر تكرارًا (${num(filtered.length)})`,
        subtitle: "مرتبة بالأكثر ظهورًا — كل صف ممكن يكون نفس الخطأ على أكتر من مستخدم",
        body: filtered.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {},
                h("th", {}, "الخطأ"), h("th", {}, "النوع"), h("th", {}, "العدد"),
                h("th", {}, "آخر ظهور"), h("th", {}, "الشاشة"))),
              h("tbody", {}, ...filtered.slice(0, 200).map((r) => {
                const msg = pick(r, ["message", "error", "msg"]) || "—";
                const kind = pick(r, ["kind", "code", "level", "severity", "source"]);
                const cnt = sumOf(r, ["count", "occurrences", "total"]);
                const last = pick(r, ["last_seen", "updated_at", "created_at"]);
                const route = pick(r, ["route", "page", "path", "platform"]);
                return h("tr", {},
                  h("td", { style: { maxWidth: "460px" } }, h("b", { class: "small" }, String(msg).slice(0, 160))),
                  h("td", { class: "small muted" }, kind || "—"),
                  h("td", {}, cnt === null ? "—" : h("span", { class: "pill pill--red" }, num(cnt))),
                  h("td", { class: "small muted" }, last ? date(last, { withTime: true }) : "—"),
                  h("td", { class: "small muted" }, route || "—"));
              }))))
          : h("div", { class: "card__body" }, emptyState({ icon: "check", title: q ? "مفيش نتايج للبحث" : "مفيش أخطاء مسجّلة", text: q ? "جرّب كلمة تانية." : "ده مؤشر كويس — مفيش أخطاء متسجلة." })),
      }));
    }

    search.addEventListener("input", () => { q = search.value.trim(); draw(); });

    wrap.append(
      sectionCard({
        title: "بحث",
        body: h("div", { class: "card__body" }, h("div", { class: "row", style: { flexWrap: "wrap", gap: "10px", alignItems: "flex-end" } },
          field("كلمة في رسالة الخطأ", search),
          h("button", { class: "btn btn--ghost btn--sm", onclick: async () => { await load(); draw(); } }, "تحديث"))),
      }),
      kpiBox,
      listBox,
    );

    await load();
    draw();
    return wrap;
  },
};
