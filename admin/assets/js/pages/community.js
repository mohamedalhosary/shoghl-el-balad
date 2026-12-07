/* المجتمع المحلي: أخبار وإعلانات وفعاليات + فرص العمل */
import { RPCS, TABLES } from "../config.js";
import { rpc, rpcAny, select } from "../lib/api.js";
import { h, pill, emptyState, toast, modal, field, input, textarea, selectEl, errorState, confirmDialog, clear } from "../lib/ui.js";
import { sectionCard } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { date, num } from "../lib/format.js";
import { loadCatalog, loadPlaces, allServices, allVillages, areaName, villageName } from "../lib/refs.js";
import { can } from "../lib/me.js";
import { permissionState } from "../lib/parts.js";
import { softData, recordSoftFailure } from "../lib/soft.js";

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

/* مفاتيح فرصة العمل — مطابقة لتوقيع svc_admin_job_listing_save(p jsonb) */
const JOB_KEYS = {
  title: "title",
  employer: "employer_name",
  contact: "contact",
  description: "description",
  wage: "wage",
  wageUnit: "wage_unit",
  village: "village_id",
  workDate: "work_date",
  seats: "seats",
  expiresAt: "expires_at",
  status: "status",
  isTest: "is_test",
};

/* حالات فرص العمل في svc_job_listings */
const LISTING_STATUS = {
  pending_review: { label: "بانتظار المراجعة", tone: "amber" },
  published: { label: "منشورة", tone: "green" },
  rejected: { label: "مرفوضة", tone: "red" },
  closed: { label: "مقفولة", tone: "gray" },
  expired: { label: "منتهية", tone: "gray" },
  draft: { label: "مسودة", tone: "gray" },
};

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
  subtitle: "أخبار وإعلانات وفعاليات وفرص عمل، بمراجعة قبل النشر.",
  async render() {
    if (!can("community.read")) return permissionState("community.read", { title: "المجتمع المحلي مقفول عليك" });
    let view = "posts";
    let postFilter = "all";
    const box = h("div");

    async function loadPosts() {
      const res = await rpcAny([RPCS.localPostsV2, RPCS.localPosts], { p_status: "all", p_limit: 200, p_offset: 0 });
      if (!res.ok) throw res.error || new Error("تعذّر تحميل المنشورات");
      return asArray(res.data, ["posts"]);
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
              toast("اتحدّث", "ok"); m.close(); render();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, L.btn)],
      });
    }

    async function newPost(row = null) {
      /* قايمة المنشورات مبتجيبش النص ولا المركز ولا is_test — بنقرا الصف كامل من الجدول (قراءة بس) */
      if (row?.id && (row.body === undefined || row.area_id === undefined || row.is_test === undefined)) {
        try {
          const { rows } = await select(TABLES.localPosts, {
            columns: "id,title,body,kind,status,area_id,village_id,is_test,publish_at",
            filters: { id: "eq." + row.id },
            limit: 1,
          });
          if (rows[0]) row = { ...row, ...rows[0] };
        } catch (e) { recordSoftFailure(e); }
      }
      const places = await softData(loadPlaces(), null);
      const areas = asArray(places?.areas, ["areas"]);
      const villagesAll = asArray(places?.villages, ["villages"]);
      const rowVillage = row?.village_id ? villagesAll.find((v) => v.id === row.village_id) : null;
      const startArea = row?.area_id || rowVillage?.area_id || "";

      const title = input({ value: row?.title || "", placeholder: "عنوان الخبر أو الإعلان", required: true });
      const body = textarea({ placeholder: "النص…", rows: 6 });
      body.value = row?.body || "";
      const kind = selectEl(KINDS.map((k) => ({ value: k.key, label: k.label, selected: k.key === row?.kind })));
      const areaSel = selectEl([
        { value: "", label: "— اختار المركز —" },
        ...areas.map((a) => ({ value: a.id, label: a.name_ar || a.name, selected: a.id === startArea })),
      ]);
      const villageSel = selectEl([{ value: "", label: "كل قرى المركز" }]);
      const fillVillages = () => {
        const list = villagesAll.filter((v) => !areaSel.value || v.area_id === areaSel.value);
        clear(villageSel);
        villageSel.append(h("option", { value: "" }, "كل قرى المركز"));
        for (const v of list) villageSel.append(h("option", { value: v.id, selected: v.id === row?.village_id }, v.name_ar || v.name));
      };
      areaSel.addEventListener("change", fillVillages);
      fillVillages();

      const isTest = h("input", { type: "checkbox", checked: row ? !!row.is_test : true });
      const publishAt = h("input", { type: "datetime-local", class: "input", "aria-label": "موعد النشر" });
      const hint = h("div", { class: "small muted", style: { marginTop: "6px" } },
        "لو حددت موعد، المنشور بيفضل مسودة لحد ما الموعد يجي والباك اند ينشره.");

      const payload = (status) => ({
        ...(row?.id ? { id: row.id } : {}),
        title: title.value.trim(),
        body: body.value.trim(),
        kind: kind.value,
        status,
        audience_scope: "area",
        ...(areaSel.value ? { area_id: areaSel.value } : {}),
        ...(villageSel.value ? { village_id: villageSel.value } : {}),
        is_test: isTest.checked,
        ...(toIso(publishAt.value) ? { publish_at: toIso(publishAt.value) } : {}),
      });

      const save = async (status, okMsg) => {
        if (!title.value.trim()) { toast("اكتب عنوان المنشور", "error"); return; }
        if (!areaSel.value && !row) { toast("اختار المركز اللي المنشور هيظهر فيه", "error"); return; }
        if (status === "draft" && publishAt.value && !toIso(publishAt.value)) {
          toast("موعد النشر مش صحيح. راجع التاريخ.", "error"); return;
        }
        try {
          const v2 = await rpcAny([RPCS.localPostSaveV2], { p: payload(status), p_reason: null });
          if (!v2.ok) await rpc(RPCS.localPostSave, { p: payload(status) });
          toast(okMsg, "ok"); m.close(); render();
        } catch (e) { toast(e.message, "error", 8000); }
      };

      const m = modal({
        title: row ? "تعديل منشور" : "منشور جديد",
        body: h("div", {},
          field("العنوان", title),
          field("النوع", kind),
          field("النص", body),
          field("المركز", areaSel, row && !startArea ? "السيرفر مش بيرجّع مركز المنشور — لو سيبته فاضي هيفضل زي ما هو." : null),
          field("القرية (اختياري)", villageSel),
          h("label", { class: "row", style: { marginBlock: "6px" } }, isTest, "منشور تجريبي — ميتحسبش في الأرقام ويتشال بضغطة"),
          field("موعد النشر (اختياري)", publishAt),
          hint),
        footer: [
          h("button", {
            class: "btn btn--primary",
            onclick: () => {
              if (!publishAt.value) { toast("حدّد موعد النشر الأول.", "error"); return; }
              save("draft", `المنشور اتحفظ كمسودة وهيتنشر ${date(toIso(publishAt.value), { withTime: true })}`);
            },
          }, "جدولة النشر"),
          h("button", { class: "btn btn--ghost", onclick: () => save(row?.status === "published" ? "published" : "draft", "المنشور اتحفظ كمسودة") }, "حفظ كمسودة"),
          h("button", { class: "btn btn--soft", onclick: () => save("published", "اتنشر") }, "نشر فوري"),
        ],
      });
    }

    function postsTable(allRows, metaById = {}) {
      const meta = (p) => metaById[p.id] || {};
      const isTest = (p) => !!(p.is_test ?? meta(p).is_test);
      const testRows = allRows.filter(isTest);
      const rows = postFilter === "test" ? testRows : allRows;
      const seg = h("div", { class: "seg" },
        h("button", { class: postFilter === "all" ? "is-active" : "", onclick: () => { postFilter = "all"; render(); } }, "كل المنشورات"),
        h("button", { class: postFilter === "test" ? "is-active" : "", onclick: () => { postFilter = "test"; render(); } }, `محتوى تجريبي (${num(testRows.length)})`));
      const purge = h("button", {
        class: "btn btn--danger btn--sm",
        onclick: async () => {
          const target = testRows.filter((p) => p.status !== "archived");
          if (!target.length) { toast("مفيش محتوى تجريبي ظاهر.", "ok"); return; }
          const ok = await confirmDialog({
            title: "أرشفة كل المحتوى التجريبي",
            message: `${num(target.length)} منشور تجريبي هيختفي من التطبيق فورًا. المسح النهائي من القاعدة محتاج دالة مسح من الباك اند.`,
            confirmText: "أرشف الكل",
            danger: true,
          });
          if (!ok) return;
          let done = 0, failed = 0;
          for (const p of target) {
            try { await rpc(RPCS.localPostStatus, { p_id: p.id, p_status: "archived", p_note: "أرشفة محتوى تجريبي" }); done++; }
            catch (e) { recordSoftFailure(e); failed++; }
          }
          toast(`اتأرشف ${num(done)}${failed ? ` — فشل ${num(failed)}` : ""}`, failed ? "error" : "ok", 7000);
          render();
        },
      }, "أرشفة كل المحتوى التجريبي");
      const purgeBtn = h("button", {
        class: "btn btn--danger btn--sm",
        onclick: () => {
          const word = input({ placeholder: "اكتب: مسح", dir: "rtl", autocomplete: "off" });
          const go = h("button", { class: "btn btn--danger", disabled: true }, "امسح نهائيًا");
          const sync = () => { go.disabled = word.value.trim() !== "مسح"; };
          word.addEventListener("input", sync);
          const pm = modal({
            title: "مسح المحتوى التجريبي نهائيًا",
            body: h("div", {},
              h("p", { class: "small muted" },
                "هيتمسح كل المحتوى التجريبي نهائيًا: منشورات وفرص وعروض وغيرها. الإجراء ده للمدير العام بس، ومحتاج تأكيد."),
              h("p", { class: "small", style: { fontWeight: 700 } },
                "مهم: ملفات التخزين (الصور) مش بتتمسح بالدالة — لازم تمسحها من اللوحة بعد كده."),
              h("p", { class: "small muted" },
                "الترتيب الصح: أرشفة الأول (الزرار اللي جنبه) وبعدها المسح النهائي. المسح مش رجوع فيه."),
              field("اكتب كلمة «مسح» عشان الزرار يتفعّل", word)),
            footer: [
              h("button", { class: "btn btn--ghost", onclick: () => pm.close() }, "رجوع"),
              go,
            ],
          });
          go.addEventListener("click", async () => {
            if (word.value.trim() !== "مسح") return;
            go.disabled = true;
            try {
              const res = await rpcAny([RPCS.purgeTestContent], { p_confirm: true, p_dry_run: false });
              if (!res.ok) throw res.error || new Error("الدالة مش متاحة");
              toast("المحتوى التجريبي اتمسح. افتكر تمسح ملفات التخزين من اللوحة.", "ok", 9000);
              pm.close(); render();
            } catch (e) { toast(e.message, "error", 8000); go.disabled = false; }
          });
        },
      }, "مسح المحتوى التجريبي نهائيًا");
      return sectionCard({
        title: "المحتوى المحلي",
        subtitle: `${num(rows.length)} منشور${testRows.length ? ` · ${num(testRows.length)} تجريبي` : ""}`,
        actions: h("div", { class: "row", style: { gap: "8px", flexWrap: "wrap" } },
          seg, purge, purgeBtn,
          h("button", { class: "btn btn--primary btn--sm", onclick: () => newPost(), "aria-label": "إضافة منشور جديد" }, "+ منشور جديد")),
        body: rows.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table table--wide" },
              h("thead", {}, h("tr", {}, h("th", {}, "المنشور"), h("th", { class: "nowrap" }, "النوع"), h("th", { class: "nowrap" }, "المنطقة"), h("th", { class: "nowrap" }, "الحالة"), h("th", { class: "nowrap colPub" }, "النشر"), h("th", { class: "nowrap colViews" }, "مشاهدات"), h("th", { class: "nowrap" }, "التاريخ"), h("th", { class: "nowrap" }, "إجراءات"))),
              h("tbody", {}, ...rows.map((p) => h("tr", {},
                h("td", {}, h("div", { class: "cellMain__text" },
                  h("b", { class: "clamp2" }, p.title || "—", isTest(p) ? h("span", { class: "tag", style: { marginInlineStart: "6px" } }, "تجريبي") : null),
                  h("small", {}, (p.body || "").slice(0, 50)))),
                h("td", { class: "nowrap" }, KINDS.find((k) => k.key === p.kind)?.label || p.kind || "—"),
                h("td", { class: "nowrap" }, p.village_name
                  || ((p.village_id || meta(p).village_id) ? villageName(p.village_id || meta(p).village_id) : null)
                  || p.area_name
                  || ((p.area_id || meta(p).area_id) ? areaName(p.area_id || meta(p).area_id) : null)
                  || "كل المناطق"),
                h("td", { class: "nowrap" }, pill(p.status, { [p.status]: POST_STATUS[p.status] || { label: p.status, tone: "gray" } })),
                h("td", { class: "small nowrap colPub" },
                  p.status === "published"
                    ? h("span", { class: "muted" }, p.publish_at ? date(p.publish_at, { withTime: true }) : "—")
                    : isScheduled(p)
                      ? h("span", { class: "pill pill--blue" }, `مجدول ${date(p.publish_at, { withTime: true })}`)
                      : h("span", { class: "muted" }, "—")),
                h("td", { class: "num nowrap colViews" }, num(p.views)),
                h("td", { class: "small muted nowrap" }, date(p.created_at)),
                h("td", {}, h("div", { class: "row", style: { gap: "6px", flexWrap: "wrap" } },
                  h("button", { class: "btn btn--soft btn--sm", onclick: () => newPost(p) }, "تعديل"),
                  p.status !== "published" ? h("button", { class: "btn btn--primary btn--sm", onclick: () => setPostStatus(p, "published") }, "نشر") : null,
                  p.status !== "rejected" ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => setPostStatus(p, "rejected") }, "رفض") : null,
                  p.status !== "archived" ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => setPostStatus(p, "archived") }, "أرشفة") : null))
              )))))
          : h("div", { class: "card__body" }, emptyState({ icon: "megaphone", title: "مفيش منشورات لسه", text: "ابدأ بأول خبر أو إعلان، وهيظهر للناس في منطقتهم." })),
      });
    }

    /* فورم فرصة عمل — مربوط بـsvc_admin_job_listing_save(p jsonb) */
    async function newListing(row = null) {
      await Promise.all([softData(loadCatalog(), null), softData(loadPlaces(), null)]);
      const villages = allVillages();
      const title = input({ value: row?.title || "", placeholder: "مطلوب عامل مطعم — يوم واحد" });
      const employer = input({ value: row?.employer_name || row?.employer || "", placeholder: "اسم صاحب الشغل" });
      const contact = input({ value: row?.contact || row?.phone || "", dir: "ltr", placeholder: "01xxxxxxxxx" });
      const description = textarea({ rows: 4, placeholder: "تفاصيل الشغل والساعات والمطلوب…" });
      description.value = row?.description || "";
      const wage = input({ type: "number", min: "0", value: row?.wage ?? row?.pay ?? "", dir: "ltr", placeholder: "180" });
      const wageUnit = selectEl([
        { value: "day", label: "في اليوم" },
        { value: "hour", label: "في الساعة" },
        { value: "task", label: "بالمشوار/المهمة" },
      ].map((o) => ({ ...o, selected: o.value === (row?.wage_unit || "day") })));
      const village = selectEl([
        { value: "", label: "بدون قرية محددة" },
        ...villages.map((v) => ({ value: v.id, label: v.name, selected: v.id === (row?.village_id || row?.village) })),
      ]);
      const workDate = h("input", { type: "date", class: "input", value: row?.work_date ? String(row.work_date).slice(0, 10) : "", "aria-label": "تاريخ العمل" });
      const seats = input({ type: "number", min: "1", value: row?.seats ?? 1, dir: "ltr" });
      const expiresAt = h("input", { type: "date", class: "input", value: row?.expires_at ? String(row.expires_at).slice(0, 10) : "", "aria-label": "آخر يوم للتقديم" });
      const isTest = h("input", { type: "checkbox", checked: row ? !!row.is_test : true });

      const payload = (status) => {
        const raw = {
          title: title.value.trim(),
          employer: employer.value.trim() || null,
          contact: contact.value.trim() || null,
          description: description.value.trim() || null,
          wage: wage.value ? Number(wage.value) : null,
          wageUnit: wageUnit.value,
          village: village.value || null,
          workDate: workDate.value || null,
          seats: seats.value ? Number(seats.value) : 1,
          expiresAt: expiresAt.value || null,
          status,
          isTest: isTest.checked,
        };
        const out = {};
        for (const [k, v] of Object.entries(raw)) out[JOB_KEYS[k]] = v;
        return out;
      };

      const save = async (status, okMsg) => {
        if (!title.value.trim()) { toast("اكتب عنوان الفرصة", "error"); return; }
        if (contact.value.trim() && contact.value.trim().length < 8) { toast("تليفون التواصل مش مكتمل", "error"); return; }
        try {
          await rpc(RPCS.jobListingSave, {
            p: { ...(row?.id ? { id: row.id } : {}), ...payload(status), reason: row ? "تعديل فرصة عمل من لوحة الإدارة" : "إنشاء فرصة عمل من لوحة الإدارة" },
          });
          toast(okMsg, "ok");
          m.close(); render();
        } catch (e) {
          const msg = String(e.message || "");
          toast(/PGRST202|Could not find the function/i.test(msg)
            ? "دالة حفظ فرص العمل مش موجودة على الباك اند"
            : msg, "error", 9000);
        }
      };

      const m = modal({
        title: row ? "تعديل فرصة عمل" : "فرصة عمل جديدة",
        body: h("div", {},
          field("عنوان الفرصة", title),
          h("div", { class: "grid grid--2" }, field("صاحب الشغل", employer), field("تليفون التواصل", contact)),
          field("الوصف", description),
          h("div", { class: "grid grid--3" }, field("الأجر (ج.م)", wage), field("وحدة الأجر", wageUnit), field("عدد المطلوب", seats)),
          h("div", { class: "grid grid--3" }, field("القرية", village), field("تاريخ العمل", workDate), field("آخر يوم للتقديم", expiresAt)),
          h("label", { class: "row" }, isTest, "فرصة اختبارية — ميتحسبش في الأرقام")),
        footer: [
          h("button", { class: "btn btn--primary", onclick: () => save("published", "الفرصة اتنشرت") }, row ? "حفظ ونشر" : "نشر الفرصة"),
          h("button", { class: "btn btn--ghost", onclick: () => save("pending_review", "الفرصة اتبعتت للمراجعة") }, "حفظ ومراجعة"),
        ],
      });
    }

    function listingsTable(rows) {
      return sectionCard({
        title: "فرص العمل اليومية",
        subtitle: `${num(rows.length)} فرصة`,
        actions: h("button", { class: "btn btn--primary btn--sm", onclick: () => newListing(null), "aria-label": "إضافة فرصة عمل" }, "+ فرصة عمل"),
        body: rows.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {}, h("th", {}, "الفرصة"), h("th", {}, "المنطقة"), h("th", {}, "الأجر"), h("th", {}, "الحالة"), h("th", {}, "إجراءات"))),
              h("tbody", {}, ...rows.map((l) => h("tr", {},
                h("td", {}, h("b", {}, l.title || l.description || "—")),
                h("td", {}, l.village_name || l.area_name || "—"),
                h("td", { class: "num" }, (l.wage ?? l.pay) != null ? `${num(l.wage ?? l.pay)} ج.م` : "—"),
                h("td", {}, pill(l.status, { [l.status]: LISTING_STATUS[l.status] || { label: l.status, tone: "gray" } })),
                h("td", {}, h("div", { class: "row", style: { gap: "6px" } },
                  h("button", { class: "btn btn--ghost btn--sm", onclick: () => newListing(l) }, "تعديل"),
                  l.status !== "published"
                    ? h("button", {
                        class: "btn btn--primary btn--sm",
                        onclick: async () => {
                          try { await rpc(RPCS.jobListingStatus, { p_id: l.id, p_status: "published", p_note: null }); toast("اتنشرت", "ok"); render(); }
                          catch (e) { toast(e.message, "error", 6000); }
                        },
                      }, "نشر")
                    : h("button", {
                        class: "btn btn--ghost btn--sm",
                        onclick: async () => {
                          try { await rpc(RPCS.jobListingStatus, { p_id: l.id, p_status: "archived", p_note: null }); toast("اتأرشفت", "ok"); render(); }
                          catch (e) { toast(e.message, "error", 6000); }
                        },
                      }, "أرشفة"))))
              ))))
          : h("div", { class: "card__body" }, emptyState({ icon: "inbox", title: "مفيش فرص عمل لسه", text: "ابدأ بأول فرصة عمل من الزرار فوق." })),
      });
    }

    async function render() {
      box.replaceChildren(h("div", { class: "skel skel--row", style: { height: "160px" } }));
      try {
        if (view === "posts") {
          await softData(loadPlaces(), null);
          const posts = await loadPosts();
          /* القايمة مبتجيبش المركز ولا is_test — بنقرا المفاتيح دي من الجدول (قراءة بس) */
          let metaById = {};
          if (posts.length && posts[0].is_test === undefined) {
            try {
              const meta = await select(TABLES.localPosts, { columns: "id,area_id,village_id,is_test", limit: 500 });
              metaById = Object.fromEntries((meta.rows || []).map((r) => [r.id, r]));
            } catch (e) { recordSoftFailure(e); metaById = {}; }
          }
          box.replaceChildren(postsTable(posts, metaById));
        }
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
