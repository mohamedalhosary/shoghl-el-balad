/* أجزاء مشتركة: بطاقات مؤشر، قوائم بجداول وفلاتر */
import { h, table, pager, emptyState, errorState, skeletonRows, icon, selectEl, pill } from "./ui.js";
import { denialOf } from "./denial.js";
import { num } from "./format.js";
import { refsFallbackNotes } from "./refs.js";

export function kpiCard({ label, value, icon: ic = "chart", tone = "", foot, trend, onclick }) {
  return h("div", { class: `kpi ${tone ? "kpi--" + tone : ""}`, onclick, style: onclick ? { cursor: "pointer" } : null },
    h("div", { class: "kpi__top" },
      h("span", { class: "kpi__label" }, label),
      h("span", { class: "kpi__chip", html: icon(ic, 19) })
    ),
    h("div", { class: "kpi__value", html: value }),
    foot || trend ? h("div", { class: "kpi__foot" }, trend || null, foot ? h("span", {}, foot) : null) : null
  );
}

export function sectionCard({ title, subtitle, actions, body, foot }) {
  return h("section", { class: "card" },
    title ? h("div", { class: "card__head" },
      h("div", {}, h("h3", {}, title), subtitle ? h("p", { class: "small muted" }, subtitle) : null),
      actions ? h("div", { style: { marginInlineStart: "auto" }, class: "row" }, actions) : null
    ) : null,
    body,
    foot || null
  );
}

/**
 * قائمة بجدول + بحث + فلاتر + ترقيم.
 * load({search, page, filters}) → {rows, total}
 */
export function listController({
  load,
  columns,
  searchPlaceholder = "بحث…",
  filters = [],
  pageSize = 20,
  onRowClick,
  empty,
  toolbarExtra,
  onData,
}) {
  let page = 1;
  let search = "";
  let filterValues = {};
  let rows = [];
  let total = 0;
  let loading = false;

  const body = h("div");
  const foot = h("div");
  const searchInput = h("input", {
    type: "search",
    placeholder: searchPlaceholder,
    oninput: debounce((e) => { search = e.target.value.trim(); page = 1; reload(); }, 320),
  });

  const filterEls = filters.map((f) => {
    const el = f.type === "select"
      ? selectEl([{ value: "", label: f.label }, ...f.options], {
          onchange: (e) => { filterValues[f.key] = e.target.value; page = 1; reload(); },
        })
      : h("input", {
          type: f.type || "text",
          placeholder: f.label,
          oninput: debounce((e) => { filterValues[f.key] = e.target.value.trim(); page = 1; reload(); }, 320),
        });
    el.style.maxWidth = f.width || "190px";
    return el;
  });

  const toolbar = h("div", { class: "toolbar" },
    h("div", { class: "search" }, searchInput),
    ...filterEls,
    toolbarExtra || null
  );

  async function reload() {
    if (loading) return;
    loading = true;
    body.replaceChildren(skeletonRows(5));
    foot.replaceChildren();
    try {
      const res = await load({ search, page, pageSize, filters: filterValues });
      rows = res.rows || [];
      total = res.total ?? rows.length;
      onData?.(rows);
      const start = (page - 1) * pageSize;
      const pageRows = rows.slice(start, start + pageSize);
      body.replaceChildren(table({ columns, rows: pageRows, onRowClick, empty }));
      if (total > pageSize) foot.replaceChildren(pager({ total, page, pageSize, onPage: (p) => { page = p; reload(); } }));
    } catch (e) {
      body.replaceChildren(errorState(e, reload));
    } finally {
      loading = false;
    }
  }

  const node = h("div", { class: "card" }, toolbar, body, foot);
  // أول تحميل
  setTimeout(reload, 0);
  return { node, reload, get rows() { return rows; } };
}

export function debounce(fn, ms = 300) {
  let t;
  return (...a) => { clearTimeout(t); t = setTimeout(() => fn(...a), ms); };
}

export function statusPill(map, key) { return pill(key, map); }

export function kvList(pairs) {
  return h("div", {}, ...pairs.map(([k, v]) =>
    h("div", { class: "kv" }, h("span", {}, k), h("b", {}, v ?? "—"))));
}

export function statRow(items) {
  return h("div", { class: "kpis" }, ...items.map((i) => kpiCard(i)));
}

export function metricNote(text) {
  return h("p", { class: "small muted", style: { marginTop: "8px" } }, text);
}

export function num0(v) { return num(v); }

export function emptyBlock(title, text) { return emptyState({ title, text }); }

/* بوابة صلاحية على مستوى الشاشة: الشاشة المقفولة بتقول إنها مقفولة،
   مش بتوري أصفار وتخلّي المستخدم يفتكر إن مفيش بيانات. */
export function permissionBody(perms, { text } = {}) {
  const list = (Array.isArray(perms) ? perms : [perms]).filter(Boolean);
  return h("div", { class: "card__body" },
    list.length
      ? h("p", { class: "small", dir: "ltr", style: { margin: "0 0 6px", fontFamily: "ui-monospace, SFMono-Regular, Menlo, monospace" } }, list.join(" / "))
      : null,
    h("p", { class: "small", style: { margin: "0 0 6px", lineHeight: "1.9" } },
      text || "الحساب اللي داخل مش معاه الصلاحية دي، فمفيش أي بيانات بتتحمّل هنا."),
    h("p", { class: "small muted", style: { margin: 0, lineHeight: "1.9" } },
      "دي مش «مفيش بيانات» — دي صلاحية ناقصة. كلّم مدير النظام لو المفروض تكون معاك."));
}

/* جسم فشل جاهز لأي قسم: رفض صلاحية → كارت صلاحية باسم الصلاحية،
   أي فشل تاني (شبكة/٥٠٠) → «حصلت مشكلة» + «جرّب تاني» والجلسة بتفضل. */
export function failureBody(err, perm, text) {
  const dn = denialOf(err);
  if (dn) return permissionBody(dn.permission || perm, { text });
  return h("div", { class: "card__body" }, errorState(err, () => location.reload()));
}

export function permissionState(perms, { title = "مش عندك صلاحية للشاشة دي", text } = {}) {
  return sectionCard({
    title,
    subtitle: "الشاشة مقفولة — صلاحية ناقصة، مش بيانات فاضية",
    body: permissionBody(perms, { text }),
  });
}

/* =========================================================
   القراءة من الجداول بدل الدالة مش حالة عادية — لازم تبان
   بسببها. بترجع null لو مفيش مسار بديل حصل.
   ========================================================= */
export function refsNotice() {
  const notes = refsFallbackNotes();
  if (!notes.length) return null;
  return h("div", { class: "alert alert--warn", style: { marginBottom: "10px" } },
    h("b", {}, "القراءة مباشرة من الجداول — النداء الأساسي فشل."),
    h("div", { class: "small", style: { marginTop: "4px" } },
      ...notes.map((n) => h("div", {}, `${n.source}: ${n.reason}${n.detail ? " — " + n.detail : ""}`))));
}
