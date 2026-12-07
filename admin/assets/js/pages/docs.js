/* التوثيق: مراجعة مستندات المزوّدين */
import { RPCS, CONFIG, STATUS, statusOf } from "../config.js";
import { rpc, select, session } from "../lib/api.js";
import { h, pill, emptyState, toast, modal, field, textarea, icon, selectEl } from "../lib/ui.js";
import { kpiCard, listController } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { date, num } from "../lib/format.js";
import { recordSoftFailure } from "../lib/soft.js";

const KIND_LABEL = {
  national_id: "بطاقة رقم قومي",
  id_front: "بطاقة — الوجه",
  id_back: "بطاقة — الظهر",
  license: "رخصة مهنة",
  criminal_record: "فيش وتشبيه",
  certificate: "شهادة",
  vehicle_license: "رخصة مركبة",
  other: "مستند آخر",
};

const TABS = [
  { key: "pending", label: "بانتظار المراجعة" },
  { key: "approved", label: "مقبولة" },
  { key: "rejected", label: "مرفوضة" },
  { key: "all", label: "الكل" },
];

/* المستندات محفوظة في Storage — بنجرب أكياس التخزين المعتادة وبنرجع أول لينك شغال */
const BUCKETS = ["provider-docs", "provider_docs", "docs", "documents", "provider-files"];

async function signedUrlFor(filePath) {
  if (!filePath) return null;
  if (/^https?:\/\//i.test(filePath)) return filePath;
  const s = session.load();
  const token = s?.access_token;
  if (!token) return null;
  for (const bucket of BUCKETS) {
    try {
      const res = await fetch(`${CONFIG.SUPABASE_URL}/storage/v1/object/sign/${bucket}/${encodeURI(filePath)}`, {
        method: "POST",
        headers: { apikey: CONFIG.SUPABASE_KEY, Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ expiresIn: 600 }),
      });
      if (!res.ok) continue;
      const data = await res.json();
      const signed = data.signedURL || data.signedUrl;
      if (signed) return `${CONFIG.SUPABASE_URL}/storage/v1${signed.startsWith("/") ? "" : "/"}${signed}`;
    } catch { /* جرّب الكيس اللي بعده */ }
  }
  return null;
}

export default {
  title: "التوثيق",
  subtitle: "مراجعة مستندات المزوّدين.",
  async render() {
    let active = "pending";
    let providers = {};
    try {
      const payload = await rpc(RPCS.providers, { p_status: "all" });
      for (const p of asArray(payload, ["providers"])) providers[p.id || p.provider_id] = p;
    } catch (e) { recordSoftFailure(e); providers = {}; }

    const kpiBox = h("div", { class: "kpis" });

    const tabs = h("div", { class: "seg", style: { marginBottom: "14px", flexWrap: "wrap" } },
      ...TABS.map((t) => h("button", {
        class: t.key === active ? "is-active" : "",
        onclick: (e) => {
          active = t.key;
          [...tabs.children].forEach((b) => b.classList.remove("is-active"));
          e.currentTarget.classList.add("is-active");
          list.reload();
        },
      }, t.label))
    );

    function providerName(d) {
      const p = providers[d.provider_id];
      return p?.name || p?.full_name || (d.provider_id ? String(d.provider_id).slice(0, 8) : "—");
    }

    async function openDoc(d) {
      const url = await signedUrlFor(d.file_path);
      const p = providers[d.provider_id] || {};
      modal({
        title: "مراجعة مستند",
        body: h("div", { class: "stack" },
          h("div", { class: "card card--pad" },
            h("div", { class: "kv" }, h("span", {}, "المزوّد"), h("b", {}, providerName(d))),
            h("div", { class: "kv" }, h("span", {}, "نوع المستند"), h("b", {}, KIND_LABEL[d.kind] || d.kind)),
            h("div", { class: "kv" }, h("span", {}, "الحالة"), h("b", {}, statusOf(STATUS.doc, d.status).label)),
            h("div", { class: "kv" }, h("span", {}, "اترفع"), h("b", {}, date(d.created_at, { withTime: true }))),
            d.expires_at ? h("div", { class: "kv" }, h("span", {}, "ينتهي"), h("b", {}, date(d.expires_at))) : null,
            d.note ? h("div", { class: "kv" }, h("span", {}, "ملاحظة سابقة"), h("b", {}, d.note)) : null,
            h("div", { class: "kv" }, h("span", {}, "ملف المزوّد"), h("b", {}, p.verification_status ? statusOf(STATUS.verification, p.verification_status).label : "—"))),
          url
            ? h("a", { class: "btn btn--soft", href: url, target: "_blank", rel: "noopener" }, "فتح المستند في تاب جديد")
            : h("div", { class: "note" }, `مش قادر أفتح الملف مباشرة. مساره: ${d.file_path || "—"}`)),
        footer: [
          h("button", {
            class: "btn btn--danger",
            onclick: () => decide(d, false),
          }, "رفض"),
          h("button", {
            class: "btn btn--primary",
            onclick: () => decide(d, true),
          }, "قبول"),
        ],
      });
    }

    /* مراجعة مستند واحد (svc_admin_doc_review) */
    function reviewDoc(d, ok) {
      const note = textarea({ rows: 3, placeholder: ok ? "ملاحظة (اختياري)…" : "سبب رفض المستند (إلزامي)…" });
      const m = modal({
        title: ok ? "قبول مستند" : "رفض مستند",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { class: "kv" }, h("span", {}, "المزوّد"), h("b", {}, providerName(d))),
            h("div", { class: "kv" }, h("span", {}, "المستند"), h("b", {}, KIND_LABEL[d.kind] || d.kind)),
            h("div", { class: "kv" }, h("span", {}, "اترفع"), h("b", {}, date(d.created_at, { withTime: true })))),
          field(ok ? "ملاحظة" : "سبب الرفض", note, "القرار بيتسجل على المستند ده تحديدًا في سجل التدقيق.")),
        footer: [h("button", {
          class: "btn " + (ok ? "btn--primary" : "btn--danger"),
          onclick: async () => {
            const n = note.value.trim();
            if (!ok && n.length < 3) { toast("اكتب سبب الرفض", "error"); return; }
            try {
              await rpc(RPCS.docReview, { p_doc: d.id, p_ok: ok, p_note: n || null });
              toast(ok ? "تم قبول المستند" : "تم رفض المستند", "ok");
              m.close(); list.reload();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, ok ? "قبول" : "رفض")],
      });
    }

    /* طلب مستند إضافي من المزوّد */
    function requestDoc(providerId) {
      const kind = selectEl((Object.keys(KIND_LABEL)).map((k) => ({ value: k, label: KIND_LABEL[k] })));
      const note = textarea({ rows: 3, placeholder: "المطلوب بالضبط من المزوّد…" });
      const m = modal({
        title: "طلب مستند إضافي",
        body: h("div", {},
          field("نوع المستند", kind),
          field("التفاصيل", note, "المزوّد بيوصله إشعار داخل التطبيق، وحالة المستند بتتغير على ملفه.")),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            if (note.value.trim().length < 3) { toast("اكتب المستند المطلوب من المزوّد.", "error"); return; }
            try {
              await rpc(RPCS.docRequest, { p_provider: providerId, p_kind: kind.value, p_note: note.value.trim() });
              toast("الطلب اتبعت للمزوّد", "ok"); m.close(); list.reload();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "إرسال الطلب")],
      });
    }

    function decide(d, ok) {
      const reason = textarea({ rows: 3, placeholder: ok ? "ملاحظة (اختياري)…" : "سبب الرفض (إلزامي)…" });
      const m = modal({
        title: ok ? "اعتماد التوثيق" : "رفض التوثيق",
        body: h("div", {},
          h("p", { class: "small muted" },
            "القرار بيتسجل على ملف المزوّد نفسه (مش على المستند لوحده) وبيتحفظ في سجل التدقيق مع السبب."),
          field(ok ? "ملاحظة" : "سبب الرفض", reason)),
        footer: [h("button", {
          class: "btn " + (ok ? "btn--primary" : "btn--danger"),
          onclick: async () => {
            const note = reason.value.trim();
            if (!ok && !note) { toast("اكتب سبب الرفض", "error"); return; }
            try {
              await rpc(RPCS.providerReview, { p_provider: d.provider_id, p_ok: ok, p_note: note || null });
              toast(ok ? "تم اعتماد المزوّد" : "تم رفض المزوّد", "ok");
              m.close(); list.reload();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, ok ? "تأكيد الاعتماد" : "تأكيد الرفض")],
      });
    }

    const list = listController({
      searchPlaceholder: "ابحث باسم المزوّد أو نوع المستند…",
      load: async ({ search }) => {
        const filters = active === "all" ? {} : { status: `eq.${active}` };
        let rows = [];
        try {
          ({ rows } = await select("svc_provider_docs", { filters, order: "created_at.desc", limit: 300 }));
        } catch (e) {
          /* فشل القراءة مش «مفيش مستندات» — بنطلع الخطأ بدل ما نورّي أصفار */
          kpiBox.replaceChildren();
          throw e;
        }
        const filtered = search
          ? rows.filter((d) => `${providerName(d)} ${KIND_LABEL[d.kind] || d.kind}`.toLowerCase().includes(search.toLowerCase()))
          : rows;
        kpiBox.replaceChildren(
          kpiCard({ label: "مستندات في القائمة", value: num(filtered.length), icon: "doc", tone: "blue" }),
          kpiCard({ label: "بانتظار المراجعة", value: num(rows.filter((d) => d.status === "pending").length), icon: "clock", tone: "amber" }),
          kpiCard({ label: "مقبولة", value: num(rows.filter((d) => d.status === "approved").length), icon: "check", tone: "green" }),
          kpiCard({ label: "مرفوضة", value: num(rows.filter((d) => d.status === "rejected").length), icon: "close", tone: "red" }),
        );
        return { rows: filtered, total: filtered.length };
      },
      columns: [
        { label: "المزوّد", render: (d) => h("b", {}, providerName(d)) },
        { label: "المستند", render: (d) => KIND_LABEL[d.kind] || d.kind },
        { label: "الحالة", render: (d) => pill(d.status, { [d.status]: statusOf(STATUS.doc, d.status) }) },
        { label: "اترفع", render: (d) => h("span", { class: "small muted" }, date(d.created_at)) },
        { label: "ينتهي", render: (d) => d.expires_at ? date(d.expires_at) : "—" },
        { label: "", render: (d) => d.status === "pending"
            ? h("div", { class: "row", style: { gap: "6px" } },
                h("button", { class: "btn btn--primary btn--sm", onclick: (e) => { e.stopPropagation(); reviewDoc(d, true); } }, "قبول"),
                h("button", { class: "btn btn--danger btn--sm", onclick: (e) => { e.stopPropagation(); reviewDoc(d, false); } }, "رفض"))
            : h("span", { class: "small muted" }, d.reviewed_at ? date(d.reviewed_at) : "—") },
      ],
      onRowClick: openDoc,
      empty: emptyState({ icon: "doc", title: "مفيش مستندات في الحالة دي", text: "أول ما مزوّد يرفع مستند هيظهر هنا للمراجعة." }),
    });

    return h("div", { class: "stack" }, kpiBox, tabs, list.node);
  },
};
