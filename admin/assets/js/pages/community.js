/* المجتمع المحلي: أخبار وإعلانات وفعاليات + فرص العمل */
import { RPCS, STATUS, statusOf } from "../config.js";
import { rpc } from "../lib/api.js";
import { h, pill, emptyState, toast, modal, field, input, textarea, selectEl, errorState } from "../lib/ui.js";
import { sectionCard } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { date, num } from "../lib/format.js";

const KINDS = [
  { key: "news", label: "أخبار البلد" },
  { key: "announcement", label: "إعلانات" },
  { key: "event", label: "فعاليات" },
];

const POST_STATUS = {
  draft: { label: "مسودة", tone: "gray" },
  pending: { label: "بانتظار المراجعة", tone: "amber" },
  published: { label: "منشور", tone: "green" },
  rejected: { label: "مرفوض", tone: "red" },
  archived: { label: "مؤرشف", tone: "gray" },
};

export default {
  title: "المجتمع المحلي",
  subtitle: "أخبار وإعلانات وفعاليات وفرص عمل — بمراجعة قبل النشر",
  async render() {
    let view = "posts";
    const box = h("div");

    async function loadPosts() {
      const payload = await rpc(RPCS.localPosts, { p_status: "all", p_limit: 200 });
      return asArray(payload, ["posts"]);
    }
    async function loadListings() {
      const payload = await rpc(RPCS.jobListings, { p_status: "all", p_limit: 200 });
      return asArray(payload, ["listings"]);
    }

    async function setPostStatus(p, status) {
      const note = textarea({ placeholder: "ملاحظة (تظهر لصاحب المنشور لو مرفوض)…", rows: 3 });
      const m = modal({
        title: status === "published" ? "نشر المنشور" : "رفض المنشور",
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { style: { fontWeight: 700 } }, p.title || "—"),
            h("p", { class: "small muted", style: { marginTop: "6px" } }, p.body || "")),
          field("ملاحظة", note)),
        footer: [h("button", {
          class: `btn ${status === "published" ? "btn--primary" : "btn--danger"}`,
          onclick: async () => {
            try {
              await rpc(RPCS.localPostStatus, { p_id: p.id, p_status: status, p_note: note.value || null });
              toast("تم التحديث", "ok"); m.close(); render();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "تأكيد")],
      });
    }

    function newPost() {
      const title = input({ placeholder: "عنوان الخبر أو الإعلان" });
      const body = textarea({ placeholder: "النص…", rows: 6 });
      const kind = selectEl(KINDS.map((k) => ({ value: k.key, label: k.label })));
      const m = modal({
        title: "منشور جديد",
        body: h("div", {}, field("العنوان", title), field("النوع", kind), field("النص", body)),
        footer: [
          h("button", {
            class: "btn btn--primary",
            onclick: async () => {
              try {
                await rpc(RPCS.localPostSave, { p: { title: title.value.trim(), body: body.value.trim(), kind: kind.value, status: "pending" } });
                toast("اتبعت للمراجعة", "ok"); m.close(); render();
              } catch (e) { toast(e.message, "error", 6000); }
            },
          }, "حفظ ومراجعة"),
          h("button", {
            class: "btn btn--ghost",
            onclick: async () => {
              try {
                await rpc(RPCS.localPostSave, { p: { title: title.value.trim(), body: body.value.trim(), kind: kind.value, status: "published" } });
                toast("اتنشر", "ok"); m.close(); render();
              } catch (e) { toast(e.message, "error", 6000); }
            },
          }, "نشر فوري"),
        ],
      });
    }

    function postsTable(rows) {
      return sectionCard({
        title: "المحتوى المحلي",
        subtitle: `${num(rows.length)} منشور`,
        actions: h("button", { class: "btn btn--primary btn--sm", onclick: newPost }, "+ منشور جديد"),
        body: rows.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {}, h("th", {}, "المنشور"), h("th", {}, "النوع"), h("th", {}, "المنطقة"), h("th", {}, "الحالة"), h("th", {}, "مشاهدات"), h("th", {}, "التاريخ"), h("th", {}, ""))),
              h("tbody", {}, ...rows.map((p) => h("tr", {},
                h("td", {}, h("div", { class: "cellMain__text" }, h("b", {}, p.title || "—"), h("small", {}, (p.body || "").slice(0, 50)))),
                h("td", {}, KINDS.find((k) => k.key === p.kind)?.label || p.kind || "—"),
                h("td", {}, p.village_name || p.area_name || "كل المناطق"),
                h("td", {}, pill(p.status, { [p.status]: POST_STATUS[p.status] || { label: p.status, tone: "gray" } })),
                h("td", { class: "num" }, num(p.views)),
                h("td", { class: "small muted" }, date(p.created_at)),
                h("td", {}, h("div", { class: "row", style: { gap: "6px" } },
                  p.status !== "published" ? h("button", { class: "btn btn--primary btn--sm", onclick: () => setPostStatus(p, "published") }, "نشر") : null,
                  p.status !== "rejected" ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => setPostStatus(p, "rejected") }, "رفض") : null))
              )))))
          : h("div", { class: "card__body" }, emptyState({ icon: "megaphone", title: "مفيش منشورات", text: "ابدأ بأول خبر أو إعلان للبلد." })),
      });
    }

    function listingsTable(rows) {
      return sectionCard({
        title: "فرص العمل اليومية",
        subtitle: `${num(rows.length)} فرصة`,
        body: rows.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {}, h("th", {}, "الفرصة"), h("th", {}, "المنطقة"), h("th", {}, "الأجر"), h("th", {}, "الحالة"), h("th", {}, ""))),
              h("tbody", {}, ...rows.map((l) => h("tr", {},
                h("td", {}, h("b", {}, l.title || l.description || "—")),
                h("td", {}, l.village_name || l.area_name || "—"),
                h("td", { class: "num" }, l.pay != null ? `${num(l.pay)} ج.م` : "—"),
                h("td", {}, pill(l.status, { [l.status]: POST_STATUS[l.status] || { label: l.status, tone: "gray" } })),
                h("td", {}, l.status !== "published"
                  ? h("button", {
                      class: "btn btn--primary btn--sm",
                      onclick: async () => {
                        try { await rpc(RPCS.jobListingStatus, { p_id: l.id, p_status: "published", p_note: null }); toast("اتنشرت", "ok"); render(); }
                        catch (e) { toast(e.message, "error", 6000); }
                      },
                    }, "نشر") : null)
              )))))
          : h("div", { class: "card__body" }, emptyState({ icon: "inbox", title: "مفيش فرص عمل منشورة", text: "الفرص بتتضاف من التطبيق وبتظهر هنا للمراجعة." })),
      });
    }

    async function render() {
      box.replaceChildren(h("div", { class: "skel skel--row", style: { height: "160px" } }));
      try {
        if (view === "posts") box.replaceChildren(postsTable(await loadPosts()));
        else box.replaceChildren(listingsTable(await loadListings()));
      } catch (e) {
        box.replaceChildren(errorState(e, render));
      }
    }

    const tabs = h("div", { class: "seg", style: { marginBottom: "14px" } },
      ...[["posts", "المحتوى المحلي"], ["listings", "فرص العمل"]].map(([k, label]) =>
        h("button", {
          class: k === view ? "is-active" : "",
          onclick: (e) => {
            view = k;
            [...tabs.children].forEach((b) => b.classList.remove("is-active"));
            e.currentTarget.classList.add("is-active");
            render();
          },
        }, label))
    );

    await render();
    return h("div", {}, tabs, box);
  },
};
