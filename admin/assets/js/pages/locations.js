/* الأماكن: محافظات ← مراكز/مدن ← قرى وعزب */
import { RPCS } from "../config.js";
import { rpc, rpcAny, select } from "../lib/api.js";
import { h, emptyState, toast, modal, field, input, selectEl, clear, icon, errorState, confirmDialog } from "../lib/ui.js";
import { num } from "../lib/format.js";
import { kpiCard, sectionCard, permissionState } from "../lib/parts.js";
import { recordSoftFailure } from "../lib/soft.js";
import { can } from "../lib/me.js";

const KIND_LABEL = { markaz: "مركز", city: "مدينة", neighborhood: "حي", village: "قرية", ezba: "عزبة" };

export default {
  title: "الأماكن",
  subtitle: "المحافظات والمراكز والقرى اللي بنشتغل فيها.",
  async render() {
    const wrap = h("div", { class: "stack" });
    const data = { govs: [], coverage: {} };
    const ui = { gov: null, area: null };
    const govBox = h("div", { class: "stack", style: { gap: "6px" } });
    const areaBox = h("div", { class: "stack", style: { gap: "6px" } });
    const villageBox = h("div");
    const kpiBox = h("div", { class: "kpis" });

    /* بوابة الصلاحية: من غير places.read مفيش شاشة أصلاً، ومن غير places.write
       أزرار الفتح والقفل والتعديل والإضافة بتتقفل وبنقول السبب. */
    if (!can("places.read")) {
      wrap.append(permissionState("places.read", {
        title: "الأماكن مقفولة عليك",
        text: "شاشة التغطية الجغرافية محتاجة صلاحية places.read.",
      }));
      return wrap;
    }
    const mayWrite = can("places.write");
    const lockProps = () => (mayWrite ? {} : { disabled: "disabled", title: "محتاج صلاحية places.write" });
    if (!mayWrite) {
      wrap.append(h("div", { class: "card" },
        h("div", { class: "card__body small muted" },
          "الفتح والقفل والتعديل وإضافة الأماكن محتاجين صلاحية places.write — الأزرار دي مقفولة على حسابك.")));
    }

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
      } catch (e) { recordSoftFailure(e); data.coverage = {}; }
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
      if (!list.length) { areaBox.append(emptyState({ title: "مفيش مراكز لسه. ضيف أول مركز." })); return; }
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
            h("button", { ...lockProps(), class: "btn btn--primary btn--sm", onclick: () => editPlace("village", null), "aria-label": "إضافة قرية جديدة" }, "+ قرية"))),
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
                  h("button", { ...lockProps(), class: "btn btn--ghost btn--sm", onclick: () => editPlace("village", v) }, "تعديل"),
                  h("button", {
                    ...lockProps(),
                    class: v.is_active === false ? "btn btn--soft btn--sm" : "btn btn--danger btn--sm",
                    "aria-label": `${v.is_active === false ? "تفعيل" : "تعطيل"} ${v.name_ar}`,
                    onclick: () => toggleActive(v),
                  }, v.is_active === false ? "تفعيل" : "تعطيل"))))))))
          : h("div", { class: "card__body" }, emptyState({ icon: "pin", title: "مفيش قرى", text: "ضيف أول قرية في المركز ده." }))));
    }

    /* تعطيل/تفعيل مكان تجريبي أو حقيقي — بيمشي بنفس دالة الحفظ */
    async function toggleActive(v) {
      if (!mayWrite) { toast("محتاج صلاحية places.write", "error"); return; }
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
      if (!mayWrite) { toast("محتاج صلاحية places.write", "error"); return; }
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
                ...(level === "governorate" ? {} : {}),
                ...(level === "area" ? { kind: kindSel.value, governorate_id: parent } : {}),
                ...(level === "village" ? { area_id: parent, governorate_id: curGov()?.id || null, lat: lat.value ? Number(lat.value) : null, lng: lng.value ? Number(lng.value) : null } : {}),
                is_open: isOpen.checked,
                is_active: row ? row.is_active !== false : true,
                ...(row ? {} : { is_test: isTest.checked }),
              }});
              toast("اتحفظ", "ok"); m.close(); reload();
            } catch (e) { toast(e.message, "error", 6000); }
          },
        }, "حفظ")],
      });
    }

    const browseBox = h("div", { class: "grid--places" },
      h("section", { class: "card card--pad" },
        h("div", { class: "row row--between", style: { marginBottom: "10px" } },
          h("h3", { style: { fontSize: "15px" } }, "المحافظات"),
          h("button", { ...lockProps(), class: "btn btn--ghost btn--sm", onclick: () => editPlace("governorate", null), "aria-label": "إضافة محافظة" }, "+")),
        govBox),
      h("section", { class: "card card--pad" },
        h("div", { class: "row row--between", style: { marginBottom: "10px" } },
          h("h3", { style: { fontSize: "15px" } }, "المراكز والمدن"),
          h("button", { ...lockProps(), class: "btn btn--ghost btn--sm", onclick: () => editPlace("area", null), "aria-label": "إضافة مركز أو مدينة" }, "+")),
        areaBox),
      villageBox
    );

    /* ================= شجرة الأماكن / فتح وقفل المناطق / المقفولة / فحص ================= */
    let view = "browse";
    const VIEWS = [
      { key: "browse", label: "تصفح" },
      { key: "tree", label: "الشجرة" },
      { key: "areas", label: "فتح وقفل المناطق" },
      { key: "closed", label: "المقفولة" },
      { key: "audit", label: "فحص الشجرة" },
    ];
    const viewBox = h("div", { class: "stack" });
    const seg = h("div", { class: "seg", style: { flexWrap: "wrap", marginBlock: "4px" } },
      ...VIEWS.map((v) => h("button", {
        class: v.key === view ? "is-active" : "",
        onclick: (e) => {
          view = v.key;
          [...seg.children].forEach((b) => b.classList.remove("is-active"));
          e.currentTarget.classList.add("is-active");
          renderView();
        },
      }, v.label)));

    const COL_AR = {
      name_ar: "الاسم", name: "الاسم", area_name: "المركز", village_name: "القرية",
      governorate_name: "المحافظة", is_open: "مفتوح", providers_count: "مزوّدون",
      providers: "مزوّدون", interest_count: "اهتمام", orders_count: "طلبات",
      message: "الرسالة", status: "الحالة", will_close: "هتتقفل",
      kind: "النوع", level: "المستوى", count: "العدد", n: "التكرار", created_at: "الوقت",
      last_seen: "آخر ظهور", issue: "المشكلة", detail: "التفاصيل", id: "المعرّف",
    };
    /* مفاتيح داخلية مش للمستخدم */
    const HIDE_COLS = new Set(["id", "area_id", "village_id", "governorate_id", "provider_id"]);
    function genericTable(rows, emptyText) {
      if (!Array.isArray(rows) || !rows.length) return h("div", { class: "card__body" }, emptyState({ icon: "check", title: emptyText || "مفيش ملاحظات على الأماكن دي" }));
      const first = rows.find((r) => r && typeof r === "object") || {};
      const keys = Object.keys(first).filter((k) => !HIDE_COLS.has(k) && (first[k] === null || typeof first[k] !== "object")).slice(0, 7);
      return h("div", { class: "tableWrap" }, h("table", { class: "table" },
        h("thead", {}, h("tr", {}, ...keys.map((k) => h("th", {}, COL_AR[k] || k)))),
        h("tbody", {}, ...rows.slice(0, 200).map((r) => h("tr", {}, ...keys.map((k) => {
          const v = r?.[k];
          return h("td", { class: typeof v === "number" ? "num" : "" }, v === true ? "أيوه" : v === false ? "لأ" : (v === null || v === undefined || v === "" ? "—" : (typeof v === "number" ? num(v) : String(v))));
        }))))));
    }

    function treeCard() {
      const q = input({ placeholder: "دوّر على اسم مركز أو قرية…" });
      const box = h("div", { class: "stack", style: { gap: "2px" } });
      const draw = () => {
        const term = q.value.trim();
        clear(box);
        for (const g of data.govs) {
          const areas = (g.areas || []).map((a) => ({
            a,
            villages: (a.villages || []).filter((v) => !term || String(v.name_ar || "").includes(term)),
          })).filter(({ a, villages }) => !term || String(a.name_ar || "").includes(term) || villages.length);
          if (term && !String(g.name_ar || "").includes(term) && !areas.length) continue;
          box.append(h("div", { class: "row", style: { gap: "8px", paddingBlock: "8px", borderBottom: "1px solid var(--line-2)" } },
            h("span", { html: icon("pin", 16) }),
            h("b", {}, g.name_ar),
            h("span", { class: "small muted" }, `${num((g.areas || []).length)} مركز/مدينة`),
            h("span", { class: "small muted" }, `${num((g.areas || []).reduce((n, a) => n + (a.villages || []).length, 0))} قرية/عزبة`)));
          for (const { a, villages } of areas) {
            box.append(h("div", { style: { paddingInlineStart: "20px", paddingBlock: "5px" } },
              h("div", { class: "row", style: { gap: "6px", flexWrap: "wrap" } },
                h("span", { html: icon("building", 14) }),
                h("span", { style: { fontWeight: 600 } }, a.name_ar),
                a.kind ? h("span", { class: "tag" }, KIND_LABEL[a.kind] || a.kind) : null,
                h("span", { class: "small muted" }, `${num(villages.length)} قرية/عزبة`),
                !a.is_open ? h("span", { class: "pill pill--amber" }, "مقفول") : null),
              villages.length ? h("div", { style: { paddingInlineStart: "20px", display: "flex", flexWrap: "wrap", gap: "5px", marginTop: "5px" } },
                ...villages.slice(0, 60).map((v) => h("span", { class: "tag" }, v.name_ar)),
                villages.length > 60 ? h("span", { class: "small muted" }, `+${num(villages.length - 60)}`) : null) : null));
          }
        }
        if (!box.children.length) box.append(emptyState({ icon: "pin", title: "مفيش نتايج", text: "جرّب اسم تاني." }));
      };
      q.addEventListener("input", draw);
      draw();
      return sectionCard({
        title: "شجرة الأماكن",
        subtitle: "محافظة ← مركز/مدينة ← قرى وعزب",
        body: h("div", { class: "card__body" }, h("div", { class: "stack" }, field("بحث", q), box)),
      });
    }

    function closedCard() {
      const closed = [];
      for (const g of data.govs) {
        for (const a of (g.areas || [])) {
          if (!a.is_open) closed.push({ level: "area", row: a, gov: g });
          for (const v of (a.villages || [])) if (!v.is_open) closed.push({ level: "village", row: v, gov: g, area: a });
        }
      }
      const openPlace = async (item) => {
        if (!mayWrite) { toast("محتاج صلاحية places.write", "error"); return; }
        const ok = await confirmDialog({
          title: "فتح المكان",
          message: `«${item.row.name_ar}» هيظهر للناس ويبقى متاح للطلبات.`,
          confirmText: "افتح",
        });
        if (!ok) return;
        try {
          if (item.level === "area") {
            const res = await rpcAny([RPCS.areaSetOpen], { p_area: item.row.id, p_open: true });
            if (!res.ok) {
              await rpc(RPCS.placeSave, { p: { level: "area", id: item.row.id, name_ar: item.row.name_ar, kind: item.row.kind || "markaz", governorate_id: item.gov.id, is_open: true, is_active: item.row.is_active !== false } });
            }
          } else {
            await rpc(RPCS.placeSave, { p: { level: "village", id: item.row.id, name_ar: item.row.name_ar, area_id: item.area.id, governorate_id: item.gov.id, lat: item.row.lat ?? null, lng: item.row.lng ?? null, is_open: true, is_active: item.row.is_active !== false } });
          }
          toast("المكان اتفتح", "ok");
          await reload();
          renderView();
        } catch (e) { toast(e.message, "error", 7000); }
      };
      return sectionCard({
        title: `أماكن مقفولة (${num(closed.length)})`,
        subtitle: "is_open مش متفعّل — مش ظاهرة للمستخدمين ومش بتتقبل طلبات",
        body: closed.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {}, h("th", {}, "الاسم"), h("th", {}, "النوع"), h("th", {}, "التابع لـ"), h("th", {}, "إجراء"))),
              h("tbody", {}, ...closed.map((item) => h("tr", {},
                h("td", {}, h("b", {}, item.row.name_ar)),
                h("td", {}, item.level === "area" ? (KIND_LABEL[item.row.kind] || "مركز") : (KIND_LABEL[item.row.kind] || "قرية")),
                h("td", { class: "small muted" }, item.level === "area" ? item.gov.name_ar : `${item.area.name_ar} · ${item.gov.name_ar}`),
                h("td", {}, h("button", { ...lockProps(), class: "btn btn--primary btn--sm", onclick: () => openPlace(item) }, "افتح")))))))
          : h("div", { class: "card__body" }, emptyState({ icon: "check", title: "مفيش أماكن مقفولة", text: "كل الأماكن مفتوحة دلوقتي." })),
      });
    }

    function areasCard() {
      const statusBox = h("div", { class: "stack" });
      const reportBox = h("div", { class: "stack" });
      const autoBox = h("div", { class: "stack" });

      async function loadStatus() {
        clear(statusBox);
        const res = await rpcAny([RPCS.areaOpenStatus], {});
        if (!res.ok) {
          statusBox.append(emptyState({
            icon: "clock",
            title: "svc_area_open_status لسه مش نازلة",
            text: "أول ما 083 تنزل هتظهر حالة كل مركز وعدد المزوّدين والاهتمام. لحد ساعتها استخدم «المقفولة» و«تصفح».",
          }));
          return;
        }
        const rows = Array.isArray(res.data) ? res.data : (res.data?.areas || []);
        statusBox.append(genericTable(rows, "مفيش مراكز لسه. ضيف أول مركز."));
        const withActions = h("div", { class: "tableWrap" }, h("table", { class: "table" },
          h("thead", {}, h("tr", {}, h("th", {}, "المركز"), h("th", {}, "الحالة"), h("th", {}, "إجراء"))),
          h("tbody", {}, ...rows.slice(0, 300).map((r) => {
            const id = r.id || r.area_id;
            const open = r.is_open;
            return h("tr", {},
              h("td", {}, h("b", {}, r.name_ar || r.name || "—")),
              h("td", {}, open ? h("span", { class: "pill pill--green" }, "مفتوح") : h("span", { class: "pill pill--amber" }, "مقفول")),
              h("td", {}, h("button", {
                ...lockProps(),
                class: open ? "btn btn--danger btn--sm" : "btn btn--primary btn--sm",
                onclick: async () => {
                  try {
                    const res2 = await rpcAny([RPCS.areaSetOpen], { p_area: id, p_open: !open });
                    if (!res2.ok) throw res2.error || new Error("الدالة مش متاحة");
                    toast(!open ? "المركز اتفتح" : "المركز اتقفل", "ok");
                    await reload();
                    await loadStatus();
                  } catch (e) { toast(e.message, "error", 7000); }
                },
              }, open ? "اقفل" : "افتح")));
          }))));
        statusBox.append(sectionCard({ title: "فتح/قفل", body: withActions }));
      }

      const autoBtn = h("button", {
        class: "btn btn--soft btn--sm",
        onclick: async () => {
          clear(autoBox);
          try {
            const res = await rpcAny([RPCS.areasAutoclose], { p_dry_run: true });
            if (!res.ok) throw res.error || new Error("الدالة مش متاحة");
            const rows = Array.isArray(res.data) ? res.data : (res.data?.areas || res.data?.closed || []);
            toast("دي معاينة بس، ومفيش حاجة اتقفلت.", "ok");
            autoBox.append(genericTable(rows, "مفيش مراكز هتتقفل"));
          } catch (e) { toast(e.message, "error", 7000); }
        },
      }, "معاينة الإغلاق التلقائي (dry-run)");
      const autoNote = h("div", { class: "small muted" },
        "الزرار ده معاينة بس — بيتبعت بـ p_dry_run = true ومستحيل يقفل أي مركز. التنفيذ الحقيقي مش من اللوحة، ومحتاج أمر صريح من الباك اند.");

      const reportBtn = h("button", {
        class: "btn btn--soft btn--sm",
        onclick: async () => {
          clear(reportBox);
          try {
            const res = await rpcAny([RPCS.providersPerArea], {});
            if (!res.ok) throw res.error || new Error("الدالة مش متاحة");
            const rows = Array.isArray(res.data) ? res.data : (res.data?.areas || []);
            reportBox.append(genericTable(rows, "مفيش بيانات في الفترة دي."));
          } catch (e) { toast(e.message, "error", 7000); }
        },
      }, "تقرير المزوّدين لكل مركز");

      loadStatus();
      return h("div", { class: "stack" },
        sectionCard({
          title: "حالة المراكز",
          subtitle: "من svc_area_open_status — المزوّدون والاهتمام ورسالة عربية لكل مركز",
          body: h("div", { class: "card__body" }, h("div", { class: "stack" },
            h("div", { class: "row", style: { flexWrap: "wrap", gap: "8px" } }, autoBtn, reportBtn),
            autoNote, autoBox, reportBox, statusBox)),
        }));
    }

    /* svc_areas_tree_audit بترجع {counts:{governorates,areas,villages}, duplicate_area_names[], duplicate_village_names[], villages_without_area[], areas_without_governorate[]} */
    const AUDIT_LABELS = {
      duplicate_area_names: "أسماء مراكز مكررة",
      duplicate_village_names: "أسماء قرى مكررة",
      villages_without_area: "قرى بدون مركز",
      areas_without_governorate: "مراكز بدون محافظة",
    };
    function auditCard() {
      const box = h("div", { class: "stack" });
      const btn = h("button", {
        class: "btn btn--primary",
        onclick: async () => {
          clear(box);
          try {
            const res = await rpcAny([RPCS.areasTreeAudit], {});
            if (!res.ok) throw res.error || new Error("الدالة مش متاحة");
            const d = res.data;
            if (Array.isArray(d)) { box.append(genericTable(d, "الشجرة سليمة. مفيش ملاحظات.")); return; }
            const counts = d?.counts || {};
            box.append(h("div", { class: "card card--pad" },
              h("div", { class: "kv" }, h("span", {}, "المحافظات"), h("b", {}, num(counts.governorates))),
              h("div", { class: "kv" }, h("span", {}, "المراكز والمدن"), h("b", {}, num(counts.areas))),
              h("div", { class: "kv" }, h("span", {}, "القرى والعزب"), h("b", {}, num(counts.villages)))));
            let issues = 0;
            for (const [key, label] of Object.entries(AUDIT_LABELS)) {
              const rows = Array.isArray(d?.[key]) ? d[key] : [];
              if (!rows.length) continue;
              issues += rows.length;
              const clean = rows.map((r) => ({ name: r.name || r.name_ar || "—", count: r.n ?? r.count ?? 1 }));
              box.append(sectionCard({
                title: `${label} (${num(rows.length)})`,
                body: h("div", { class: "card__body" }, genericTable(clean, "مفيش")),
              }));
            }
            if (!issues) box.append(h("div", { class: "card__body" }, emptyState({ icon: "check", title: "الشجرة سليمة. مفيش ملاحظات." })));
          } catch (e) { toast(e.message, "error", 7000); }
        },
      }, "افحص الشجرة دلوقتي");
      return sectionCard({
        title: "فحص شجرة الأماكن",
        subtitle: "svc_areas_tree_audit — بيدوّر على قرى بدون مركز، تكرار أسماء، وإحداثيات ناقصة",
        body: h("div", { class: "card__body" }, h("div", { class: "stack" }, btn, box)),
      });
    }

    function renderView() {
      browseBox.style.display = view === "browse" ? "" : "none";
      clear(viewBox);
      if (view === "tree") viewBox.append(treeCard());
      else if (view === "areas") viewBox.append(areasCard());
      else if (view === "closed") viewBox.append(closedCard());
      else if (view === "audit") viewBox.append(auditCard());
    }

    wrap.append(kpiBox, seg, browseBox, viewBox);
    try {
      renderView();
      await reload();
    } catch (e) {
      /* أي فشل لازم يبان برسالة، مفيش شاشة فاضية */
      wrap.replaceChildren(errorState(e, () => location.reload()));
    }
    return wrap;
  },
};
