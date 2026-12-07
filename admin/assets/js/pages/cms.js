/* الإشعارات والمحتوى: إرسال إشعارات، قوالب، صفحات، بانرات، أسئلة شائعة، مفاتيح الميزات */
import { RPCS } from "../config.js";
import { rpc, select } from "../lib/api.js";
import { h, pill, emptyState, toast, modal, field, input, selectEl, textarea, icon, errorState, clear } from "../lib/ui.js";
import { kpiCard, sectionCard, listController, failureBody } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { loadCatalog, loadPlaces, allVillages, allServices } from "../lib/refs.js";
import { date, num } from "../lib/format.js";
import { softData } from "../lib/soft.js";
import { can } from "../lib/me.js";
import { permissionState } from "../lib/parts.js";

const TABS = [
  { key: "send", label: "إرسال إشعار" },
  { key: "templates", label: "القوالب" },
  { key: "pages", label: "صفحات المحتوى" },
  { key: "banners", label: "البانرات" },
  { key: "faqs", label: "الأسئلة الشائعة" },
  { key: "flags", label: "مفاتيح الميزات" },
];

function table({ head, rows, empty }) {
  if (!rows.length) return h("div", { class: "card__body" }, emptyState({ icon: "inbox", title: empty }));
  return h("div", { class: "tableWrap" }, h("table", { class: "table" },
    h("thead", {}, h("tr", {}, ...head.map((x) => h("th", {}, x)))),
    h("tbody", {}, ...rows)));
}

export default {
  title: "الإشعارات والمحتوى",
  subtitle: "إشعارات المستخدمين، وصفحات المحتوى، والبانرات، والأسئلة الشائعة.",
  async render() {
    if (!can("cms.write")) return permissionState("cms.write", { title: "المحتوى والإشعارات مقفولين عليك" });
    await Promise.all([softData(loadCatalog(), null), softData(loadPlaces(), null)]);
    let tab = "send";
    const box = h("div");
    const kpiBox = h("div", { class: "kpis" });

    const tabBar = h("div", { class: "seg", style: { flexWrap: "wrap", marginBottom: "14px" } },
      ...TABS.map((t) => h("button", {
        class: t.key === tab ? "is-active" : "",
        onclick: (e) => {
          tab = t.key;
          [...tabBar.children].forEach((b) => b.classList.remove("is-active"));
          e.currentTarget.classList.add("is-active");
          renderTab();
        },
      }, t.label)));

    /* ---------- إرسال إشعار ---------- */
    async function renderSend() {
      kpiBox.replaceChildren();
      /* مفيش إرسال لكل المستخدمين من اللوحة — لازم جمهور محدد (حساب واحد أو حسابات اختبارية) */
      const audienceType = selectEl([
        { value: "user", label: "حساب واحد (معرّف المستخدم)" },
        { value: "test", label: "الحسابات الاختبارية فقط" },
        { value: "role", label: "دور معيّن" },
        { value: "village", label: "قرية معيّنة" },
        { value: "category", label: "قسم معيّن" },
      ]);
      const roleSel = selectEl([
        { value: "resident", label: "العملاء" },
        { value: "provider", label: "المزوّدين" },
        { value: "admin", label: "الإدارة" },
      ]);
      const villageSel = selectEl(allVillages().map((v) => ({ value: v.id, label: v.name_ar || v.name })));
      const catSel = selectEl(allServices().map((c) => ({ value: c.id, label: c.name_ar || c.name })));
      const title = input({ placeholder: "عنوان الإشعار" });
      const body = textarea({ placeholder: "نص الإشعار", rows: 4 });
      const link = input({ placeholder: "لينك داخل التطبيق (اختياري)", dir: "ltr" });
      const reason = input({ placeholder: "سبب الإرسال (بيتسجل في سجل التدقيق)" });

      const userInput = input({ placeholder: "معرّف المستخدم — ٣٦ حرف", dir: "ltr" });
      const extra = h("div", {});
      const syncAudience = () => {
        clear(extra);
        if (audienceType.value === "user") extra.append(field("المستخدم", userInput, "الإرسال لحساب واحد بس — بيتسجل في التدقيق."));
        if (audienceType.value === "test") {
          const box = h("div", { class: "row", style: { flexWrap: "wrap", gap: "10px" } }, h("span", { class: "small muted" }, "بنجيب الحسابات الاختبارية…"));
          extra.append(field("الحسابات الاختبارية", box, "بيتبعت للحسابات اللي تعلّمها بس."));
          loadTestUsers(box);
        }
        if (audienceType.value === "role") extra.append(field("الدور", roleSel));
        if (audienceType.value === "village") extra.append(field("القرية", villageSel));
        if (audienceType.value === "category") extra.append(field("القسم", catSel));
      };
      audienceType.addEventListener("change", syncAudience);
      syncAudience();

      const testPicked = new Set();
      async function loadTestUsers(box) {
        try {
          const { rows } = await select("svc_profiles", { columns: "user_id,full_name,phone,is_test", filters: { is_test: true }, limit: 50 });
          if (!rows.length) { clear(box); box.append(h("span", { class: "small muted" }, "مفيش حسابات اختبارية معلّمة.")); return; }
          clear(box);
          for (const u of rows) {
            const cb = h("input", { type: "checkbox" });
            cb.addEventListener("change", () => { cb.checked ? testPicked.add(u.user_id) : testPicked.delete(u.user_id); });
            box.append(h("label", { class: "row", style: { gap: "6px", fontSize: "13px" } }, cb, u.full_name || u.user_id.slice(0, 8)));
          }
        } catch (e) { clear(box); box.append(h("span", { class: "small muted" }, "مش قادرين نجيب الحسابات الاختبارية.")); }
      }

      function buildAudience() {
        if (audienceType.value === "user") return { user_ids: [userInput.value.trim()] };
        if (audienceType.value === "test") return { user_ids: [...testPicked] };
        if (audienceType.value === "role") return { role: roleSel.value };
        if (audienceType.value === "village") return { village_id: villageSel.value };
        if (audienceType.value === "category") return { category_id: catSel.value };
        return { user_ids: [userInput.value.trim()] };
      }

      const sendBtn = h("button", {
        class: "btn btn--primary",
        onclick: async () => {
          if (title.value.trim().length < 2 || body.value.trim().length < 2) { toast("اكتب العنوان والنص", "error"); return; }
          if (audienceType.value === "user" && userInput.value.trim().length < 30) { toast("معرّف المستخدم مش صحيح. لازم ٣٦ حرف.", "error"); return; }
          if (audienceType.value === "test" && testPicked.size === 0) { toast("اختار حساب اختباري واحد على الأقل", "error"); return; }
          sendBtn.disabled = true;
          try {
            const res = await rpc(RPCS.notify, {
              p_audience: buildAudience(),
              p_title: title.value.trim(),
              p_body: body.value.trim(),
              p_reason: reason.value.trim() || null,
            });
            toast(`اتبعت — ${num(res?.sent ?? res?.count ?? 0)} إشعار`, "ok");
            title.value = ""; body.value = "";
          } catch (e) { toast(e.message, "error", 7000); }
          finally { sendBtn.disabled = false; }
        },
      }, "إرسال");

      box.replaceChildren(h("div", { class: "stack" },
        sectionCard({
          title: "إشعار جديد",
          subtitle: "إرسال لجمهور محدد. الإرسال للكل محتاج موافقة مدير النظام.",
          body: h("div", { class: "card__body" },
            h("div", { class: "grid grid--2" },
              field("المستهدفون", audienceType),
              extra),
            field("العنوان", title),
            field("النص", body),
            h("div", { class: "grid grid--2" },
              field("لينك", link, "اختياري — بيفتح شاشة معيّنة في التطبيق."),
              field("السبب", reason, "بيتحفظ في سجل التدقيق.")),
            h("div", { class: "row", style: { marginTop: "6px" } }, sendBtn)),
        }),
      ));
    }

    /* ---------- القوالب ---------- */
    async function renderTemplates() {
      kpiBox.replaceChildren();
      let rows = [], loadErr = null;
      try { rows = asArray(await rpc(RPCS.templates, {}), ["templates"]); } catch (e) { loadErr = e; }
      box.replaceChildren(sectionCard({
        title: "قوالب الإشعارات",
        subtitle: "كل حدث ليه قالب ثابت. الباك اند بيستخدمه وقت الحدث.",
        body: table({
          head: ["الكود", "العنوان", "النص", "الحالة", ""],
          rows: rows.map((t) => h("tr", {},
            h("td", { dir: "ltr" }, h("b", {}, t.code || "—")),
            h("td", {}, t.title || "—"),
            h("td", { class: "small muted" }, (t.body || "").slice(0, 60)),
            h("td", {}, t.is_active === false ? h("span", { class: "pill pill--gray" }, "موقوف") : h("span", { class: "pill pill--green" }, "شغال")),
            h("td", {}, h("button", { class: "btn btn--ghost btn--sm", onclick: () => editTemplate(t) }, "تعديل")))),
          empty: loadErr ? failureBody(loadErr, "cms.write", "قوالب الإشعارات مش بتتحمّل للحساب ده.") : "مفيش قوالب معرّفة لسه",
        }),
      }));
    }

    function editTemplate(t) {
      const code = input({ value: t.code || "", dir: "ltr", placeholder: "order_created" });
      const title = input({ value: t.title || "" });
      const body = textarea({ value: t.body || "", rows: 5 });
      const active = h("input", { type: "checkbox", checked: t.is_active !== false });
      const reason = input({ placeholder: "سبب التعديل (سجل التدقيق)" });
      const m = modal({
        title: `قالب: ${t.code || "—"}`,
        body: h("div", {},
          field("الكود", code, "ثابت — الباك اند بينادي القالب بالكود ده."),
          field("العنوان", title),
          field("النص", body, "المتغيّرات زي {name} بتتحوّل وقت الإرسال."),
          h("label", { class: "row", style: { gap: "8px", margin: "8px 0" } }, active, "القالب شغال"),
          field("السبب", reason)),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            try {
              if (!code.value.trim()) { toast("اكتب كود القالب.", "error"); return; }
              await rpc(RPCS.templateSave, {
                p: {
                  code: code.value.trim(),
                  title: title.value.trim(),
                  body: body.value.trim(),
                  kind: t.kind || "admin",
                  is_active: active.checked,
                },
                p_reason: reason.value.trim() || "تعديل قالب إشعار من لوحة الإدارة",
              });
              toast("القالب اتحفظ", "ok"); m.close(); renderTab();
            } catch (e) { toast(e.message, "error", 7000); }
          },
        }, "حفظ")],
      });
    }

    /* ---------- صفحات المحتوى ---------- */
    async function renderPages() {
      kpiBox.replaceChildren();
      let rows = [], loadErr = null;
      try { rows = asArray(await rpc(RPCS.cmsPages, {}), ["pages"]); } catch (e) { loadErr = e; }
      box.replaceChildren(sectionCard({
        title: "صفحات المحتوى",
        subtitle: "شروط، سياسات، من نحن، مساعدة — بتظهر جوه التطبيق",
        actions: h("button", { class: "btn btn--primary btn--sm", onclick: () => editPage(null) }, "+ صفحة"),
        body: table({
          head: ["الصفحة", "الرابط", "الحالة", "آخر تحديث", ""],
          rows: rows.map((p) => h("tr", {},
            h("td", {}, h("b", {}, p.title_ar || p.title || "—")),
            h("td", { dir: "ltr", class: "small muted" }, p.slug || "—"),
            h("td", {}, (p.status || (p.is_published ? "published" : "draft")) === "published" ? h("span", { class: "pill pill--green" }, "منشورة") : h("span", { class: "pill pill--amber" }, "مسودة")),
            h("td", { class: "small muted" }, p.updated_at ? date(p.updated_at) : "—"),
            h("td", {}, h("button", { class: "btn btn--ghost btn--sm", onclick: () => editPage(p) }, "تعديل")))),
          empty: loadErr ? failureBody(loadErr, "cms.write", "صفحات المحتوى مش بتتحمّل للحساب ده.") : "مفيش صفحات لسه",
        }),
      }));
    }

    function editPage(p) {
      const slug = input({ value: p?.slug || "", dir: "ltr", placeholder: "terms" });
      const title = input({ value: p?.title_ar || p?.title || "" });
      const body = textarea({ value: p?.body || p?.content || "", rows: 8 });
      const published = h("input", { type: "checkbox", checked: (p?.status || (p?.is_published ? "published" : "draft")) === "published" });
      const publishAt = input({ type: "datetime-local", value: p?.publish_at ? String(p.publish_at).slice(0, 16) : "" });
      const reason = input({ placeholder: "سبب التعديل (سجل التدقيق)" });
      const m = modal({
        title: p ? "تعديل صفحة" : "صفحة جديدة",
        body: h("div", {},
          h("div", { class: "grid grid--2" }, field("الرابط في المتصفح", slug, "إلزامي — بالإنجليزي من غير مسافات."), field("جدولة النشر", publishAt, "اختياري — فاضية معناها نشر فوري.")),
          field("العنوان", title),
          field("المحتوى", body),
          h("label", { class: "row", style: { gap: "8px", margin: "8px 0" } }, published, "منشورة"),
          field("السبب", reason)),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            if (!slug.value.trim() || !title.value.trim()) { toast("اكتب الرابط والعنوان.", "error"); return; }
            try {
              await rpc(RPCS.cmsPageSave, {
                p: {
                  ...(p?.id ? { id: p.id } : {}),
                  slug: slug.value.trim(),
                  title_ar: title.value.trim(),
                  body: body.value,
                  locale: "ar",
                  status: published.checked ? "published" : "draft",
                  publish_at: publishAt.value ? new Date(publishAt.value).toISOString() : "",
                },
                p_reason: reason.value.trim() || "تعديل صفحة محتوى من لوحة الإدارة",
              });
              toast("الصفحة اتحفظت", "ok"); m.close(); renderTab();
            } catch (e) { toast(e.message, "error", 7000); }
          },
        }, "حفظ")],
      });
    }

    /* ---------- البانرات ---------- */
    async function renderBanners() {
      kpiBox.replaceChildren();
      let rows = [], loadErr = null;
      try { rows = asArray(await rpc(RPCS.banners, {}), ["banners"]); } catch (e) { loadErr = e; }
      box.replaceChildren(sectionCard({
        title: "بانرات الصفحة الرئيسية",
        subtitle: "البانر بيظهر في التطبيق بالصورة واللينك اللي تحدده",
        actions: h("button", { class: "btn btn--primary btn--sm", onclick: () => editBanner(null) }, "+ بانر"),
        body: table({
          head: ["العنوان", "الصورة", "الحالة", "الترتيب", ""],
          rows: rows.map((b) => h("tr", {},
            h("td", {}, h("b", {}, b.title || "—"), b.subtitle ? h("small", { class: "small muted" }, b.subtitle) : null),
            h("td", { class: "small muted", dir: "ltr" }, (b.image_path || b.image_url) ? String(b.image_path || b.image_url).slice(-28) : "—"),
            h("td", {}, b.is_active === false ? h("span", { class: "pill pill--gray" }, "موقوف") : h("span", { class: "pill pill--green" }, "ظاهر")),
            h("td", { class: "num" }, num(b.sort ?? 0)),
            h("td", {}, h("button", { class: "btn btn--ghost btn--sm", onclick: () => editBanner(b) }, "تعديل")))),
          empty: loadErr ? failureBody(loadErr, "cms.write", "البانرات مش بتتحمّل للحساب ده.") : "مفيش بانرات لسه",
        }),
      }));
    }

    function editBanner(b) {
      const title = input({ value: b?.title || "" });
      const subtitle = input({ value: b?.subtitle || "" });
      const image = input({ value: b?.image_path || b?.image_url || "", dir: "ltr", placeholder: "banners/home-1.jpg" });
      const link = input({ value: b?.link || b?.link_url || "", dir: "ltr", placeholder: "app://orders" });
      const sort = input({ type: "number", value: b?.sort ?? 10, dir: "ltr" });
      const active = h("input", { type: "checkbox", checked: b ? b.is_active !== false : true });
      const reason = input({ placeholder: "سبب التعديل" });
      const m = modal({
        title: b ? "تعديل بانر" : "بانر جديد",
        body: h("div", {},
          field("العنوان", title),
          field("العنوان الفرعي", subtitle),
          field("مسار الصورة", image, "مسار الملف في التخزين (مش رابط كامل). الرفع نفسه من النظام."),
          field("اللينك", link),
          h("div", { class: "grid grid--2" }, field("الترتيب", sort),
            h("label", { class: "row", style: { gap: "8px", marginTop: "22px" } }, active, "ظاهر")),
          field("السبب", reason)),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            if (!title.value.trim()) { toast("اكتب عنوان البانر.", "error"); return; }
            try {
              await rpc(RPCS.bannerSave, {
                p: {
                  ...(b?.id ? { id: b.id } : {}),
                  title: title.value.trim(),
                  image_path: image.value.trim() || null,
                  link: link.value.trim() || null,
                  placement: b?.placement || "home_top",
                  is_active: active.checked,
                  sort: Number(sort.value) || 10,
                },
                p_reason: reason.value.trim() || "تعديل بانر من لوحة الإدارة",
              });
              toast("البانر اتحفظ", "ok"); m.close(); renderTab();
            } catch (e) { toast(e.message, "error", 7000); }
          },
        }, "حفظ")],
      });
    }

    /* ---------- الأسئلة الشائعة ---------- */
    async function renderFaqs() {
      kpiBox.replaceChildren();
      let rows = [], loadErr = null;
      try { rows = asArray(await rpc(RPCS.faqs, {}), ["faqs"]); } catch (e) { loadErr = e; }
      box.replaceChildren(sectionCard({
        title: "الأسئلة الشائعة",
        subtitle: "بتظهر في شاشة المساعدة جوه التطبيق",
        actions: h("button", { class: "btn btn--primary btn--sm", onclick: () => editFaq(null) }, "+ سؤال"),
        body: table({
          head: ["السؤال", "الجواب", "الحالة", ""],
          rows: rows.map((q) => h("tr", {},
            h("td", {}, h("b", {}, q.question_ar || q.question || "—")),
            h("td", { class: "small muted" }, (q.answer_ar || q.answer || "").slice(0, 70)),
            h("td", {}, q.is_active === false ? h("span", { class: "pill pill--gray" }, "موقوف") : h("span", { class: "pill pill--green" }, "ظاهر")),
            h("td", {}, h("button", { class: "btn btn--ghost btn--sm", onclick: () => editFaq(q) }, "تعديل")))),
          empty: loadErr ? failureBody(loadErr, "cms.write", "الأسئلة الشائعة مش بتتحمّل للحساب ده.") : "مفيش أسئلة لسه",
        }),
      }));
    }

    function editFaq(q) {
      const question = input({ value: q?.question_ar || q?.question || "" });
      const answer = textarea({ value: q?.answer_ar || q?.answer || "", rows: 4 });
      const sort = input({ type: "number", value: q?.sort ?? 10, dir: "ltr" });
      const active = h("input", { type: "checkbox", checked: q ? q.is_active !== false : true });
      const reason = input({ placeholder: "سبب التعديل" });
      const m = modal({
        title: q ? "تعديل سؤال" : "سؤال جديد",
        body: h("div", {},
          field("السؤال", question),
          field("الجواب", answer),
          h("div", { class: "grid grid--2" }, field("الترتيب", sort),
            h("label", { class: "row", style: { gap: "8px", marginTop: "22px" } }, active, "ظاهر")),
          field("السبب", reason)),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            if (!question.value.trim() || !answer.value.trim()) { toast("اكتب السؤال والجواب.", "error"); return; }
            try {
              await rpc(RPCS.faqSave, {
                p: {
                  ...(q?.id ? { id: q.id } : {}),
                  question_ar: question.value.trim(),
                  answer_ar: answer.value.trim(),
                  category: q?.category || null,
                  sort: Number(sort.value) || 10,
                  is_active: active.checked,
                },
                p_reason: reason.value.trim() || "تعديل سؤال شائع من لوحة الإدارة",
              });
              toast("السؤال اتحفظ", "ok"); m.close(); renderTab();
            } catch (e) { toast(e.message, "error", 7000); }
          },
        }, "حفظ")],
      });
    }

    /* ---------- مفاتيح الميزات ---------- */
    async function renderFlags() {
      kpiBox.replaceChildren();
      let rows = [], loadErr = null;
      try { rows = asArray(await rpc(RPCS.featureFlags, {}), ["flags"]); } catch (e) { loadErr = e; }
      const FLAG_AR = {
        marketplace_enabled: "السوق المفتوح (عروض المزوّدين)",
        community_events: "فعاليات المجتمع",
        job_listings: "فرص العمل",
        referrals: "الإحالات",
        live_location: "تتبع الموقع المباشر",
        chat: "المحادثة",
      };
      box.replaceChildren(sectionCard({
        title: "مفاتيح الميزات",
        subtitle: "تشغيل/إيقاف ميزة في التطبيق من غير نشر نسخة جديدة",
        body: rows.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {}, h("th", {}, "الميزة"), h("th", {}, "الكود"), h("th", {}, "الحالة"), h("th", {}, ""))),
              h("tbody", {}, ...rows.map((f) => h("tr", {},
                h("td", {}, h("b", {}, FLAG_AR[f.key] || f.key)),
                h("td", { dir: "ltr", class: "small muted" }, f.key),
                h("td", {}, f.is_enabled ? h("span", { class: "pill pill--green" }, "شغالة") : h("span", { class: "pill pill--gray" }, "مقفولة")),
                h("td", {}, h("button", {
                  class: f.is_enabled ? "btn btn--ghost btn--sm" : "btn btn--primary btn--sm",
                  onclick: async () => {
                    const why = prompt("سبب تغيير السويتش (إلزامي):", "");
                    if (!why || why.trim().length < 3) { toast("اكتب سبب التغيير.", "error"); return; }
                    try {
                      await rpc(RPCS.featureFlagSet, { p_key: f.key, p_enabled: !f.is_enabled, p_reason: why.trim() });
                      toast("المفتاح اتحدّث", "ok"); renderTab();
                    } catch (e) { toast(e.message, "error", 7000); }
                  },
                }, f.is_enabled ? "إيقاف" : "تشغيل")))))))
          : loadErr
            ? failureBody(loadErr, "cms.write", "مفاتيح الميزات مش بتتحمّل للحساب ده.")
            : h("div", { class: "card__body" }, emptyState({ icon: "grid", title: "مفيش مفاتيح تشغيل · ضيف أول مفتاح عشان تشغّل ميزة من غير نشر نسخة." })),
      }));
    }

    async function renderTab() {
      box.replaceChildren(h("div", { class: "skel skel--row", style: { height: "120px" } }));
      try {
        if (tab === "send") await renderSend();
        else if (tab === "templates") await renderTemplates();
        else if (tab === "pages") await renderPages();
        else if (tab === "banners") await renderBanners();
        else if (tab === "faqs") await renderFaqs();
        else await renderFlags();
      } catch (e) { box.replaceChildren(errorState(e, renderTab)); }
    }

    await renderTab();
    return h("div", { class: "stack" }, kpiBox, tabBar, box);
  },
};
