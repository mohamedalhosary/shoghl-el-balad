/* الأقسام والتصنيفات والخدمات والأسئلة والتخصصات والمستندات ومناطق التوفير */
import { RPCS } from "../config.js";
import { rpc, select, uploadCatalogImage, checkImage } from "../lib/api.js";
import { h, pill, emptyState, toast, modal, field, input, selectEl, textarea, clear, errorState, icon } from "../lib/ui.js";
import { kpiCard, sectionCard, failureBody } from "../lib/parts.js";
import { money, num } from "../lib/format.js";
import { can } from "../lib/me.js";
import { softData } from "../lib/soft.js";


/* حالة القسم المعروضة: hidden = is_hidden && is_active، archived = is_hidden && !is_active */
function catState(c) {
  if (!c) return "active";
  if (c.is_hidden && !c.is_active) return "archived";
  if (c.is_hidden) return "hidden";
  return c.status || "active";
}

/* مكوّن رفع/ربط/إزالة صورة أو أيقونة (bucket: svc-catalog-images) */
function mediaPicker({ id, kind, prefix, slug, value, setRpc, clearRpc, onChange }) {
  if (!id) return h("div", { class: "note", style: { marginTop: "6px" } }, "ارفع الصورة بعد أول حفظ — الربط محتاج القسم/الخدمة يكون موجود.");
  const isCat = setRpc === RPCS.categoryMediaSet;
  const arg = isCat ? "p_category" : "p_service";
  const isUrl = typeof value === "string" && /^https?:/.test(value);
  const img = h("img", { src: isUrl ? value : "", alt: "", style: { width: "56px", height: "56px", objectFit: "cover", borderRadius: "10px", border: "1px solid #e5e5e5", display: isUrl ? "block" : "none" } });
  const state = h("span", { class: "small muted" }, value ? "مربوط حاليًا" : "مفيش صورة");
  const file = h("input", { type: "file", accept: "image/jpeg,image/png,image/webp", style: { display: "none" } });
  const pick = h("button", { type: "button", class: "btn btn--soft btn--sm" }, "اختار صورة");
  const up = h("button", { type: "button", class: "btn btn--primary btn--sm", disabled: "disabled", style: can("catalog.write") ? {} : { display: "none" } }, "رفع وربط");
  const del = h("button", { type: "button", class: "btn btn--danger btn--sm", style: { display: value && can("catalog.write") ? "" : "none" } }, kind === "icon" ? "شيل الأيقونة" : "شيل الصورة");
  file.addEventListener("change", () => {
    const f = file.files && file.files[0];
    if (!f) return;
    const bad = checkImage(f);
    if (bad) { toast(bad, "error", 7000); file.value = ""; return; }
    img.src = URL.createObjectURL(f); img.style.display = "block";
    state.textContent = `${f.name} · ${(f.size / 1024).toFixed(0)} كيلو — جاهز للرفع`;
    up.removeAttribute("disabled");
  });
  pick.addEventListener("click", () => file.click());
  up.addEventListener("click", async () => {
    const f = file.files && file.files[0];
    const bad = checkImage(f);
    if (bad) { toast(bad, "error", 7000); return; }
    up.setAttribute("disabled", "disabled"); up.textContent = "بينرفع…";
    try {
      const res = await uploadCatalogImage(f, { prefix, slug });
      up.textContent = "بيربط…";
      await rpc(setRpc, { [arg]: id, p_kind: kind, p_value: res.publicUrl, p_reason: "رفع وربط صورة من لوحة الإدارة" });
      img.src = res.publicUrl; state.textContent = "تم الرفع والربط";
      del.style.display = "";
      toast("الصورة اترفعت واتربطت", "ok");
      up.textContent = "رفع وربط"; file.value = "";
      if (onChange) onChange();
    } catch (e) {
      toast(e.message, "error", 8000);
      up.textContent = "رفع وربط"; up.removeAttribute("disabled");
    }
  });
  del.addEventListener("click", async () => {
    if (!confirm("هيتشال ربط الصورة. الملف نفسه بيفضل في التخزين. تكمّل؟")) return;
    try {
      await rpc(clearRpc, { [arg]: id, p_kind: kind });
      img.style.display = "none"; img.removeAttribute("src");
      state.textContent = "مفيش صورة"; del.style.display = "none";
      toast("الربط اتشال", "ok");
      if (onChange) onChange();
    } catch (e) { toast(e.message, "error", 7000); }
  });
  return h("div", { style: { display: "flex", alignItems: "center", gap: "10px", marginTop: "6px", flexWrap: "wrap" } }, img, pick, up, del, state, file);
}

const FIELD_TYPES = [
  { value: "text", label: "نص" },
  { value: "textarea", label: "نص طويل" },
  { value: "number", label: "رقم" },
  { value: "select", label: "اختيار من قائمة" },
  { value: "multiselect", label: "اختيار متعدد" },
  { value: "boolean", label: "نعم/لأ" },
  { value: "date", label: "تاريخ" },
  { value: "photo", label: "صورة" },
  { value: "location", label: "مكان" },
];

const STATUS_OPTS = [
  { value: "active", label: "ظاهر" },
  { value: "coming_soon", label: "قريبًا" },
  { value: "hidden", label: "مخفي مؤقتًا" },
  { value: "archived", label: "مؤرشف" },
];

const STATUS_MAP = {
  active: { label: "ظاهر", tone: "green" },
  coming_soon: { label: "قريبًا", tone: "blue" },
  hidden: { label: "مخفي", tone: "amber" },
  archived: { label: "مؤرشف", tone: "gray" },
};

/* الحالات المؤكدة من الدالة؛ الباقي بيتضاف أول ما يتأكد */
const AREA_STATES = [
  { value: "available", label: "متاحة" },
  { value: "no_provider", label: "متاحة بس مفيش مزوّد" },
  { value: "coming_soon", label: "قريبًا" },
  { value: "needs_verified_provider", label: "محتاجة مزوّد موثّق" },
  { value: "other_areas_only", label: "في مناطق تانية بس" },
  { value: "disabled", label: "متوقفة" },
];

const AREA_STATE_MAP = {
  available: { label: "متاحة", tone: "green" },
  no_provider: { label: "بدون مزوّد", tone: "amber" },
  coming_soon: { label: "قريبًا", tone: "blue" },
  needs_verified_provider: { label: "محتاجة توثيق", tone: "purple" },
  other_areas_only: { label: "مناطق أخرى", tone: "gray" },
  disabled: { label: "متوقفة", tone: "red" },
};

const DOC_KINDS = [
  { value: "national_id", label: "بطاقة رقم قومي" },
  { value: "license", label: "رخصة مهنة" },
  { value: "medical_license", label: "ترخيص طبي" },
  { value: "lawyer_license", label: "كارنيه نقابة المحامين" },
  { value: "criminal_record", label: "فيش وتشبيه" },
  { value: "certificate", label: "شهادة" },
  { value: "vehicle_license", label: "رخصة مركبة" },
  { value: "other", label: "مستند آخر" },
];

function slugify(s) {
  return String(s || "").trim().toLowerCase().replace(/\s+/g, "-").replace(/[^\w\u0600-\u06FF-]/g, "");
}

export default {
  title: "الأقسام والخدمات",
  subtitle: "الأقسام والخدمات والأسئلة اللي بتتغير من هنا.",
  async render() {
    const wrap = h("div", { class: "stack" });
    /* الكتابة في التصنيفات محتاجة catalog.write — من غيرها الشاشة للقراءة بس */
    const mayWriteCatalog = can("catalog.write");
    if (!mayWriteCatalog) {
      wrap.append(h("div", { class: "note" },
        "الشاشة دي للقراءة بس على حسابك — التعديل محتاج صلاحية catalog.write."));
    }
    const state = { mains: [], active: null, tab: "data", open: {}, places: null };
    const kpiBox = h("div", { class: "kpis" });
    const treeBox = h("div", { class: "stack", style: { gap: "4px" } });
    const detailBox = h("div");

    const allCats = () => state.mains.flatMap((m) => [m, ...(m.subs || [])]);
    const findCat = (id) => allCats().find((c) => c.id === id);
    const cur = () => findCat(state.active);

    async function reload() {
      try {
        const payload = await rpc(RPCS.categories, {});
        state.mains = Array.isArray(payload) ? payload : (payload.categories || []);
      } catch (e) {
        wrap.replaceChildren(errorState(e, () => location.reload()));
        return;
      }
      if (!state.active || !findCat(state.active)) state.active = state.mains[0]?.id || null;
      renderAll();
    }

    async function loadPlaces() {
      if (state.places) return state.places;
      const [villages, areas] = await Promise.all([
        softData(select("svc_villages", { columns: "id,name_ar,area_id,sort", order: "sort.asc", limit: 1000 }).then((r) => r.rows), []),
        softData(select("svc_areas", { columns: "id,name_ar,sort", order: "sort.asc", limit: 500 }).then((r) => r.rows), []),
      ]);
      const areaName = Object.fromEntries(areas.map((a) => [a.id, a.name_ar]));
      state.places = { villages, areas, areaName };
      return state.places;
    }

    function renderAll() {
      const subs = state.mains.reduce((n, m) => n + (m.subs || []).length, 0);
      const services = allCats().reduce((n, c) => n + (c.services || []).length, 0);
      const providers = state.mains.reduce((n, m) => n + (m.providers_count || 0), 0);
      kpiBox.replaceChildren(
        kpiCard({ label: "أقسام رئيسية", value: num(state.mains.length), icon: "layers", tone: "blue" }),
        kpiCard({ label: "أقسام فرعية", value: num(subs), icon: "layers", tone: "purple" }),
        kpiCard({ label: "خدمات", value: num(services), icon: "wrench", tone: "amber" }),
        kpiCard({ label: "مزوّدون", value: num(providers), icon: "users", tone: "green", foot: "على كل الأقسام" }),
      );
      renderTree();
      renderDetail();
    }

    function catRow(c, depth) {
      const active = c.id === state.active;
      const kids = depth === 0 ? (c.subs || []) : [];
      return h("div", { class: "stack", style: { gap: "4px" } },
        h("button", {
          class: "nav__item",
          style: {
            width: "100%", textAlign: "start", cursor: "pointer",
            paddingInlineStart: depth ? "26px" : "12px",
            border: "1px solid " + (active ? "#F6D3C7" : "var(--line)"),
            background: active ? "var(--orange-soft)" : "#fff",
            color: active ? "var(--orange-600)" : "var(--text)",
            justifyContent: "space-between", opacity: c.is_active && !c.is_hidden ? "1" : ".55",
          },
          onclick: () => { state.active = c.id; state.tab = "data"; renderAll(); },
        },
          h("span", { class: "row", style: { gap: "6px" } },
            h("span", { html: icon(depth ? "arrow" : "layers", 15) }),
            h("span", {}, c.name_ar),
            c.is_hidden ? h("span", { class: "tag" }, "مخفي") : null),
          h("span", { class: "small muted" }, num(c.services_count ?? (c.services || []).length))),
        kids.length ? h("div", { class: "stack", style: { gap: "4px" } }, ...kids.map((k) => catRow(k, depth + 1))) : null
      );
    }

    function renderTree() {
      clear(treeBox);
      if (!state.mains.length) { treeBox.append(emptyState({ title: "مفيش أقسام لسه · ضيف أول قسم، وهتظهر للمستخدمين في التطبيق." })); return; }
      for (const m of state.mains) treeBox.append(catRow(m, 0));
    }

    function renderDetail() {
      clear(detailBox);
      const cat = cur();
      if (!cat) { detailBox.append(emptyState({ icon: "layers", title: "اختار قسم عشان تشوف خدماته." })); return; }

      const parent = cat.parent_id ? findCat(cat.parent_id) : null;
      const services = cat.services || [];
      const fields = cat.fields || [];
      const subs = cat.subs || [];

      const tabs = h("div", { class: "seg", style: { marginBottom: "12px" } },
        ...[["data", "بيانات القسم"], ["services", `الخدمات (${services.length})`], ["fields", `الأسئلة (${fields.length})`]].map(([k, label]) =>
          h("button", { class: state.tab === k ? "is-active" : "", onclick: () => { state.tab = k; renderDetail(); } }, label)));

      const body = state.tab === "services" ? servicesTab(cat)
        : state.tab === "fields" ? fieldsTab(cat)
        : dataTab(cat, parent, subs);

      detailBox.append(h("div", { class: "stack" },
        h("div", { class: "card card--pad", style: { paddingBottom: "10px" } },
          h("div", { class: "row row--between", style: { marginBottom: "10px", flexWrap: "wrap", gap: "8px" } },
            h("div", {},
              h("h3", { style: { fontSize: "17px" } }, cat.name_ar),
              h("div", { class: "small muted" },
                [parent ? `فرع من: ${parent.name_ar}` : "قسم رئيسي",
                 `المستوى ${num(cat.level || (parent ? 2 : 1))}`,
                 `${num(cat.services_count ?? services.length)} خدمة`,
                 `${num(cat.providers_count || 0)} مزوّد`,
                 `${num(cat.orders_count || 0)} طلب`,
                 cat.requires_verification ? "محتاج توثيق" : null].filter(Boolean).join(" · "))),
            h("div", { class: "row", style: { gap: "6px" } },
              cat.level !== 2 ? h("button", { class: "btn btn--ghost btn--sm", onclick: () => editCategory(null, cat.id) }, "+ قسم فرعي") : null,
              h("button", { class: "btn btn--ghost btn--sm", onclick: () => editCategory(cat) }, "تعديل البيانات"))),
          tabs),
        body
      ));
    }

    function dataTab(cat, parent, subs) {
      const kv = (label, value) => h("div", {}, h("div", { class: "field__label" }, label), h("div", { class: "small" }, value ?? "—"));
      return h("div", { class: "stack" },
        h("div", { class: "card card--pad" },
          h("div", { class: "grid grid--3" },
            kv("الاسم", cat.name_ar),
            kv("المعرّف", h("span", { dir: "ltr" }, cat.slug)),
            kv("الترتيب", num(cat.sort)),
            kv("الحالة", pill(catState(cat), STATUS_MAP)),
            kv("مخفي", cat.is_hidden ? "أيوه" : "لأ"),
            kv("الأيقونة", h("span", { dir: "ltr" }, cat.icon || "—")),
            kv("اللون", h("span", { dir: "ltr" }, cat.color || "—")),
            kv("التوثيق", cat.requires_verification ? "مطلوب" : "مش مطلوب"),
            kv("الصورة", cat.image_url ? h("span", { dir: "ltr", style: { overflowWrap: "anywhere" } }, cat.image_url) : "—"),
            kv("الوصف", cat.description_ar || "—")),
          cat.image_url ? h("img", { src: cat.image_url, alt: cat.name_ar, style: { width: "100%", maxWidth: "200px", borderRadius: "12px", marginTop: "12px" } }) : null),

        subs.length ? sectionCard({
          title: `الأقسام الفرعية (${subs.length})`,
          body: subsTable(subs),
        }) : null
      );
    }

    function subsTable(subs) {
      const head = h("tr", {},
        h("th", {}, "الاسم"), h("th", {}, "خدمات"), h("th", {}, "مزوّدون"),
        h("th", {}, "طلبات"), h("th", {}, "الحالة"), h("th", {}, ""));
      const trs = subs.map((k) => h("tr", {},
        h("td", {}, h("b", {}, k.name_ar)),
        h("td", { class: "num" }, num(k.services_count ?? (k.services || []).length)),
        h("td", { class: "num" }, num(k.providers_count || 0)),
        h("td", { class: "num" }, num(k.orders_count || 0)),
        h("td", {}, k.is_hidden || !k.is_active ? h("span", { class: "pill pill--amber" }, "مخفي") : h("span", { class: "pill pill--green" }, "ظاهر")),
        h("td", {}, h("button", {
          class: "btn btn--ghost btn--sm",
          onclick: () => { state.active = k.id; state.tab = "data"; renderAll(); },
        }, "فتح"))));
      return h("div", { class: "tableWrap" },
        h("table", { class: "table" }, h("thead", {}, head), h("tbody", {}, ...trs)));
    }

    function servicesTab(cat) {
      const subs = cat.subs || [];
      if (subs.length) {
        const head = h("tr", {}, h("th", {}, "القسم الفرعي"), h("th", {}, "خدمات"), h("th", {}, "مزوّدون"), h("th", {}, "طلبات"), h("th", {}, ""));
        const trs = subs.map((k) => h("tr", {},
          h("td", {}, h("b", {}, k.name_ar)),
          h("td", { class: "num" }, num(k.services_count ?? (k.services || []).length)),
          h("td", { class: "num" }, num(k.providers_count || 0)),
          h("td", { class: "num" }, num(k.orders_count || 0)),
          h("td", {}, h("button", {
            class: "btn btn--ghost btn--sm",
            onclick: () => { state.active = k.id; state.tab = "services"; renderAll(); },
          }, "خدمات القسم"))));
        return sectionCard({
          title: "الخدمات",
          subtitle: "الخدمات بتتدار جوه الأقسام الفرعية",
          body: h("div", { class: "tableWrap" },
            h("table", { class: "table" }, h("thead", {}, head), h("tbody", {}, ...trs))),
        });
      }

      const services = cat.services || [];
      const head = h("tr", {}, h("th", {}, "الخدمة"), h("th", {}, "ترتيب"), h("th", {}, "ترخيص"), h("th", {}, "الحالة"), h("th", {}, ""));
      const trs = services.map((s) => h("tr", {},
        h("td", {}, h("b", {}, s.name_ar), s.description_ar ? h("div", { class: "small muted" }, String(s.description_ar).slice(0, 70)) : null),
        h("td", { class: "num" }, num(s.sort)),
        h("td", {}, s.needs_license ? h("span", { class: "tag" }, "مطلوب") : "—"),
        h("td", {}, s.is_active ? h("span", { class: "pill pill--green" }, "مفعّلة") : h("span", { class: "pill pill--amber" }, "مخفية")),
        h("td", {}, h("div", { class: "row", style: { gap: "6px" } },
          h("button", { class: "btn btn--soft btn--sm", onclick: () => serviceModal(cat, s) }, "المناطق والمستندات"),
          h("button", { class: "btn btn--ghost btn--sm", onclick: () => editService(cat, s) }, "تعديل")))));

      return sectionCard({
        title: "الخدمات",
        subtitle: `${num(services.length)} خدمة تحت القسم ده`,
        actions: mayWriteCatalog ? h("button", { class: "btn btn--primary btn--sm", onclick: () => editService(cat, null) }, "+ خدمة") : null,
        body: services.length
          ? h("div", { class: "tableWrap" },
              h("table", { class: "table" }, h("thead", {}, head), h("tbody", {}, ...trs)))
          : h("div", { class: "card__body" }, emptyState({ icon: "wrench", title: "مفيش خدمات تحت القسم ده", text: "ضيف أول خدمة، وهتظهر للمستخدمين في القسم." })),
      });
    }

    function fieldsTab(cat) {
      const fields = cat.fields || [];
      return sectionCard({
        title: "الأسئلة الديناميكية",
        subtitle: "بتظهر للعميل وقت إنشاء الطلب أو للمزوّد وقت التسجيل",
        actions: mayWriteCatalog ? h("button", { class: "btn btn--primary btn--sm", onclick: () => editField(cat, null) }, "+ سؤال") : null,
        body: fields.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {}, h("th", {}, "السؤال"), h("th", {}, "النوع"), h("th", {}, "يخص"), h("th", {}, "إلزامي"), h("th", {}, "الحالة"), h("th", {}, ""))),
              h("tbody", {}, ...fields.map((f) => h("tr", {},
                h("td", {}, h("b", {}, f.label_ar), f.help_ar ? h("div", { class: "small muted" }, f.help_ar) : null),
                h("td", {}, FIELD_TYPES.find((t) => t.value === f.field_type)?.label || f.field_type),
                h("td", {}, f.applies_to === "provider" ? "المزوّد" : "الطلب"),
                h("td", {}, f.is_required ? "أيوه" : "لأ"),
                h("td", {}, f.is_active ? h("span", { class: "pill pill--green" }, "مفعّل") : h("span", { class: "pill pill--gray" }, "موقوف")),
                h("td", {}, h("div", { class: "row", style: { gap: "6px" } },
                  h("button", { class: "btn btn--ghost btn--sm", onclick: () => editField(cat, f) }, "تعديل"),
                  mayWriteCatalog ? h("button", { class: "btn btn--danger btn--sm", onclick: () => hideField(f) }, "إخفاء") : null)))))))
          : h("div", { class: "card__body" }, emptyState({ icon: "doc", title: "مفيش أسئلة على الخدمة دي · ضيف سؤال لو محتاج تفاصيل أكتر من العميل." })),
      });
    }

    /* ---------- نافذة الخدمة: المناطق + المستندات + التخصصات ---------- */
    async function serviceModal(cat, svc) {
      let tab = "areas";
      const bodyBox = h("div");
      const m = modal({ title: svc.name_ar, body: bodyBox, footer: [h("button", { class: "btn btn--ghost", onclick: () => m.close() }, "إغلاق")] });

      const tabsEl = h("div", { class: "seg", style: { marginBottom: "12px", flexWrap: "wrap" } },
        ...[["areas", "التوفير في المناطق"], ["docs", "المستندات المطلوبة"], ["specs", "التخصصات"]].map(([k, label]) =>
          h("button", { class: tab === k ? "is-active" : "", onclick: (e) => { tab = k; [...tabsEl.children].forEach((b) => b.classList.remove("is-active")); e.currentTarget.classList.add("is-active"); draw(); } }, label)));

      async function draw() {
        clear(bodyBox);
        bodyBox.append(tabsEl);
        const pane = h("div", { class: "stack" });
        bodyBox.append(pane);
        pane.append(h("div", { class: "skel skel--row", style: { height: "80px" } }));
        try {
          if (tab === "areas") await areasPane(pane, svc);
          else if (tab === "docs") await docsPane(pane, svc);
          else await specsPane(pane, svc);
        } catch (e) {
          clear(pane);
          pane.append(h("div", { class: "note" }, e.message));
        }
      }

      async function areasPane(pane, svc) {
        let areasErr = null;
        const [places, overrides] = await Promise.all([
          loadPlaces(),
          rpc(RPCS.serviceAreas, { p_service: svc.id })
            .then((r) => (Array.isArray(r) ? r : []))
            .catch((e) => { areasErr = e; return []; }),
        ]);
        const byVillage = {};
        for (const o of overrides) byVillage[o.village_id || o.village] = o;

        clear(pane);
        if (areasErr) {
          pane.append(failureBody(areasErr, "catalog.read", "تغطية الخدمة مش بتتحمّل للحساب ده — مش إن مفيش تجاوزات."));
          return;
        }
        pane.append(h("p", { class: "small muted" },
          "التجاوزات بس بتتسجل هنا. المنطقة اللي ملهاش تجاوز بتاخد الحالة الافتراضية من إعدادات المنصة."));
        const rows = places.villages.slice(0, 400);
        const trs = rows.map((v) => {
          const ov = byVillage[v.id];
          const sel = selectEl([{ value: "", label: "افتراضي" },
            ...AREA_STATES.map((st) => ({ ...st, selected: ov && ov.state === st.value }))]);
          const saveBtn = h("button", {
            class: "btn btn--soft btn--sm",
            onclick: async () => {
              saveBtn.disabled = true;
              try {
                await rpc(RPCS.serviceAreaSet, {
                  p_service: svc.id, p_village: v.id,
                  p_state: sel.value || null, p_note: null, p_reason: "تعديل من لوحة الإدارة",
                });
                toast("اتحفظ", "ok"); draw();
              } catch (err) { toast(err.message, "error", 6000); saveBtn.disabled = false; }
            },
          }, "حفظ");
          return h("tr", {},
            h("td", {}, h("b", {}, v.name_ar), h("div", { class: "small muted" }, places.areaName[v.area_id] || "")),
            h("td", {}, h("div", { class: "row", style: { gap: "6px" } }, sel, saveBtn)),
            h("td", {}, ov?.computed ? pill(ov.computed, AREA_STATE_MAP) : h("span", { class: "small muted" }, "—")));
        });
        pane.append(h("div", { class: "tableWrap", style: { maxHeight: "46vh", overflow: "auto" } },
          h("table", { class: "table" },
            h("thead", {}, h("tr", {}, h("th", {}, "القرية/العزبة"), h("th", {}, "التجاوز"), h("th", {}, "المحسوبة"))),
            h("tbody", {}, ...trs))));
      }

      async function docsPane(pane, svc) {
        let rowsErr = null;
        const rows = await rpc(RPCS.serviceRequirements, { p_service: svc.id })
          .then((r) => (Array.isArray(r) ? r : []))
          .catch((e) => { rowsErr = e; return []; });
        clear(pane);
        if (rowsErr) {
          pane.append(failureBody(rowsErr, "catalog.read", "مستندات الخدمة مش بتتحمّل للحساب ده — مش إن مفيش مستندات مطلوبة."));
          return;
        }
        const add = () => {
          const kind = selectEl(DOC_KINDS.map((k) => ({ ...k })));
          const req = h("input", { type: "checkbox", checked: true });
          const review = h("input", { type: "checkbox", checked: true });
          const note = input({ placeholder: "ملاحظة تظهر للمزوّد" });
          const mm = modal({
            title: "مستند مطلوب",
            body: h("div", {}, field("نوع المستند", kind), field("ملاحظة", note),
              h("label", { class: "row", style: { marginBottom: "8px" } }, req, "إلزامي"),
              h("label", { class: "row" }, review, "محتاج مراجعة بشرية")),
            footer: [h("button", {
              class: "btn btn--primary",
              onclick: async () => {
                try {
                  await rpc(RPCS.serviceRequirementSave, { p: {
                    service_id: svc.id, doc_kind: kind.value,
                    is_required: req.checked, needs_review: review.checked,
                    note: note.value.trim() || null,
                  }, p_reason: "إضافة مستند مطلوب من لوحة الإدارة" });
                  toast("اتحفظ", "ok"); mm.close(); draw();
                } catch (e) { toast(e.message, "error", 6000); }
              },
            }, "حفظ")],
          });
        };
        pane.append(h("div", { class: "row row--between" },
          h("p", { class: "small muted" }, "المستندات اللي المزوّد لازم يرفعها عشان يشتغل في الخدمة دي."),
          h("button", { class: "btn btn--primary btn--sm", onclick: add }, "+ مستند")));

        if (!rows.length) { pane.append(h("div", { class: "note" }, "مفيش مستندات مطلوبة للخدمة دي.")); return; }
        const head = h("tr", {}, h("th", {}, "المستند"), h("th", {}, "إلزامي"), h("th", {}, "مراجعة"), h("th", {}, "ملاحظة"));
        const trs = rows.map((r) => h("tr", {},
          h("td", {}, h("b", {}, DOC_KINDS.find((k) => k.value === r.doc_kind)?.label || r.doc_kind)),
          h("td", {}, r.is_required ? "أيوه" : "لأ"),
          h("td", {}, r.needs_review ? "أيوه" : "لأ"),
          h("td", { class: "small muted" }, r.note || "—")));
        pane.append(h("div", { class: "tableWrap" },
          h("table", { class: "table" }, h("thead", {}, head), h("tbody", {}, ...trs))));
      }

      async function specsPane(pane, svc) {
        let rowsErr = null;
        const rows = await rpc(RPCS.specializations, { p_service: svc.id })
          .then((r) => (Array.isArray(r) ? r : []))
          .catch((e) => { rowsErr = e; return []; });
        clear(pane);
        if (rowsErr) {
          pane.append(failureBody(rowsErr, "catalog.read", "تخصصات الخدمة مش بتتحمّل للحساب ده — مش إن مفيش تخصصات."));
          return;
        }
        const add = () => {
          const name = input({ placeholder: "فني كهرباء" });
          const slug = input({ dir: "ltr", placeholder: "electrician" });
          const sort = input({ type: "number", value: 0 });
          const mm = modal({
            title: "تخصص جديد",
            body: h("div", {}, field("الاسم", name), field("المعرّف", slug), field("الترتيب", sort)),
            footer: [h("button", {
              class: "btn btn--primary",
              onclick: async () => {
                try {
                  await rpc(RPCS.specializationSave, { p: {
                    service_id: svc.id, name_ar: name.value.trim(),
                    slug: slug.value.trim() || slugify(name.value), sort: Number(sort.value) || 0, is_active: true,
                  }, p_reason: "إضافة تخصص من لوحة الإدارة" });
                  toast("اتحفظ", "ok"); mm.close(); draw();
                } catch (e) { toast(e.message, "error", 6000); }
              },
            }, "حفظ")],
          });
        };
        pane.append(h("div", { class: "row row--between" },
          h("p", { class: "small muted" }, "المستوى الرابع: التخصص الدقيق تحت الخدمة."),
          h("button", { class: "btn btn--primary btn--sm", onclick: add }, "+ تخصص")));

        if (!rows.length) { pane.append(h("div", { class: "note" }, "مفيش تخصصات للخدمة دي.")); return; }
        const head = h("tr", {}, h("th", {}, "التخصص"), h("th", {}, "المعرّف"), h("th", {}, "ترتيب"), h("th", {}, "مزوّدون"), h("th", {}, "الحالة"));
        const trs = rows.map((r) => h("tr", {},
          h("td", {}, h("b", {}, r.name_ar)),
          h("td", { class: "small muted", dir: "ltr" }, r.slug),
          h("td", { class: "num" }, num(r.sort)),
          h("td", { class: "num" }, num(r.providers_count || 0)),
          h("td", {}, r.is_active ? h("span", { class: "pill pill--green" }, "مفعّل") : h("span", { class: "pill pill--gray" }, "موقوف"))));
        pane.append(h("div", { class: "tableWrap" },
          h("table", { class: "table" }, h("thead", {}, head), h("tbody", {}, ...trs))));
      }

      await draw();
    }

    /* ---------- نوافذ التعديل ---------- */
    function editCategory(cat, parentId = null) {
      const name = input({ value: cat?.name_ar || "", placeholder: "الكهرباء" });
      const slug = input({ value: cat?.slug || "", dir: "ltr", placeholder: "electricity" });
      const desc = textarea({ rows: 2, value: cat?.description_ar || "" });
      const imageUrl = input({ value: cat?.image_url || "", dir: "ltr", placeholder: "https://…" });
      const ic = input({ value: cat?.icon || "", dir: "ltr", placeholder: "zap" });
      const color = input({ value: cat?.color || "", dir: "ltr", placeholder: "#1B2440" });
      const sort = input({ type: "number", value: cat?.sort ?? 0 });
      const statusSel = selectEl(STATUS_OPTS.map((o) => ({ ...o, selected: o.value === catState(cat) })));
      const needsVerify = h("input", { type: "checkbox", checked: !!cat?.requires_verification });
      const active = h("input", { type: "checkbox", checked: cat ? cat.is_active : true });
      const hidden = h("input", { type: "checkbox", checked: !!cat?.is_hidden });
      const reason = input({ placeholder: "سبب التغيير (بيتسجل في سجل التدقيق)" });

      const parentSel = selectEl([
        { value: "", label: "قسم رئيسي (من غير أب)" },
        ...state.mains.filter((c) => c.id !== cat?.id).map((c) => ({ value: c.id, label: c.name_ar, selected: (cat?.parent_id || parentId) === c.id })),
      ]);

      const m = modal({
        title: cat ? "تعديل قسم" : (parentId ? "قسم فرعي جديد" : "قسم رئيسي جديد"),
        body: h("div", {},
          field("الاسم", name),
          field("المعرّف (إنجليزي)", slug),
          field("الوصف", desc),
          field("رابط الصورة", imageUrl),
          mediaPicker({ id: cat && cat.id, kind: "image", prefix: "categories", slug: slug.value, value: cat && cat.image_url, setRpc: RPCS.categoryMediaSet, clearRpc: RPCS.categoryMediaClear, onChange: () => reload() }),
          field("الأيقونة", ic),
          mediaPicker({ id: cat && cat.id, kind: "icon", prefix: "categories", slug: slug.value, value: cat && cat.icon, setRpc: RPCS.categoryMediaSet, clearRpc: RPCS.categoryMediaClear, onChange: () => reload() }),
          field("اللون", color),
          field("القسم الأب", parentSel),
          field("الترتيب", sort),
          field("الحالة", statusSel, "«مخفي مؤقتًا» بيخفي من التطبيق من غير مسح أي بيانات."),
          h("label", { class: "row", style: { marginBottom: "8px" } }, hidden, "مخفي تمامًا (is_hidden)"),
          h("label", { class: "row", style: { marginBottom: "8px" } }, needsVerify, "محتاج توثيق للمزوّدين"),
          h("label", { class: "row", style: { marginBottom: "8px" } }, active, "مفعّل"),
          field("سبب التغيير", reason)),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            try {
              await rpc(RPCS.categorySave, { p: {
                ...(cat?.id ? { id: cat.id } : {}),
                name: name.value.trim(),
                slug: slug.value.trim() || slugify(name.value),
                description: desc.value.trim() || null,
                image_url: imageUrl.value.trim() || null,
                icon: ic.value.trim() || null,
                color: color.value.trim() || null,
                parent_id: parentSel.value || null,
                sort: Number(sort.value) || 0,
                status: statusSel.value,
                is_hidden: statusSel.value === "hidden" || statusSel.value === "archived" ? true : hidden.checked,
                is_active: statusSel.value === "archived" ? false : active.checked,
                requires_verification: needsVerify.checked,
              }, p_reason: reason.value.trim() || null });
              toast("تم الحفظ", "ok"); m.close(); reload();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "حفظ")],
      });
    }

    function editService(cat, svc) {
      const name = input({ value: svc?.name_ar || "", placeholder: "تأسيس كهرباء شقة" });
      const slug = input({ value: svc?.slug || "", dir: "ltr", placeholder: "electric-install" });
      const desc = textarea({ rows: 2, value: svc?.description_ar || "" });
      const imageUrl = input({ value: svc?.image_url || "", dir: "ltr", placeholder: "https://…" });
      const ic = input({ value: svc?.icon || "", dir: "ltr", placeholder: "zap" });
      const sort = input({ type: "number", value: svc?.sort ?? 0 });
      const lic = h("input", { type: "checkbox", checked: !!svc?.needs_license });
      const active = h("input", { type: "checkbox", checked: svc ? svc.is_active : true });
      const reason = input({ placeholder: "سبب التغيير (اختياري)" });

      const m = modal({
        title: svc ? "تعديل خدمة" : "خدمة جديدة",
        body: h("div", {},
          field("الاسم", name), field("المعرّف", slug), field("الوصف", desc),
          field("رابط الصورة", imageUrl), mediaPicker({ id: svc && svc.id, kind: "image", prefix: "services", slug: slug.value, value: svc && svc.image_url, setRpc: RPCS.serviceMediaSet, clearRpc: RPCS.serviceMediaClear, onChange: () => reload() }), field("الأيقونة", ic), mediaPicker({ id: svc && svc.id, kind: "icon", prefix: "services", slug: slug.value, value: svc && svc.icon, setRpc: RPCS.serviceMediaSet, clearRpc: RPCS.serviceMediaClear, onChange: () => reload() }), field("الترتيب", sort),
          h("label", { class: "row", style: { marginBottom: "8px" } }, lic, "محتاجة ترخيص"),
          h("label", { class: "row", style: { marginBottom: "8px" } }, active, "مفعّلة"),
          field("سبب التغيير", reason)),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            try {
              await rpc(RPCS.serviceSave, { p: {
                ...(svc?.id ? { id: svc.id } : {}),
                category_id: cat.id,
                name: name.value.trim(),
                slug: slug.value.trim() || slugify(name.value),
                description: desc.value.trim() || null,
                image_url: imageUrl.value.trim() || null,
                icon: ic.value.trim() || null,
                sort: Number(sort.value) || 0,
                needs_license: lic.checked,
                is_active: active.checked,
              }, p_reason: reason.value.trim() || null });
              toast("تم الحفظ", "ok"); m.close(); reload();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "حفظ")],
      });
    }

    function editField(cat, f) {
      const label = input({ value: f?.label_ar || "", placeholder: "عدد الغرف" });
      const code = input({ value: f?.code || "", dir: "ltr", placeholder: "rooms" });
      const help = input({ value: f?.help_ar || "", placeholder: "توضيح بيظهر تحت السؤال" });
      const type = selectEl(FIELD_TYPES.map((t) => ({ ...t, selected: t.value === (f?.field_type || "text") })));
      const required = h("input", { type: "checkbox", checked: !!f?.is_required });
      const active = h("input", { type: "checkbox", checked: f ? f.is_active : true });
      const options = input({ value: (f?.options || []).join(", "), placeholder: "خيار ١, خيار ٢" });
      const applies = selectEl([{ value: "order", label: "سؤال في الطلب" }, { value: "provider", label: "سؤال للمزوّد" }]
        .map((o) => ({ ...o, selected: o.value === (f?.applies_to || "order") })));
      const service = selectEl([{ value: "", label: "كل خدمات القسم" },
        ...(cat.services || []).map((s) => ({ value: s.id, label: s.name_ar, selected: f?.service_id === s.id }))]);
      const sort = input({ type: "number", value: f?.sort ?? 0 });

      const m = modal({
        title: f ? "تعديل سؤال" : "سؤال جديد",
        body: h("div", {}, field("السؤال", label), field("الكود", code), field("النوع", type),
          field("الخيارات (للقوائم فقط)", options, "افصل بينهم بفاصلة."),
          field("توضيح", help), field("يخص", applies), field("الخدمة", service), field("الترتيب", sort),
          h("label", { class: "row", style: { marginBottom: "8px" } }, required, "إلزامي"),
          h("label", { class: "row" }, active, "مفعّل")),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            try {
              await rpc(RPCS.fieldSave, { p: {
                ...(f?.id ? { id: f.id } : {}),
                category_id: cat.id,
                service_id: service.value || null,
                label: label.value.trim(),
                code: code.value.trim() || slugify(label.value),
                help: help.value.trim() || null,
                field_type: type.value,
                options: options.value.trim() ? options.value.split(",").map((x) => x.trim()).filter(Boolean) : [],
                is_required: required.checked,
                is_active: active.checked,
                applies_to: applies.value,
                sort: Number(sort.value) || 0,
              }, p_reason: null });
              toast("تم الحفظ", "ok"); m.close(); reload();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "حفظ")],
      });
    }

    async function hideField(f) {
      if (!confirm(`إخفاء السؤال «${f.label_ar}»؟ (مش بيتحذف نهائي)`)) return;
      try {
        await rpc(RPCS.fieldDelete, { p_id: f.id, p_reason: "إخفاء من لوحة الإدارة" });
        toast("اتخفي", "ok"); reload();
      } catch (e) { toast(e.message, "error", 6000); }
    }

    wrap.append(h("div", { class: "stack" },
      kpiBox,
      h("div", { class: "row", style: { gap: "8px", flexWrap: "wrap" } },
        mayWriteCatalog ? h("button", { class: "btn btn--primary btn--sm", onclick: () => editCategory(null) }, "+ قسم رئيسي") : null),
      h("div", { class: "grid--catalog" },
        h("section", { class: "card card--pad" },
          h("div", { class: "row row--between", style: { marginBottom: "10px" } }, h("h3", { style: { fontSize: "15px" } }, "شجرة الأقسام")),
          treeBox),
        detailBox)
    ));

    await reload();
    return wrap;
  },
};
