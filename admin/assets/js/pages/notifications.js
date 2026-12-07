/* الإشعارات: إرسال إشعارات للمستخدمين من السيرفر، ومتابعة سجل الإرسال */
import { rpc } from "../lib/api.js";
import { h, pill, toast, confirmDialog, field, input, selectEl, textarea, table, emptyState, errorState } from "../lib/ui.js";
import { sectionCard, kpiCard } from "../lib/parts.js";
import { date, num } from "../lib/format.js";
import { can } from "../lib/me.js";
import { recordSoftFailure } from "../lib/soft.js";

/* ===== مكان واحد للاستدعاء =====
   أي تغيير في توقيع الدالة يتعدّل هنا بس.
   svc_admin_send_push(p_title text, p_body text, p_audience jsonb, p_category text) → {ok, log_id, category, targeted, queued} */
const PUSH = {
  fn: "svc_admin_send_push",
  body: ({ title, body, audience, category }) => ({
    p_title: title,
    p_body: body,
    p_audience: audience,
    p_category: category,
  }),
};
const LIST_FN = "svc_admin_push_list";

const CATEGORIES = [
  { value: "orders", label: "تحديثات الطلبات" },
  { value: "offers", label: "العروض الجديدة" },
  { value: "messages", label: "الرسايل" },
  { value: "community", label: "أخبار البلد والتنبيهات" },
  { value: "marketing", label: "عروض وخصومات" },
];
const CAT_LABEL = Object.fromEntries(CATEGORIES.map((c) => [c.value, c.label]));

const STATUS_MAP = {
  sent: { label: "اتبعت", tone: "green" },
  queued: { label: "في الطابور", tone: "amber" },
  pending: { label: "مستني", tone: "amber" },
  skipped: { label: "متخطّي", tone: "gray" },
  failed: { label: "فشل", tone: "red" },
  error: { label: "خطأ", tone: "red" },
};

const AUDIENCES = [
  { value: "all", label: "الكل" },
  { value: "role", label: "حسب الدور" },
  { value: "area", label: "حسب المنطقة" },
  { value: "user", label: "مستخدم معيّن" },
];

function areaOptions(places) {
  const out = [];
  for (const gov of places || []) {
    for (const a of gov.areas || []) out.push({ value: a.id, label: `${a.name_ar || a.name || "منطقة"} — ${gov.name_ar || gov.name || ""}` });
  }
  return out;
}

export default {
  id: "notifications",
  title: "الإشعارات",
  subtitle: "إرسال إشعارات للمستخدمين ومتابعة سجل الإرسال",

  async render({ state }) {
    const root = h("div", { class: "stack" });

    /* ---------- حالة النموذج ---------- */
    const form = {
      title: "",
      body: "",
      audience: "all",
      role: "customer",
      area_id: "",
      user: null,
      category: "orders",
    };

    /* ---------- عناصر النموذج ---------- */
    const titleInput = input({ placeholder: "عنوان الإشعار — قصير وواضح", maxlength: "70" });
    const bodyInput = textarea({ placeholder: "نص الإشعار — سطرين بالكتير", rows: 3, maxlength: "180" });
    const counter = h("span", { class: "small muted" }, "٠/٧٠ · ٠/١٨٠");

    const audienceSel = selectEl(AUDIENCES, { value: "all" });
    const roleSel = selectEl([
      { value: "customer", label: "العملاء" },
      { value: "provider", label: "المزوّدون" },
    ]);
    const areaSel = selectEl([{ value: "", label: "بنجيب المناطق…" }]);
    const userSearch = input({ placeholder: "دوّر بالاسم أو الموبايل", dir: "rtl" });
    const userResults = h("div", { class: "picker" });
    const pickedUserBox = h("div", { class: "picker__picked" });
    const categorySel = selectEl(CATEGORIES, { value: "orders" });
    const audienceExtra = h("div", {});

    /* ---------- معاينة الموبايل ---------- */
    const pvTitle = h("b", { class: "pushCard__title" }, "عنوان الإشعار");
    const pvBody = h("p", { class: "pushCard__body" }, "نص الإشعار هيظهر هنا زي ما المستخدم هيشوفه على موبايله.");
    const pvCat = h("span", { class: "pushCard__cat" }, CAT_LABEL.orders);
    const preview = h("div", { class: "phonePreview" },
      h("div", { class: "phonePreview__notch" }),
      h("div", { class: "phonePreview__screen" },
        h("div", { class: "phonePreview__status" }, h("span", {}, "٩:٤١"), h("span", {}, "▮▮▮")),
        h("div", { class: "phonePreview__app" }, h("span", { class: "pushCard__logo", html: "ش" }), h("span", {}, "شغل البلد")),
        h("div", { class: "pushCard" },
          h("div", { class: "pushCard__head" },
            h("span", { class: "pushCard__icon", html: "🔔" }),
            h("span", { class: "pushCard__app" }, "شغل البلد"),
            h("span", { class: "pushCard__time" }, "الآن")),
          pvTitle,
          pvBody,
          h("div", { class: "pushCard__foot" }, pvCat)),
        h("div", { class: "phonePreview__hint" }, "شكل الإشعار على الموبايل")),
      h("span", { class: "small muted" }, "معاينة تقريبية — الشكل النهائي بيتحدد من التطبيق."));

    const syncPreview = () => {
      pvTitle.textContent = titleInput.value.trim() || "عنوان الإشعار";
      pvBody.textContent = bodyInput.value.trim() || "نص الإشعار هيظهر هنا زي ما المستخدم هيشوفه على موبايله.";
      pvCat.textContent = CAT_LABEL[categorySel.value] || "—";
      counter.textContent = `${num(titleInput.value.length)}/٧٠ · ${num(bodyInput.value.length)}/١٨٠`;
      form.title = titleInput.value;
      form.body = bodyInput.value;
    };
    titleInput.addEventListener("input", syncPreview);
    bodyInput.addEventListener("input", syncPreview);
    categorySel.addEventListener("change", syncPreview);

    /* ---------- الجمهور ---------- */
    const syncAudience = () => {
      form.audience = audienceSel.value;
      audienceExtra.replaceChildren();
      if (audienceSel.value === "role") {
        form.role = roleSel.value;
        audienceExtra.append(field("الدور", roleSel, "عميل أو مزوّد — الإدارة مش بتستقبل إشعارات."));
      } else if (audienceSel.value === "area") {
        form.area_id = areaSel.value;
        audienceExtra.append(field("المنطقة", areaSel, "الإشعار بيروح للمستخدمين المسجّلين في المنطقة دي."));
      } else if (audienceSel.value === "user") {
        audienceExtra.append(
          field("ابحث عن المستخدم", userSearch, "اكتب حرفين على الأقل."),
          pickedUserBox,
          userResults);
      } else {
        audienceExtra.append(h("p", { class: "small muted", style: { margin: "0" } }, "الإشعار بيروح لكل المستخدمين المسجّلين — بيتطلب تأكيد قبل الإرسال."));
      }
    };
    audienceSel.addEventListener("change", syncAudience);
    roleSel.addEventListener("change", () => { form.role = roleSel.value; });

    /* بحث المستخدم */
    let searchTimer = null;
    let searchSeq = 0;
    userSearch.addEventListener("input", () => {
      clearTimeout(searchTimer);
      const q = userSearch.value.trim();
      if (q.length < 2) { userResults.replaceChildren(); return; }
      searchTimer = setTimeout(async () => {
        const seq = ++searchSeq;
        userResults.replaceChildren(h("p", { class: "small muted" }, "بندوّر…"));
        try {
          const rows = await rpc("svc_admin_users", { p_limit: 8, p_offset: 0, p_q: q, p_role: null });
          if (seq !== searchSeq) return;
          const list = Array.isArray(rows) ? rows : [];
          if (!list.length) { userResults.replaceChildren(h("p", { class: "small muted" }, "مفيش نتائج.")); return; }
          userResults.replaceChildren(...list.map((u) => h("button", {
            type: "button",
            class: "picker__item",
            onclick: () => {
              form.user = { user_id: u.user_id, name: u.full_name || "بدون اسم", phone: u.phone || "" };
              pickedUserBox.replaceChildren(h("div", { class: "picker__chip" },
                h("b", {}, form.user.name),
                h("span", { class: "small muted", dir: "ltr" }, form.user.phone),
                h("button", { type: "button", class: "iconbtn", onclick: () => { form.user = null; pickedUserBox.replaceChildren(); } }, "✕")));
              userResults.replaceChildren();
              userSearch.value = "";
            },
          }, h("b", {}, u.full_name || "بدون اسم"), h("span", { class: "small muted", dir: "ltr" }, u.phone || ""),
            u.is_test ? pill("test", { test: { label: "اختباري", tone: "gray" } }) : null)));
        } catch (e) {
          if (seq !== searchSeq) return;
          userResults.replaceChildren(h("p", { class: "small muted" }, "مش قادر أجيب المستخدمين دلوقتي."));
        }
      }, 320);
    });

    /* ---------- عدّاد المستهدفين + تأكيد ---------- */
    async function estimateTargets() {
      try {
        if (form.audience === "user") return form.user ? 1 : 0;
        if (form.audience === "role") {
          const role = form.role === "provider" ? "provider" : "resident";
          const rows = await rpc("svc_admin_users", { p_limit: 500, p_offset: 0, p_q: "", p_role: role });
          return Array.isArray(rows) ? rows.length : null;
        }
      } catch (e) { recordSoftFailure(e); return null; }
      return null;
    }

    function buildAudience() {
      if (form.audience === "role") return { type: "role", role: form.role === "provider" ? "provider" : "customer" };
      if (form.audience === "area") return { type: "area", area_id: form.area_id };
      if (form.audience === "user") return { type: "user", user_id: form.user?.user_id || "" };
      return { type: "all" };
    }

    /* ---------- زر الإرسال ---------- */
    const allowed = can("notifications.send");
    const sendBtn = h("button", { class: "btn btn--primary", type: "button" }, "إرسال الإشعار");
    if (!allowed) {
      sendBtn.disabled = true;
      sendBtn.title = "صلاحيتك مالهاش إرسال إشعارات";
    }
    sendBtn.addEventListener("click", async () => {
      const title = titleInput.value.trim();
      const body = bodyInput.value.trim();
      if (title.length < 2) { toast("اكتب عنوان الإشعار", "error"); titleInput.focus(); return; }
      if (body.length < 2) { toast("اكتب نص الإشعار", "error"); bodyInput.focus(); return; }
      if (form.audience === "area" && !form.area_id) { toast("اختار المنطقة", "error"); return; }
      if (form.audience === "user" && !form.user) { toast("اختار مستخدم", "error"); return; }

      sendBtn.disabled = true;
      const est = await estimateTargets();
      sendBtn.disabled = false;

      const needsConfirm = form.audience === "all" || est === null || est > 50;
      if (needsConfirm) {
        const countText = form.audience === "all"
          ? "كل المستخدمين المسجّلين (العدد بيتحدد على السيرفر)"
          : est === null ? "عدد المستهدفين مش معروف قبل الإرسال" : `${num(est)} مستخدم`;
        const ok = await confirmDialog({
          title: "تأكيد إرسال جماعي",
          message: `الإشعار «${title}» هيتبعت لـ${countText} في فئة «${CAT_LABEL[categorySel.value]}». مفيش تراجع بعد الإرسال.`,
          confirmText: "أيوه، ابعت",
          danger: true,
        });
        if (!ok) return;
      }

      sendBtn.disabled = true;
      const oldText = sendBtn.textContent;
      sendBtn.textContent = "بنبعت…";
      try {
        const payload = PUSH.body({ title, body, audience: buildAudience(), category: categorySel.value });
        const res = await rpc(PUSH.fn, payload);
        const targeted = res?.targeted ?? 0;
        const queued = res?.queued ?? 0;
        toast(`اتبعت — ${num(targeted)} مستهدف، ${num(queued)} في الطابور`, "ok", 6000);
        titleInput.value = "";
        bodyInput.value = "";
        syncPreview();
        await loadLog();
      } catch (e) {
        toast(e?.message || "الإرسال فشل", "error", 8000);
      } finally {
        sendBtn.disabled = !allowed;
        sendBtn.textContent = oldText;
      }
    });

    /* ---------- السجل ---------- */
    const logBody = h("div", {});
    const logKpis = h("div", { class: "grid grid--4" });

    function logTable(items) {
      return table({
        columns: [
          { label: "التاريخ", render: (r) => h("span", { class: "nowrap" }, date(r.created_at)) },
          { label: "العنوان", render: (r) => h("div", {}, h("b", {}, r.title || "—"), r.last_error ? h("div", { class: "small muted" }, r.last_error) : null) },
          { label: "النوع", render: (r) => h("span", { class: "small muted" }, r.kind || "—") },
          { label: "الحالة", render: (r) => pill(r.status, STATUS_MAP) },
          { label: "أجهزة", align: "end", render: (r) => num(r.devices ?? 0) },
          { label: "محاولات", align: "end", render: (r) => num(r.attempts ?? 0) },
          { label: "أُرسل", render: (r) => h("span", { class: "nowrap small muted" }, r.sent_at ? date(r.sent_at) : "—") },
          { label: "", render: (r) => (r.is_test ? pill("test", { test: { label: "اختباري", tone: "gray" } }) : null) },
        ],
        rows: items,
        rowKey: "id",
        empty: emptyState({ icon: "megaphone", title: "مفيش إرسال لسه", text: "أول إشعار بيتبعت من فوق هيظهر هنا." }),
      });
    }

    async function loadLog() {
      logBody.replaceChildren(h("div", { class: "skel skel--row", style: { height: "120px" } }));
      try {
        const res = await rpc(LIST_FN, {});
        const items = Array.isArray(res) ? res : (res?.items || []);
        const sorted = items.slice().sort((a, b) => String(b.created_at || "").localeCompare(String(a.created_at || "")));
        const sent = sorted.filter((x) => x.status === "sent").length;
        const failed = sorted.filter((x) => x.status === "failed" || x.status === "error").length;
        const devices = sorted.reduce((s, x) => s + (Number(x.devices) || 0), 0);
        logKpis.replaceChildren(
          kpiCard({ label: "إجمالي الصفوف", value: num(sorted.length), icon: "megaphone", tone: "" }),
          kpiCard({ label: "اتبعت", value: num(sent), icon: "check", tone: "green" }),
          kpiCard({ label: "فشل", value: num(failed), icon: "alert", tone: failed ? "red" : "" }),
          kpiCard({ label: "أجهزة مستهدفة", value: num(devices), icon: "users", tone: "" }),
        );
        logBody.replaceChildren(logTable(sorted.slice(0, 100)));
      } catch (e) {
        logKpis.replaceChildren();
        logBody.replaceChildren(errorState(e, loadLog));
      }
    }

    /* ---------- تركيب الصفحة ---------- */
    const refreshLogBtn = h("button", { class: "btn btn--ghost btn--sm", type: "button", onclick: () => loadLog() }, "تحديث");
    const formCard = sectionCard({
      title: "إشعار جديد",
      subtitle: "الإرسال بيمر على السيرفر — مفيش أي مفاتيح إشعارات في المتصفح",
      actions: [counter],
      body: h("div", { class: "card__body stack" },
        h("div", { class: "grid grid--2" },
          field("الجمهور", audienceSel),
          field("الفئة", categorySel, "اللي بيظهر للمستخدم في التطبيق")),
        audienceExtra,
        field("العنوان", titleInput),
        field("النص", bodyInput)),
      foot: h("div", { class: "card__foot row", style: { justifyContent: "flex-end", gap: "10px" } }, sendBtn),
    });

    const previewCard = sectionCard({
      title: "معاينة",
      subtitle: "زي ما هيبان في مركز الإشعارات على الموبايل",
      body: h("div", { class: "card__body" }, preview),
    });

    const logCard = sectionCard({
      title: "سجل الإرسال",
      subtitle: "من svc_admin_push_list — بيرجّع صفوف الطابور (النوع والحالة والأجهزة). مفيش فيه مين بعت ولا الجمهور ولا عدد المستهدفين لسه.",
      actions: [refreshLogBtn],
      body: logBody,
    });
    logCard.classList.add("pushLog");

    root.append(
      h("div", { class: "grid grid--2" }, formCard, previewCard),
      h("div", {}, logKpis),
      logCard,
    );

    /* ---------- تحميل المناطق ---------- */
    (async () => {
      try {
        const places = await rpc("svc_admin_places", {});
        const opts = areaOptions(places);
        if (!opts.length) { areaSel.replaceChildren(h("option", { value: "" }, "مفيش مناطق")); return; }
        areaSel.replaceChildren(...opts.map((o) => h("option", { value: o.value }, o.label)));
        form.area_id = areaSel.value;
      } catch (e) {
        areaSel.replaceChildren(h("option", { value: "" }, "مش قادر أجيب المناطق"));
      }
    })();

    syncAudience();
    syncPreview();
    loadLog();

    return root;
  },
};
