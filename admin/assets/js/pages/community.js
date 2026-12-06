/* المجتمع المحلي: أخبار وإعلانات وفعاليات + فرص العمل */
import { RPCS } from "../config.js";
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

/* الحالات الحقيقية في svc_local_posts: draft / pending_review / published / rejected / archived */
const POST_STATUS = {
  draft: { label: "مسودة", tone: "gray" },
  pending_review: { label: "بانتظار المراجعة", tone: "amber" },
  pending: { label: "بانتظار المراجعة", tone: "amber" },
  published: { label: "منشور", tone: "green" },
  rejected: { label: "مرفوض", tone: "red" },
  archived: { label: "مؤرشف", tone: "gray" },
};

const isScheduled = (p) => p.publish_at && new Date(p.publish_at) > new Date() && p.status !== "published";

/* datetime-local ← ISO */
function toIso(localValue) {
  if (!localValue) return null;
  const d = new Date(localValue);
  return isNaN(d.getTime()) ? null : d.toISOString();
}
function toLocalInput(iso) {
  if (!iso) return "";
  const d = new Date(iso);
  if (isNaN(d.getTime())) return "";
  const pad = (n) => String(n).padStart(2, "0");
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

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
      const labels = {
        published: { title: "نشر المنشور", btn: "نشر", cls: "btn--primary" },
        rejected: { title: "رفض المنشور", btn: "رفض", cls: "btn--danger" },
        archived: { title: "أرشفة المنشور", btn: "أرشفة", cls: "btn--ghost" },
      };
      const L = labels[status] || { title: "تحديث الحالة", btn: "تأكيد", cls: "btn--primary" };
      const m = modal({
        title: L.title,
        body: h("div", {},
          h("div", { class: "card card--pad", style: { marginBottom: "12px" } },
            h("div", { style: { fontWeight: 700 } }, p.title || "—"),
            h("p", { class: "small muted", style: { marginTop: "6px" } }, p.body || "")),
          field("ملاحظة", note)),
        footer: [h("button", {
          class: `btn ${L.cls}`,
          onclick: async () => {
            try {
              await rpc(RPCS.localPostStatus, { p_id: p.id, p_status: status, p_note: note.value || null });
              toast("تم التحديث", "ok"); m.close(); render();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, L.btn)],
      });
    }

    function newPost() {
      const title = input({ placeholder: "عنوان الخبر أو الإعلان", required: true });
      const body = textarea({ placeholder: "النص…", rows: 6 });
      const kind = selectEl(KINDS.map((k) => ({ value: k.key, label: k.label })));
      const publishAt = h("input", { type: "datetime-local", class: "input", "aria-label": "موعد النشر" });
      const hint = h("div", { class: "small muted", style: { marginTop: "6px" } },
        "لو حددت موعد، المنشور بيفضل مسودة لحد ما الموعد يجي والباك اند ينشره.");

      const payload = (status) => ({
        title: title.value.trim(),
        body: body.value.trim(),
        kind: kind.value,
        status,
        audience_scope: "area",
        ...(toIso(publishAt.value) ? { publish_at: toIso(publishAt.value) } : {}),
      });

      const save = async (status, okMsg) => {
        if (!title.value.trim()) { toast("اكتب عنوان المنشور", "error"); return; }
        if (status === "draft" && publishAt.value && !toIso(publishAt.value)) {
          toast("موعد النشر مش صحيح", "error"); return;
        }
        try {
          await rpc(RPCS.localPostSave, { p: payload(status) });
          toast(okMsg, "ok"); m.close(); render();
        } catch (e) { toast(e.message, "error", 8000); }
      };

      const m = modal({
        title: "منشور جديد",
        body: h("div", {},
          field("العنوان", title),
          field("النوع", kind),
          field("النص", body),
          field("موعد النشر (اختياري)", publishAt),
          hint),
        footer: [
          h("button", {
            class: "btn btn--primary",
            onclick: () => {
              if (!publishAt.value) { toast("حدد موعد النشر الأول", "error"); return; }
              save("draft", `المنشور اتحفظ كمسودة وهيتنشر ${date(toIso(publishAt.value), { withTime: true })}`);
            },
          }, "جدولة النشر"),
          h("button", { class: "btn btn--ghost", onclick: () => save("draft", "المنشور اتحفظ كمسودة") }, "حفظ كمسودة"),
          h("button", { class: "btn btn--soft", onclick: () => save("published", "اتنشر") }, "نشر فوري"),
        ],
      });
    }

    function postsTable(rows) {
      return sectionCard({
        title: "المحتوى المحلي",
        subtitle: `${num(rows.length)} منشور`,
        actions: h("button", { class: "btn btn--primary btn--sm", onclick: newPost, "aria-label": "إضافة منشور جديد" }, "+ منشور جديد"),
        body: rows.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {}, h("th", {}, "المنشور"), h("th", {}, "النوع"), h("th", {}, "المنطقة"), h("th", {}, "الحالة"), h("th", {}, "النشر"), h("th", {}, "مشاهدات"), h("th", {}, "التاريخ"), h("th", {}, "إجراءات"))),
              h("tbody", {}, ...rows.map((p) => h("tr", {},
                h("td", {}, h("div", { class: "cellMain__text" }, h("b", {}, p.title || "—"), h("small", {}, (p.body || "").slice(0, 50)))),
                h("td", {}, KINDS.find((k) => k.key === p.kind)?.label || p.kind || "—"),
                h("td", {}, p.village_name || p.area_name || "كل المناطق"),
                h("td", {}, pill(p.status, { [p.status]: POST_STATUS[p.status] || { label: p.status, tone: "gray" } })),
                h("td", { class: "small" },
                  p.status === "published"
                    ? h("span", { class: "muted" }, p.publish_at ? date(p.publish_at, { withTime: true }) : "—")
                    : isScheduled(p)
                      ? h("span", { class: "pill pill--blue" }, `مجدول ${date(p.publish_at, { withTime: true })}`)
                      : h("span", { class: "muted" }, "—")),
                h("td", { class: "num" }, num(p.views)),
                h("td", { class: "small muted" }, date(p.created_at)),
                h("td", {}, h("div", { class: "row", style: { gap: "6px" } },
                  p.status !== "published" ? h("button", { class: "btn btn--primary btn--sm", onclick: () => setPostStatus(p, "published") }, "نشر") : null,
                  p.status !== "rejected" ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => setPostStatus(p, "rejected") }, "رفض") : null,
                  p.status !== "archived" ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => setPostStatus(p, "archived") }, "أرشفة") : null))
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
              h("thead", {}, h("tr", {}, h("th", {}, "الفرصة"), h("th", {}, "المنطقة"), h("th", {}, "الأجر"), h("th", {}, "الحالة"), h("th", {}, "إجراءات"))),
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

    const tabs = h("div", { class: "seg", role: "tablist", style: { marginBottom: "14px" } },
      ...[["posts", "المحتوى المحلي"], ["listings", "فرص العمل"]].map(([k, label]) =>
        h("button", {
          class: k === view ? "is-active" : "",
          role: "tab",
          "aria-selected": k === view ? "true" : "false",
          onclick: (e) => {
            view = k;
            [...tabs.children].forEach((b) => { b.classList.remove("is-active"); b.setAttribute("aria-selected", "false"); });
            e.currentTarget.classList.add("is-active");
            e.currentTarget.setAttribute("aria-selected", "true");
            render();
          },
        }, label))
    );

    await render();
    return h("div", {}, tabs, box);
  },
};
