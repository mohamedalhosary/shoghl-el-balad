/* اقتراحات الأماكن — مستخدم بيقترح قرية/عزبة مش موجودة، والأدمن يوافق أو يرفض بسبب إلزامي */
import { RPCS } from "../config.js";
import { rpc, rpcAny } from "../lib/api.js";
import { h, icon, emptyState, toast, modal, field, textarea, selectEl, clear, input } from "../lib/ui.js";
import { kpiCard, sectionCard } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { num, date } from "../lib/format.js";

const STATUS_AR = {
  pending: "بانتظار المراجعة", approved: "مقبول", accepted: "مقبول",
  rejected: "مرفوض", declined: "مرفوض", merged: "مضاف", duplicate: "مكرر",
};
const statusLabel = (s) => STATUS_AR[String(s || "").toLowerCase()] || (s ? String(s) : "—");
const statusTone = (s) => {
  const k = String(s || "").toLowerCase();
  if (k === "pending") return "pill--amber";
  if (k === "approved" || k === "accepted" || k === "merged") return "pill--green";
  if (k === "rejected" || k === "declined") return "pill--red";
  return "";
};

const pick = (row, keys) => {
  for (const k of keys) {
    const v = row?.[k];
    if (v !== null && v !== undefined && v !== "") return v;
  }
  return null;
};
const placeName = (r) => pick(r, ["name_ar", "suggested_name", "place_name", "name", "village_name", "title"]);
const placeKind = (r) => pick(r, ["kind", "place_kind", "type"]);
const placeArea = (r) => pick(r, ["area_name", "area_name_ar", "area", "governorate_name", "gov_name"]);
const who = (r) => pick(r, ["user_name", "suggested_by_name", "requester_name", "full_name", "user_phone", "phone", "suggested_by"]);
const when = (r) => pick(r, ["created_at", "suggested_at", "submitted_at"]);
const note = (r) => pick(r, ["note", "notes", "reason", "details", "body", "comment"]);
const statusOf = (r) => pick(r, ["status", "state", "review_status"]);

const KIND_AR = { village: "قرية", ezba: "عزبة", city: "مدينة", markaz: "مركز", neighborhood: "حي" };

export default {
  title: "اقتراحات الأماكن",
  subtitle: "أماكن اقترحها المستخدمين. وافق عليها، أو ارفضها بسبب.",
  async render() {
    const wrap = h("div", { class: "stack" });
    let rows = [];
    let filter = "pending";
    const kpiBox = h("div", { class: "kpis" });
    const listBox = h("div", { class: "stack" });
    const filterSel = selectEl([
      { value: "pending", label: "بانتظار المراجعة" },
      { value: "approved", label: "المقبولة" },
      { value: "rejected", label: "المرفوضة" },
      { value: "all", label: "الكل" },
    ]);
    filterSel.addEventListener("change", () => { filter = filterSel.value; draw(); });

    async function load() {
      const res = await rpcAny([RPCS.placeSuggestions], { p_status: filter === "all" ? null : filter, p_limit: 300 });
      if (!res.ok) {
        rows = null;
        return;
      }
      rows = asArray(res.data, ["suggestions", "rows", "items", "places", "data"]);
    }

    function draw() {
      clear(kpiBox);
      clear(listBox);

      if (rows === null) {
        listBox.append(sectionCard({
          title: "اقتراحات الأماكن",
          body: h("div", { class: "card__body" }, emptyState({
            icon: "clock",
            title: "الدالة لسه مش نازلة على السيرفر",
            text: "الشاشة جاهزة ومربوطة بـ svc_admin_place_suggestions و svc_admin_place_suggestion_review. أول ما 080 تنزل هتشتغل من غير أي تعديل.",
          })),
        }));
        return;
      }

      const pending = rows.filter((r) => String(statusOf(r) || "").toLowerCase() === "pending");
      const approved = rows.filter((r) => ["approved", "accepted", "merged"].includes(String(statusOf(r) || "").toLowerCase()));
      const rejected = rows.filter((r) => ["rejected", "declined"].includes(String(statusOf(r) || "").toLowerCase()));
      kpiBox.append(
        kpiCard({ label: "الكل", value: num(rows.length), icon: "pin", tone: "" }),
        kpiCard({ label: "بانتظار المراجعة", value: num(pending.length), icon: "clock", tone: pending.length ? "amber" : "green" }),
        kpiCard({ label: "مقبولة", value: num(approved.length), icon: "check", tone: "green" }),
        kpiCard({ label: "مرفوضة", value: num(rejected.length), icon: "ban", tone: rejected.length ? "red" : "" }),
      );

      const shown = filter === "all" ? rows : rows.filter((r) => {
        const s = String(statusOf(r) || "").toLowerCase();
        if (filter === "approved") return ["approved", "accepted", "merged"].includes(s);
        if (filter === "rejected") return ["rejected", "declined"].includes(s);
        return s === "pending";
      });

      listBox.append(sectionCard({
        title: `الاقتراحات (${num(shown.length)})`,
        subtitle: "كل اقتراح باسمه ونوعه والمنطقة اللي اتقال عليها",
        body: shown.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {},
                h("th", {}, "الاسم المقترح"), h("th", {}, "النوع"), h("th", {}, "المنطقة"),
                h("th", {}, "صاحب الاقتراح"), h("th", {}, "الوقت"), h("th", {}, "الحالة"), h("th", {}, "إجراءات"))),
              h("tbody", {}, ...shown.map((r) => h("tr", {},
                h("td", {}, h("b", {}, placeName(r) || "—"), note(r) ? h("div", { class: "small muted" }, String(note(r)).slice(0, 90)) : null),
                h("td", {}, KIND_AR[String(placeKind(r) || "").toLowerCase()] || placeKind(r) || "—"),
                h("td", { class: "small muted" }, placeArea(r) || "—"),
                h("td", { class: "small muted" }, who(r) || "—"),
                h("td", { class: "small muted" }, when(r) ? date(when(r), { withTime: true }) : "—"),
                h("td", {}, h("span", { class: `pill ${statusTone(statusOf(r))}` }, statusLabel(statusOf(r)))),
                h("td", {}, h("div", { class: "row", style: { gap: "6px" } },
                  h("button", { class: "btn btn--primary btn--sm", onclick: () => review(r, "approve") }, "موافقة"),
                  h("button", { class: "btn btn--danger btn--sm", onclick: () => review(r, "reject") }, "رفض"))))))))
          : h("div", { class: "card__body" }, emptyState({ icon: "check", title: "مفيش اقتراحات في الفلتر ده", text: "جرّب «الكل» أو استنى اقتراح جديد من المستخدمين." })),
      }));
    }

    function review(r, action) {
      const isReject = action === "reject";
      const reason = textarea({ rows: 3, placeholder: isReject ? "سبب الرفض (إلزامي) — هيوصل لصاحب الاقتراح…" : "ملاحظة (اختياري)…" });
      const m = modal({
        title: isReject ? "رفض الاقتراح" : "الموافقة على الاقتراح",
        body: h("div", {},
          h("p", { class: "small muted" }, `«${placeName(r) || "—"}» — ${KIND_AR[String(placeKind(r) || "").toLowerCase()] || "مكان"}${placeArea(r) ? ` في ${placeArea(r)}` : ""}.`),
          field(isReject ? "سبب الرفض" : "ملاحظة", reason, isReject ? "مطلوب — ٥ حروف على الأقل." : "اختياري.")),
        footer: [
          h("button", { class: "btn btn--ghost", onclick: () => m.close() }, "رجوع"),
          h("button", {
            class: isReject ? "btn btn--danger" : "btn btn--primary",
            onclick: async () => {
              const text = reason.value.trim();
              if (isReject && text.length < 5) { toast("اكتب سبب رفض واضح (٥ حروف على الأقل)", "error"); return; }
              const id = pick(r, ["id", "suggestion_id", "uuid"]);
              try {
                const res = await rpcAny([RPCS.placeSuggestionReview], {
                  p_suggestion: id, p_action: action, p_reason: text || null,
                });
                if (!res.ok) {
                  const alt = await rpcAny([RPCS.placeSuggestionReview], {
                    p_suggestion: id, p_status: isReject ? "rejected" : "approved", p_reason: text || null,
                  });
                  if (!alt.ok) throw alt.error || new Error("الدالة مش متاحة");
                }
                toast(isReject ? "الاقتراح اترفض" : "الاقتراح اتقبل", "ok");
                m.close();
                await load(); draw();
              } catch (e) { toast(e.message, "error", 7000); }
            },
          }, isReject ? "تأكيد الرفض" : "تأكيد الموافقة"),
        ],
      });
    }

    wrap.append(
      sectionCard({
        title: "فلتر الحالة",
        body: h("div", { class: "card__body" }, h("div", { class: "row", style: { flexWrap: "wrap", gap: "10px" } },
          field("اعرض", filterSel),
          h("button", { class: "btn btn--ghost btn--sm", style: { alignSelf: "flex-end" }, onclick: async () => { await load(); draw(); } }, "تحديث"))),
      }),
      kpiBox,
      listBox,
    );

    await load();
    draw();
    return wrap;
  },
};
