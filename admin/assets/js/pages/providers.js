/* المزوّدون: الاعتماد والتوثيق والنقاط */
import { RPCS, STATUS, statusOf } from "../config.js";
import { rpc } from "../lib/api.js";
import { h, pill, emptyState, toast, modal, icon, textarea, field, confirmDialog, clear, selectEl } from "../lib/ui.js";
import { listController, kvList } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { loadCatalog, categoryName, villageName } from "../lib/refs.js";
import { money, date, num } from "../lib/format.js";
import { denialOf } from "../lib/ui.js";
import { permissionBody } from "../lib/parts.js";
import { softData } from "../lib/soft.js";

const TABS = [
  { key: "pending", label: "بانتظار المراجعة" },
  { key: "approved", label: "معتمدين" },
  { key: "rejected", label: "مرفوضين" },
  { key: "all", label: "الكل" },
];

async function loadProviders(status) {
  const payload = await rpc(RPCS.providers, { p_status: status });
  const rows = asArray(payload, ["providers"]);
  return { rows, total: rows.length };
}

/* تخصصات المزوّد — قراءة من svc_admin_specializations + حفظ بـsvc_admin_provider_specializations */
async function loadSpecializations(p, box) {
  let all = [];
  const selected = new Set();
  try {
    const specs = await rpc(RPCS.specializations, {});
    all = asArray(specs, ["specializations"]).filter((x) => x.is_active !== false);
    const mine = await rpc(RPCS.providerSpecializationsGet, { p_provider: p.id });
    for (const row of asArray(mine, ["specializations"])) {
      const id = row.specialization_id || row.id;
      if (id) selected.add(id);
    }
  } catch (e) {
    clear(box);
    const dn = denialOf(e);
    box.append(dn
      ? permissionBody(dn.permission || "", { text: "تخصصات المزوّد مش بتتحمّل للحساب ده — مش إنه ملوش تخصصات." })
      : h("div", { class: "small muted" }, "مش قادرين نجيب التخصصات دلوقتي."));
    return;
  }
  if (!all.length) {
    clear(box);
    box.append(h("div", { class: "small muted" }, "مفيش تخصصات معرّفة في الكتالوج لسه."));
    return;
  }
  const groups = {};
  for (const sp of all) {
    const key = sp.service || "خدمات تانية";
    (groups[key] = groups[key] || []).push(sp);
  }
  const boxes = [];
  const ownKey = p.service_name || (groups[p.headline] ? p.headline : null);
  const entries = Object.entries(groups).sort(([a], [b]) => (a === ownKey ? -1 : b === ownKey ? 1 : 0));
  const makeGroup = ([svc, list]) => h("div", { style: { marginBottom: "10px" } },
    h("div", { class: "field__label" }, svc),
    h("div", { class: "row", style: { gap: "8px", flexWrap: "wrap" } },
      ...list.map((sp) => {
        const cb = h("input", { type: "checkbox", checked: selected.has(sp.id) });
        cb.dataset.specId = sp.id;
        boxes.push(cb);
        return h("label", { class: "row", style: { gap: "6px", alignItems: "center", fontSize: "13px" } },
          cb, h("span", {}, sp.name_ar));
      })));
  let ownGroups = entries.filter(([svc]) => svc === ownKey).map(makeGroup);
  let otherGroups = entries.filter(([svc]) => svc !== ownKey).map(makeGroup);
  if (!ownGroups.length && entries.length) {
    ownGroups = [makeGroup(entries[0])];
    otherGroups = entries.slice(1).map(makeGroup);
  }
  const reason = textarea({ placeholder: "سبب التعديل (بيتسجل في سجل التدقيق)", rows: 2 });
  const save = h("button", {
    class: "btn btn--primary btn--sm",
    onclick: async () => {
      const ids = boxes.filter((b) => b.checked).map((b) => b.dataset.specId);
      try {
        await rpc(RPCS.providerSpecializations, {
          p_provider: p.id,
          p_ids: ids,
          p_reason: reason.value.trim() || "تعديل تخصصات من لوحة الإدارة",
        });
        toast("التخصصات اتحفظت", "ok");
      } catch (e) { toast(e.message, "error", 6000); }
    },
  }, "حفظ التخصصات");
  clear(box);
  box.append(h("div", { class: "row row--between", style: { marginBottom: "8px" } },
    h("div", {}, h("b", {}, "التخصصات"), h("div", { class: "small muted" }, "اللي المزوّد بيشتغل فيها جوه خدماته")),
    save), ...ownGroups);
  if (otherGroups.length) {
    box.append(h("details", {},
      h("summary", { class: "small muted", style: { cursor: "pointer", marginBottom: "8px" } },
        `تخصصات خدمات تانية (${num(otherGroups.length)})`),
      ...otherGroups));
  }
  box.append(reason);
}

/* طلب مستند إضافي من المزوّد — إشعار داخل التطبيق + حالة على ملفه */
function requestDocFor(providerId) {
  const kind = selectEl([
    { value: "id_front", label: "بطاقة رقم قومي — وجه" },
    { value: "id_back", label: "بطاقة رقم قومي — ظهر" },
    { value: "selfie", label: "صورة شخصية مع البطاقة" },
    { value: "certificate", label: "شهادة/رخصة مهنة" },
    { value: "medical_license", label: "ترخيص طبي / رخصة مزاولة" },
    { value: "commercial_register", label: "سجل تجاري" },
    { value: "tax_card", label: "بطاقة ضريبية" },
    { value: "address_proof", label: "إثبات سكن" },
    { value: "other", label: "مستند تاني" },
  ]);
  const note = textarea({ rows: 3, placeholder: "المطلوب بالضبط من المزوّد…" });
  const m = modal({
    title: "طلب مستند إضافي",
    body: h("div", {},
      field("نوع المستند", kind),
      field("التفاصيل", note, "المزوّد بيوصله إشعار جوه التطبيق، والمستند بيظهر على ملفه بحالة «مطلوب».")),
    footer: [h("button", {
      class: "btn btn--primary",
      onclick: async () => {
        if (note.value.trim().length < 3) { toast("اكتب المطلوب من المزوّد.", "error"); return; }
        try {
          await rpc(RPCS.docRequest, { p_provider: providerId, p_kind: kind.value, p_note: note.value.trim() });
          toast("الطلب اتبعت للمزوّد", "ok"); m.close();
        } catch (e) { toast(e.message, "error", 6000); }
      },
    }, "إرسال")],
  });
}

async function review(provider, ok, note) {
  await rpc(RPCS.providerReview, { p_provider: provider.id, p_ok: ok, p_note: note || null });
}

export default {
  title: "مقدّمو الخدمات",
  subtitle: "اعتماد المزوّدين، وتوثيقهم، ومتابعة تقييماتهم.",
  async render() {
    await softData(loadCatalog(), null);
    let active = "pending";
    let reload = () => {};

    const tabs = h("div", { class: "seg", style: { marginBottom: "14px", flexWrap: "wrap" } },
      ...TABS.map((t) => h("button", {
        class: t.key === active ? "is-active" : "",
        onclick: (e) => {
          active = t.key;
          [...tabs.children].forEach((b) => b.classList.remove("is-active"));
          e.currentTarget.classList.add("is-active");
          reload();
        },
      }, t.label))
    );

    function openDetail(p) {
      const noteBox = textarea({ placeholder: "ملاحظة للمزوّد (تظهر له لو رفضت)…", rows: 3 });
      const alertBox = h("div", {});
      const showErr = (msg) => {
        alertBox.replaceChildren(h("div", { class: "alert alert--error", role: "alert" }, msg));
      };
      const specBox = h("div", { class: "card card--pad" },
        h("div", { class: "small muted" }, "بنجيب تخصصات المزوّد…"));
      loadSpecializations(p, specBox);
      const body = h("div", { class: "stack" },
        alertBox,
        h("div", { class: "row row--between" },
          h("div", {},
            h("div", { style: { fontSize: "17px", fontWeight: 800 } }, p.display_name || "مزوّد"),
            h("div", { class: "small muted" }, p.headline || categoryName(p.category_id) || "")),
          pill(p.verification_status || p.status, { [p.verification_status || p.status]: statusOf(STATUS.verification, p.verification_status || p.status) })
        ),
        h("div", { class: "card card--pad" },
          kvList([
            ["القسم", p.category_name || categoryName(p.category_id)],
            ["القرية", p.village_name || villageName(p.village_id)],
            ["سنين الخبرة", p.years_experience != null ? `${num(p.years_experience)} سنة` : "—"],
            ["التليفون", p.phone || "—"],
            ["التقييم", p.rating_count ? `${Number(p.rating_avg).toFixed(1)} من ${num(p.rating_count)} تقييم` : "لسه مفيش تقييم"],
            ["شغلانات مكتملة", num(p.completed_orders)],
            ["نقاط الانضباط", num(p.discipline_points)],
            ["تاريخ التسجيل", date(p.created_at)],
            ["نبذة", p.bio || "—"],
          ])
        ),
        h("div", {}, h("div", { class: "field__label" }, "ملاحظة المراجعة"), noteBox),
        specBox
      );

      const m = modal({
        title: "مراجعة مزوّد",
        body,
        footer: [
          h("button", {
            class: "btn btn--primary",
            onclick: async (e) => {
              e.currentTarget.disabled = true;
              try {
                await review(p, true, noteBox.value);
                toast("المزوّد اتاعتمد", "ok");
                m.close(); reload();
              } catch (err) { showErr(err.message || "الاعتماد مرفوض"); }
              finally { e.currentTarget.disabled = false; }
            },
          }, "اعتماد"),
          h("button", {
            class: "btn btn--danger",
            onclick: async (e) => {
              e.currentTarget.disabled = true;
              try {
                await review(p, false, noteBox.value);
                toast("المزوّد اترفض", "ok");
                m.close(); reload();
              } catch (err) { showErr(err.message || "الرفض مش نافع دلوقتي"); }
              finally { e.currentTarget.disabled = false; }
            },
          }, "رفض"),
          h("button", {
            class: "btn btn--ghost",
            onclick: () => requestDocFor(p.id),
          }, "طلب مستند"),
          h("button", {
            class: "btn btn--ghost",
            onclick: async () => {
              const pts = prompt("نقاط الانضباط (مثلاً -10 أو +5):", "-10");
              if (!pts) return;
              try {
                await rpc(RPCS.providerPoints, { p_provider: p.id, p_points: Number(pts), p_note: noteBox.value || null });
                toast("النقاط اتحدّثت", "ok");
                m.close(); reload();
              } catch (e) { toast(e.message, "error"); }
            },
          }, "نقاط انضباط"),
        ],
      });
    }

    const list = listController({
      searchPlaceholder: "ابحث بالاسم أو التليفون أو القرية…",
      load: async ({ search }) => {
        const { rows } = await loadProviders(active);
        const f = search ? rows.filter((p) => JSON.stringify(p).toLowerCase().includes(search.toLowerCase())) : rows;
        return { rows: f, total: f.length };
      },
      columns: [
        { label: "المزوّد", render: (p) => h("div", { class: "cellMain" },
            h("span", { class: "avatar avatar--sm" }, (p.display_name || "؟").slice(0, 2)),
            h("div", { class: "cellMain__text" },
              h("b", {}, p.display_name || "—"),
              h("small", {}, p.category_name || categoryName(p.category_id)))) },
        { label: "القرية", render: (p) => p.village_name || villageName(p.village_id) || "—" },
        { label: "التقييم", align: "end", render: (p) => p.rating_count ? `${Number(p.rating_avg).toFixed(1)} ★` : "—" },
        { label: "شغلانات", align: "end", render: (p) => num(p.completed_orders) },
        { label: "الحالة", render: (p) => pill(p.verification_status || p.status, { [p.verification_status || p.status]: statusOf(STATUS.verification, p.verification_status || p.status) }) },
      ],
      onRowClick: openDetail,
      empty: emptyState({ icon: "wrench", title: "مفيش مزوّدين في الحالة دي · غيّر الفلتر أو استنى تسجيل مزوّد جديد." }),
    });
    reload = list.reload;

    return h("div", {}, tabs, list.node);
  },
};
