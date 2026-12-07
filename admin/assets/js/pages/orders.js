/* الطلبات والعروض والشغلانات */
import { RPCS, STATUS, statusOf } from "../config.js";
import { rpc } from "../lib/api.js";
import { h, pill, emptyState, toast, icon, modal, selectEl, textarea, field } from "../lib/ui.js";
import { sectionCard, listController, kvList } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { loadCatalog, loadPlaces, serviceName, villageName, allVillages } from "../lib/refs.js";
import { money, date, relTime, num, pct } from "../lib/format.js";
import { softData, recordSoftFailure } from "../lib/soft.js";
import { can } from "../lib/me.js";

const TABS = [
  { key: "all", label: "الكل" },
  { key: "sent", label: "مفتوحة" },
  { key: "quoted", label: "وصلتها عروض" },
  { key: "agreed", label: "متفق عليها" },
  { key: "in_progress", label: "جاري التنفيذ" },
  { key: "completed", label: "مكتملة" },
  { key: "cancelled", label: "ملغية" },
  { key: "disputed", label: "نزاعات" },
];

async function loadOrders(status = "all", villageId = null) {
  const payload = await rpc(RPCS.orders, { p_status: status, p_limit: 300, ...(villageId ? { p_village: villageId } : {}) });
  const rows = asArray(payload, ["orders", "requests"]);
  return { rows, total: rows.length, raw: payload };
}

function orderTitle(o) {
  return o.service_name || serviceName(o.service_id) || o.category_name || "طلب خدمة";
}

function orderPrice(o) {
  return o.final_price ?? o.agreed_price ?? o.estimate_max ?? null;
}


function offersTable(quotes) {
  const head = h("tr", {},
    h("th", {}, "المزوّد"), h("th", {}, "السعر"), h("th", {}, "الحالة"), h("th", {}, "التاريخ"));
  const trs = quotes.map((q) => {
    const meta = [String(q.includes || q.description || "").slice(0, 50),
      q.duration_min ? `${num(q.duration_min)} دقيقة` : (q.eta || "")].filter(Boolean).join(" · ");
    return h("tr", {},
      h("td", {}, h("b", {}, q.provider_name || "مزوّد"), meta ? h("div", { class: "small muted" }, meta) : null),
      h("td", { class: "num" }, q.price != null ? money(q.price) : "—"),
      h("td", {}, pill(q.status, { [q.status]: statusOf(STATUS.quote, q.status) })),
      h("td", { class: "small muted" }, q.created_at ? date(q.created_at) : "—"));
  });
  return h("div", { class: "tableWrap" },
    h("table", { class: "table" }, h("thead", {}, head), h("tbody", {}, ...trs)));
}


const EVENT_KIND = {
  offer: "عرض سعر", accept: "اتفاق", counter: "تفاوض", cancel: "إلغاء",
  status: "تغيير حالة", message: "رسالة", system: "نظام", complete: "إتمام",
  dispute: "نزاع", refund: "استرداد", collect: "تحصيل", created: "إنشاء الطلب",
  job: "شغلانة",
};
const ACTOR_AR = { resident: "العميل", provider: "المزوّد", admin: "الإدارة", system: "النظام" };

function eventLabel(e) {
  if (e.kind === "offer") return e.actor === "resident" ? "نشر الطلب" : "عرض سعر";
  if (e.kind === "accept") return "اتفاق على السعر";
  return EVENT_KIND[e.kind] || e.kind || "حدث";
}

function timelineBlock(events) {
  const rows = asArray(events).filter(Boolean);
  if (!rows.length) {
    return h("div", { class: "card__body" },
      emptyState({ icon: "clock", title: "مفيش أحداث مسجّلة", text: "الأحداث بتتسجل من لحظة نشر الطلب." }));
  }
  return h("div", { class: "card__body" },
    h("div", { class: "timeline" }, ...rows.map((e) => h("div", { class: "timeline__row" },
      h("span", { class: "timeline__dot" }),
      h("div", { class: "timeline__body" },
        h("div", { class: "row", style: { gap: "8px", alignItems: "baseline", flexWrap: "wrap" } },
          h("b", {}, eventLabel(e)),
          e.price != null ? h("span", { class: "small", style: { color: "var(--orange-600)", fontWeight: 700 } }, money(e.price)) : null,
          e.actor ? h("span", { class: "small muted" }, ACTOR_AR[e.actor] || e.actor) : null),
        e.body ? h("div", { class: "small", style: { marginTop: "2px" } }, String(e.body)) : null,
        h("div", { class: "small muted", style: { marginTop: "2px" } }, date(e.created_at, { withTime: true })))))));
}

function messagesBlock(messages) {
  const rows = asArray(messages).filter(Boolean).slice(-8);
  if (!rows.length) return null;
  return sectionCard({
    title: "المحادثة",
    subtitle: "آخر الرسائل بين العميل والمزوّد",
    body: h("div", { class: "card__body" }, h("div", { class: "stack", style: { gap: "8px" } },
      ...rows.map((m) => h("div", {},
        h("div", { class: "row", style: { gap: "8px", alignItems: "baseline" } },
          h("b", { class: "small" }, ACTOR_AR[m.role] || (m.kind === "system" ? "النظام" : m.role || "—")),
          h("span", { class: "small muted" }, date(m.created_at, { withTime: true }))),
        h("div", { class: "small" }, String(m.body || "—")))))),
  });
}

/* التدخّل الإداري على الطلب: إلغاء أو إنهاء — بسبب إلزامي بيتسجل في التدقيق */
function interveneDialog(o, action, parentModal) {
  const label = action === "cancel" ? "إلغاء الطلب" : "إنهاء الطلب (expire)";
  const reason = textarea({ rows: 3, placeholder: "سبب الإجراء (إلزامي)…" });
  const m = modal({
    title: label,
    body: h("div", {},
      h("p", { class: "small muted" },
        `الطلب: ${o.code || "—"} · ${orderTitle(o)}. الإجراء بيتسجل في سجل التدقيق باسمك ووقته، والقيم قبل وبعد بتتحفظ.`),
      field("السبب", reason)),
    footer: [
      h("button", { class: "btn btn--ghost", onclick: () => m.close() }, "رجوع"),
      h("button", {
        class: "btn btn--danger",
        onclick: async () => {
          const note = reason.value.trim();
          if (note.length < 5) { toast("اكتب سبب واضح (٥ حروف على الأقل)", "error"); return; }
          try {
            await rpc(RPCS.orderIntervene, { p_order: o.id, p_action: action, p_reason: note });
            toast("تم تنفيذ الإجراء", "ok");
            m.close();
            parentModal?.close?.();
            window.dispatchEvent(new HashChangeEvent("hashchange"));
          } catch (e) { toast(e.message, "error", 7000); }
        },
      }, "تأكيد"),
    ],
  });
}

const INTERVENE_BLOCKED = ["completed", "cancelled", "expired"];

export async function openOrderDetail(o) {
  let detail = null;
  try { detail = await rpc(RPCS.orderDetail, { p_order: o.id }); } catch (e) { recordSoftFailure(e); detail = null; }
  const src = detail?.order || detail || {};
  const merged = { ...o, ...Object.fromEntries(Object.entries(src).filter(([, v]) => v !== null && v !== undefined)) };
  const quotes = asArray(detail?.quotes || detail?.offers || o.quotes, ["quotes", "offers"]);
  const job = detail?.job || (Array.isArray(detail?.jobs) ? detail.jobs[0] : null);

  const body = h("div", { class: "stack" },
    h("div", { class: "row row--between" },
      h("div", {},
        h("div", { style: { fontSize: "17px", fontWeight: 800 } }, orderTitle(merged)),
        h("div", { class: "small muted" }, `كود الطلب: ${merged.code || "—"}`)
      ),
      pill(merged.status, { [merged.status]: statusOf(STATUS.order, merged.status) })
    ),
    h("div", { class: "card card--pad" },
      kvList([
        ["الوصف", merged.description || "—"],
        ["القرية / المنطقة", merged.village_name || villageName(merged.village_id) || merged.address_text || "—"],
        ["العميل", merged.resident_name || merged.resident_phone || (merged.resident_id ? String(merged.resident_id).slice(0, 8) : "—")],
        ["المزوّد", merged.provider_name || (merged.provider_id ? String(merged.provider_id).slice(0, 8) : "لسه مش متحدد")],
        ["السعر المتفق", merged.agreed_price != null ? money(merged.agreed_price) : "—"],
        ["السعر النهائي", merged.final_price != null ? money(merged.final_price) : "—"],
        ["الموعد", merged.scheduled_at ? date(merged.scheduled_at, { withTime: true }) : "—"],
        ["اتعمل", date(merged.created_at, { withTime: true })],
        merged.cancel_reason ? ["سبب الإلغاء", merged.cancel_reason] : null,
        merged.cancel_note ? ["ملاحظة الإلغاء", merged.cancel_note] : null,
        merged.collected_amount != null ? ["المحصّل من العميل", money(merged.collected_amount)] : null,
        merged.collected_at ? ["تاريخ التحصيل", date(merged.collected_at, { withTime: true })] : null,
      ].filter(Boolean))
    ),

    sectionCard({
      title: `العروض (${num(quotes.length)})`,
      subtitle: "كل عرض بحالته وسعره",
      body: quotes.length ? offersTable(quotes) : h("div", { class: "card__body" }, emptyState({ icon: "inbox", title: "لسه مفيش عروض", text: "الطلب ممكن يكون لسه متبعتش للمزوّدين." })),
    }),

    sectionCard({
      title: "الخط الزمني",
      subtitle: "كل خطوة على الطلب بوقتها وفاعلها",
      body: timelineBlock(detail?.events),
    }),

    detail?.receipt ? sectionCard({
      title: "الإيصال",
      body: h("div", { class: "card__body" },
        kvList([
          ["رقم الإيصال", detail.receipt.receipt_no || "—"],
          ["المبلغ", money(detail.receipt.amount)],
          ["طريقة الدفع", detail.receipt.payment_method || "—"],
          ["نسبة العمولة", pct((detail.receipt.commission_rate || 0) * 100, { decimals: 0 })],
          ["قيمة العمولة", money(detail.receipt.commission_amount)],
          ["تاريخ الإصدار", detail.receipt.issued_at ? date(detail.receipt.issued_at, { withTime: true }) : "—"],
        ]))
    }) : null,

    messagesBlock(detail?.messages),

    job ? sectionCard({
      title: "الشغلانة",
      body: h("div", { class: "card__body" },
        kvList([
          ["كود الشغلانة", job.code || "—"],
          ["الحالة", statusOf(STATUS.order, job.status).label],
          ["السعر المتفق", job.agreed_price != null ? money(job.agreed_price) : "—"],
          ["السعر النهائي", job.final_price != null ? money(job.final_price) : "—"],
          ["العمولة", job.commission != null ? money(job.commission) : "—"],
          ["حالة العمولة", statusOf(STATUS.commission, job.commission_status).label],
          ["اتعملت", job.created_at ? date(job.created_at, { withTime: true }) : "—"],
          ["اكتملت", job.completed_at ? date(job.completed_at, { withTime: true }) : "—"],
        ]))
    }) : null
  );

  const canIntervene = can("orders.intervene") && !INTERVENE_BLOCKED.includes(String(merged.status || ""));
  const m = modal({ title: "تفاصيل الطلب", body, footer: [
    canIntervene ? h("button", { class: "btn btn--danger", onclick: () => interveneDialog(merged, "cancel", m) }, "إلغاء الطلب") : null,
    canIntervene ? h("button", { class: "btn btn--soft", onclick: () => interveneDialog(merged, "expire", m) }, "إنهاء الطلب") : null,
    h("button", { class: "btn btn--ghost", onclick: () => m.close() }, "إغلاق"),
  ].filter(Boolean) });
}

export default {
  title: "الطلبات والعروض",
  subtitle: "كل طلب من لحظة نشره لحد إتمامه",
  async render() {
    await Promise.all([softData(loadCatalog(), null), softData(loadPlaces(), null)]);
    let active = "all";
    let areaFilter = "";
    let serviceFilter = "";
    const areaSel = selectEl([{ value: "", label: "كل المناطق" }]);
    const serviceSel = selectEl([{ value: "", label: "كل الخدمات" }]);
    areaSel.addEventListener("change", () => { areaFilter = areaSel.value; list.reload(); });
    serviceSel.addEventListener("change", () => { serviceFilter = serviceSel.value; list.reload(); });
    let optionsFilled = false;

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

    const list = listController({
      pageSize: 20,
      searchPlaceholder: "ابحث بكود الطلب أو الوصف أو المنطقة…",
      load: async ({ search }) => {
        const { rows } = await loadOrders(active, areaFilter || null);
        if (!optionsFilled) {
          const villages = allVillages().map((v) => ({ id: v.id, name: v.name })).sort((a, b) => String(a.name).localeCompare(String(b.name), "ar"));
          const svcs = [...new Set(rows.map((o) => o.service_name).filter(Boolean))].sort();
          for (const v of villages) areaSel.append(h("option", { value: v.id, selected: areaFilter === v.id }, v.name));
          for (const sv of svcs) serviceSel.append(h("option", { value: sv, selected: serviceFilter === sv }, sv));
          optionsFilled = true;
        }
        let filtered = rows;
        if (serviceFilter) filtered = filtered.filter((o) => o.service_name === serviceFilter);
        if (search) filtered = filtered.filter((o) => JSON.stringify(o).toLowerCase().includes(search.toLowerCase()));
        return { rows: filtered, total: filtered.length };
      },
      columns: [
        { label: "الطلب", render: (o) => h("div", { class: "cellMain" },
            h("div", { class: "cellMain__text" },
              h("b", {}, orderTitle(o)),
              h("small", {}, `${o.code || ""}${o.description ? " · " + String(o.description).slice(0, 40) : ""}`))) },
        { label: "المنطقة", render: (o) => o.village_name || villageName(o.village_id) || "—" },
        { label: "القيمة", align: "end", render: (o) => orderPrice(o) != null ? money(orderPrice(o)) : "—" },
        { label: "الحالة", render: (o) => pill(o.status, { [o.status]: statusOf(STATUS.order, o.status) }) },
        { label: "التاريخ", render: (o) => h("span", { class: "small muted", title: date(o.created_at, { withTime: true }) }, relTime(o.created_at)) },
      ],
      onRowClick: openOrderDetail,
      empty: emptyState({ icon: "inbox", title: "مفيش طلبات في الحالة دي", text: "لما يجي طلب جديد هتلاقيه هنا فورًا." }),
    });

    return h("div", {},
      tabs,
      h("div", { class: "row", style: { gap: "10px", marginBottom: "14px", flexWrap: "wrap" } },
        h("div", { style: { minWidth: "180px" } }, h("div", { class: "field__label" }, "المنطقة"), areaSel),
        h("div", { style: { minWidth: "180px" } }, h("div", { class: "field__label" }, "الخدمة"), serviceSel)),
      list.node);
  },
};
