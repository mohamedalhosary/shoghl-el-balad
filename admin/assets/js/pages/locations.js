/* الأماكن: محافظات ← مراكز/مدن ← قرى وعزب */
import { RPCS } from "../config.js";
import { rpc, select } from "../lib/api.js";
import { h, emptyState, toast, modal, field, input, selectEl, clear, icon, errorState, confirmDialog } from "../lib/ui.js";
import { num } from "../lib/format.js";
import { kpiCard } from "../lib/parts.js";

const KIND_LABEL = { markaz: "مركز", city: "مدينة", neighborhood: "حي", village: "قرية", ezba: "عزبة" };

/* الباك اند مش بيولّد slug تلقائيًا، وهو إلزامي — فبنولّده هنا من الاسم */
function slugFor(name) {
  const base = String(name || "").trim().toLowerCase()
    .replace(/\s+/g, "-")
    .replace(/[^\p{L}\p{N}-]/gu, "")
    .slice(0, 40) || "place";
  return `${base}-${Date.now().toString(36).slice(-4)}`;
}

export default {
  title: "الأماكن",
  subtitle: "التغطية الجغرافية: محافظات ومراكز ومدن وقرى وعزب",
  async render() {
    const wrap = h("div", { class: "stack" });
    const data = { govs: [], coverage: {} };
    const ui = { gov: null, area: null };
    const govBox = h("div", { class: "stack", style: { gap: "6px" } });
    const areaBox = h("div", { class: "stack", style: { gap: "6px" } });
    const villageBox = h("div");
    const kpiBox = h("div", { class: "kpis" });

    async function reload() {
      try {
        const payload = await rpc(RPCS.adminPlaces, {});
        data.govs = Array.isArray(payload) ? payload : (payload.governorates || []);
      } catch (e) {
        wrap.replaceChildren(errorState(e, () => location.reload()));
        return;
      }
      await loadCoverage();
      if (!ui.gov || !data.govs.find((g) => g.id === ui.gov)) ui.gov = data.govs[0]?.id || null;
      const areas = data.govs.find((g) => g.id === ui.gov)?.areas || [];
      if (!ui.area || !areas.find((a) => a.id === ui.area)) ui.area = areas[0]?.id || null;
      renderCoverageKpis(); renderGovs(); renderAreas(); renderVillages();
    }

    /* تغطية المزوّدين لكل قرية من svc_provider_areas */
    async function loadCoverage() {
      try {
        const { rows } = await select("svc_provider_areas", { columns: "provider_id,village_id", limit: 5000 });
        const map = {};
        for (const r of rows) {
          if (!r.village_id) continue;
          if (!map[r.village_id]) map[r.village_id] = new Set();
          map[r.village_id].add(r.provider_id);
        }
        data.coverage = map;
      } catch { data.coverage = {}; }
    }

    function allVillages() {
      return data.govs.flatMap((g) => (g.areas || []).flatMap((a) => a.villages || []));
    }

    function renderCoverageKpis() {
      const villages = allVillages();
      const covered = villages.filter((v) => (data.coverage[v.id]?.size || 0) > 0);
      const open = villages.filter((v) => v.is_open);
      const openUncovered = open.filter((v) => (data.coverage[v.id]?.size || 0) === 0);
      kpiBox.replaceChildren(
        kpiCard({ label: "قرى ومراكز مسجّلة", value: num(villages.length), icon: "pin", tone: "" }),
        kpiCard({ label: "قرى متاحة للناس", value: num(open.length), icon: "check", tone: "green" }),
        kpiCard({ label: "قرى فيها مزوّدون", value: num(covered.length), icon: "users", tone: "blue" }),
        kpiCard({ label: "متاحة بدون أي مزوّد", value: num(openUncovered.length), icon: "alert", tone: openUncovered.length ? "red" : "" }),
      );
    }

    const curGov = () => data.govs.find((g) => g.id === ui.gov);
    const curAreas = () => curGov()?.areas || [];
    const curArea = () => curAreas().find((a) => a.id === ui.area);

    function renderGovs() {
      clear(govBox);
      for (const g of data.govs) {
        const active = g.id === ui.gov;
        govBox.append(h("button", {
          class: "nav__item",
          style: {
            width: "100%", textAlign: "start", cursor: "pointer",
            border: "1px solid " + (active ? "#F6D3C7" : "var(--line)"),
            background: active ? "var(--orange-soft)" : "#fff",
            color: active ? "var(--orange-600)" : "var(--text)", justifyContent: "space-between",
          },
          onclick: () => { ui.gov = g.id; ui.area = null; reload(); },
        }, h("span", { class: "row" }, h("span", { html: icon("pin", 16) }), g.name_ar),
           h("span", { class: "small muted" }, num((g.areas || []).length))));
      }
    }

    function renderAreas() {
      clear(areaBox);
      const list = curAreas();
      if (!list.length) { areaBox.append(emptyState({ title: "مفيش مراكز" })); return; }
      for (const a of list) {
        const active = a.id === ui.area;
        areaBox.append(h("button", {
          class: "nav__item",
          style: {
            width: "100%", textAlign: "start", cursor: "pointer",
            border: "1px solid " + (active ? "#F6D3C7" : "var(--line)"),
            background: active ? "var(--orange-soft)" : "#fff",
            color: active ? "var(--orange-600)" : "var(--text)", justifyContent: "space-between",
          },
          onclick: () => { ui.area = a.id; renderAreas(); renderVillages(); },
        },
          h("span", { class: "row" }, h("span", { html: icon("building", 16) }), a.name_ar,
            h("span", { class: "tag", style: { marginInlineStart: "6px" } }, KIND_LABEL[a.kind] || a.kind)),
          h("span", { class: "small muted" }, num((a.villages || []).length))));
      }
    }

    function renderVillages() {
      clear(villageBox);
      const area = curArea();
      const list = area?.villages || [];
      villageBox.append(h("section", { class: "card" },
        h("div", { class: "card__head" },
          h("div", {}, h("h3", {}, area ? area.name_ar : "اختار مركز"),
            h("p", { class: "small muted" }, `${num(list.length)} قرية/عزبة`)),
          h("div", { style: { marginInlineStart: "auto" }, class: "row" },
            h("button", { class: "btn btn--primary btn--sm", onclick: () => editPlace("village", null), "aria-label": "إضافة قرية جديدة" }, "+ قرية"))),
        list.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {}, h("th", {}, "الاسم"), h("th", {}, "الإحداثيات"), h("th", {}, "المزوّدون"), h("th", {}, "الحالة"), h("th", {}, "إجراءات"))),
              h("tbody", {}, ...list.map((v) => h("tr", {},
                h("td", {}, h("b", {}, v.name_ar),
                  v.is_test ? h("span", { class: "tag", style: { marginInlineStart: "6px" } }, "اختباري") : null,
                  v.is_active === false ? h("span", { class: "tag", style: { marginInlineStart: "6px" } }, "معطّل") : null),
                h("td", { class: "small muted" }, v.lat && v.lng ? `${Number(v.lat).toFixed(3)}, ${Number(v.lng).toFixed(3)}` : "—"),
                h("td", {}, (() => {
                  const n = data.coverage[v.id]?.size || 0;
                  return n
                    ? h("span", { class: "pill pill--green" }, `${num(n)} مزوّد`)
                    : h("span", { class: "pill pill--amber" }, "مفيش مزوّد");
                })()),
                h("td", {}, v.is_open ? h("span", { class: "pill pill--green" }, "متاحة") : h("span", { class: "pill pill--amber" }, "قريبًا")),
                h("td", {}, h("div", { class: "row", style: { gap: "6px" } },
                  h("button", { class: "btn btn--ghost btn--sm", onclick: () => editPlace("village", v) }, "تعديل"),
                  h("button", {
                    class: v.is_active === false ? "btn btn--soft btn--sm" : "btn btn--danger btn--sm",
                    "aria-label": `${v.is_active === false ? "تفعيل" : "تعطيل"} ${v.name_ar}`,
                    onclick: () => toggleActive(v),
                  }, v.is_active === false ? "تفعيل" : "تعطيل"))))))))
          : h("div", { class: "card__body" }, emptyState({ icon: "pin", title: "مفيش قرى", text: "ضيف أول قرية في المركز ده." }))));
    }

    /* تعطيل/تفعيل مكان تجريبي أو حقيقي — بيمشي بنفس دالة الحفظ */
    async function toggleActive(v) {
      const next = v.is_active === false;
      const ok = await confirmDialog({
        title: next ? "تفعيل المكان" : "تعطيل المكان",
        message: next ? `«${v.name_ar}» هيرجع يظهر للناس.` : `«${v.name_ar}» هيختفي من التطبيق ومش هيتقبل عليه طلبات.`, 
        confirmText: next ? "تفعيل" : "تعطيل",
        danger: !next,
      });
      if (!ok) return;
      try {
        await rpc(RPCS.placeSave, { p: {
          level: "village",
          id: v.id,
          name_ar: v.name_ar,
          slug: v.slug || slugFor(v.name_ar),
          area_id: curArea()?.id || v.area_id || null,
          governorate_id: curGov()?.id || null,
          lat: v.lat ?? null,
          lng: v.lng ?? null,
          is_open: !!v.is_open,
          is_active: next,
        }});
        toast(next ? "المكان اتفعّل" : "المكان اتعطّل", "ok");
        reload();
      } catch (e) { toast(e.message, "error", 6000); }
    }

    function editPlace(level, row) {
      const name = input({ value: row?.name_ar || "", placeholder: "اسم المكان" });
      const isOpen = h("input", { type: "checkbox", checked: row ? row.is_open : true });
      const isTest = h("input", { type: "checkbox", checked: row ? !!row.is_test : false });
      const lat = input({ value: row?.lat ?? "", placeholder: "30.5", dir: "ltr" });
      const lng = input({ value: row?.lng ?? "", placeholder: "31.7", dir: "ltr" });
      const kindSel = selectEl([
        { value: "markaz", label: "مركز" }, { value: "city", label: "مدينة" },
        { value: "neighborhood", label: "حي" }, { value: "ezba", label: "عزبة" },
      ].map((o) => ({ ...o, selected: o.value === (row?.kind || "markaz") })));

      const parent = level === "village" ? ui.area : level === "area" ? ui.gov : null;

      const m = modal({
        title: row ? "تعديل مكان" : (level === "governorate" ? "محافظة جديدة" : level === "area" ? "مركز/مدينة جديدة" : "قرية جديدة"),
        body: h("div", {},
          field("الاسم", name),
          level === "area" ? field("النوع", kindSel) : null,
          level === "village" ? field("خط العرض", lat, "اختياري — للخريطة والمسافات.") : null,
          level === "village" ? field("خط الطول", lng) : null,
          h("label", { class: "row" }, isOpen, "متاحة للناس دلوقتي"),
          row ? null : h("label", { class: "row", style: { marginTop: "6px" } }, isTest, "مكان اختباري (is_test) — ميتحسبش في الأرقام")),
        footer: [h("button", {
          class: "btn btn--primary",
          onclick: async () => {
            try {
              await rpc(RPCS.placeSave, { p: {
                level,
                ...(row?.id ? { id: row.id } : {}),
                name_ar: name.value.trim(),
                slug: row?.slug || slugFor(name.value),
                ...(level === "governorate" ? {} : {}),
                ...(level === "area" ? { kind: kindSel.value, governorate_id: parent } : {}),
                ...(level === "village" ? { area_id: parent, governorate_id: curGov()?.id || null, lat: lat.value ? Number(lat.value) : null, lng: lng.value ? Number(lng.value) : null } : {}),
                is_open: isOpen.checked,
                is_active: row ? row.is_active !== false : true,
                ...(row ? {} : { is_test: isTest.checked }),
              }});
              toast("تم الحفظ", "ok"); m.close(); reload();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "حفظ")],
      });
    }

    wrap.append(kpiBox, h("div", { class: "grid", style: { gridTemplateColumns: "230px 250px minmax(0,1fr)", alignItems: "start" } },
      h("section", { class: "card card--pad" },
        h("div", { class: "row row--between", style: { marginBottom: "10px" } },
          h("h3", { style: { fontSize: "15px" } }, "المحافظات"),
          h("button", { class: "btn btn--ghost btn--sm", onclick: () => editPlace("governorate", null), "aria-label": "إضافة محافظة" }, "+")),
        govBox),
      h("section", { class: "card card--pad" },
        h("div", { class: "row row--between", style: { marginBottom: "10px" } },
          h("h3", { style: { fontSize: "15px" } }, "المراكز والمدن"),
          h("button", { class: "btn btn--ghost btn--sm", onclick: () => editPlace("area", null), "aria-label": "إضافة مركز أو مدينة" }, "+")),
        areaBox),
      villageBox
    ));

    await reload();
    return wrap;
  },
};
