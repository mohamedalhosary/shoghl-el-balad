/* أدوات الواجهة: عناصر، أيقونات، جداول، نوافذ، تنبيهات، رسوم */
import { num, money, pct } from "./format.js";
import { denialOf } from "./denial.js";

/* ---------------- DOM ---------------- */
/* نص تقني (إنجليزي/معرّف/إيميل/رقم) بيتعزل اتجاهه جوه السياق العربي */
const AR_CHARS = /[\u0600-\u06FF]/;
const TECH_TOKEN = /^[\x21-\x7E\u00A0-\u02FF]{2,48}$/;
function dirFix(c) {
  if (typeof c !== "string") return c;
  const t = c.trim();
  if (!t || t.length > 48) return c;
  if (AR_CHARS.test(t)) return c;
  if (/\s/.test(t)) return c;
  if (!TECH_TOKEN.test(t)) return c;
  if (!/[A-Za-z0-9]/.test(t)) return c;
  const bdi = document.createElement("bdi");
  bdi.setAttribute("dir", "ltr");
  bdi.textContent = c;
  return bdi;
}

export function h(tag, attrs = {}, ...children) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs || {})) {
    if (v === null || v === undefined || v === false) continue;
    if (k === "class") el.className = v;
    else if (k === "html") el.innerHTML = v;
    else if (k === "dataset") Object.assign(el.dataset, v);
    else if (k.startsWith("on") && typeof v === "function") el.addEventListener(k.slice(2).toLowerCase(), v);
    else if (k === "style" && typeof v === "object") Object.assign(el.style, v);
    else el.setAttribute(k, v === true ? "" : v);
  }
  for (const c of children.flat(Infinity)) {
    if (c === null || c === undefined || c === false) continue;
    if (c.nodeType) { el.append(c); continue; }
    const fixed = dirFix(c);
    el.append(fixed && fixed.nodeType ? fixed : document.createTextNode(String(c)));
  }
  return el;
}

export const $ = (sel, root = document) => root.querySelector(sel);
export const $$ = (sel, root = document) => Array.from(root.querySelectorAll(sel));

export function clear(node) { while (node.firstChild) node.removeChild(node.firstChild); return node; }

/* ---------------- أيقونات ---------------- */
const ICONS = {
  grid: '<rect x="3" y="3" width="7" height="7" rx="2"/><rect x="14" y="3" width="7" height="7" rx="2"/><rect x="3" y="14" width="7" height="7" rx="2"/><rect x="14" y="14" width="7" height="7" rx="2"/>',
  users: '<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
  wrench: '<path d="M14.7 6.3a4 4 0 0 0 5 5l-9.4 9.4a2.8 2.8 0 0 1-4-4z"/><path d="M14.7 6.3 18 3l3 3-3.3 3.3"/>',
  layers: '<path d="m12 2 9 5-9 5-9-5z"/><path d="m3 12 9 5 9-5"/><path d="m3 17 9 5 9-5"/>',
  pin: '<path d="M20 10c0 6-8 12-8 12s-8-6-8-12a8 8 0 0 1 16 0z"/><circle cx="12" cy="10" r="3"/>',
  inbox: '<path d="M22 12h-6l-2 3h-4l-2-3H2"/><path d="M5.5 5.1 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.5-6.9A2 2 0 0 0 16.7 4H7.3a2 2 0 0 0-1.8 1.1z"/>',
  check: '<path d="M20 6 9 17l-5-5"/>',
  wallet: '<path d="M19 7V5a2 2 0 0 0-2-2H5a2 2 0 0 0 0 4h15a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5"/><circle cx="17" cy="13" r="1.4"/>',
  megaphone: '<path d="m3 11 18-6v14L3 13z"/><path d="M11.6 16.8a3 3 0 1 1-5.8-1.6"/>',
  shield: '<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/><path d="m9 12 2 2 4-4"/>',
  chart: '<path d="M3 3v18h18"/><path d="m7 15 4-4 3 3 5-6"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  search: '<circle cx="11" cy="11" r="7"/><path d="M20 20l-3.5-3.5"/>',
  filter: '<path d="M3 5h18l-7 8v6l-4 2v-8z"/>',
  download: '<path d="M12 3v12"/><path d="m7 12 5 5 5-5"/><path d="M4 21h16"/>',
  edit: '<path d="M12 20h9"/><path d="M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z"/>',
  ban: '<circle cx="12" cy="12" r="9"/><path d="m5.6 5.6 12.8 12.8"/>',
  eye: '<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7-10-7-10-7z"/><circle cx="12" cy="12" r="3"/>',
  close: '<path d="M18 6 6 18M6 6l12 12"/>',
  arrow: '<path d="M5 12h14"/><path d="m13 6 6 6-6 6"/>',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
  doc: '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><path d="M14 2v6h6"/>',
  trend: '<path d="m3 17 6-6 4 4 8-8"/><path d="M17 7h4v4"/>',
  star: '<path d="m12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1-5.4-2.9-5.4 2.9 1-6.1L3.2 9.5l6.1-.9z"/>',
  building: '<rect x="4" y="3" width="16" height="18" rx="2"/><path d="M9 7h1M14 7h1M9 11h1M14 11h1M9 15h1M14 15h1"/>',
  alert: '<path d="M12 9v4"/><path d="M12 17h.01"/><path d="M10.3 3.9 2.4 18a2 2 0 0 0 1.7 3h15.8a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0z"/>',
};

export function icon(name, size = 18) {
  const path = ICONS[name] || ICONS.grid;
  return `<svg viewBox="0 0 24 24" width="${size}" height="${size}" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${path}</svg>`;
}

export function mountIcons(root = document) {
  $$("[data-icon]", root).forEach((el) => {
    if (el.dataset.done) return;
    el.innerHTML = icon(el.dataset.icon, Number(el.dataset.size || 19));
    el.dataset.done = "1";
  });
}

/* ---------------- Toast ---------------- */
export function toast(message, type = "ok", ms = 3800) {
  const box = $("#toasts");
  if (!box) return;
  const el = h("div", { class: `toast toast--${type === "error" ? "err" : type}` },
    h("span", {}, message),
    h("button", { class: "toast__x", onclick: () => el.remove(), "aria-label": "إغلاق" }, "✕")
  );
  box.append(el);
  setTimeout(() => el.remove(), ms);
}

/* ---------------- Modal ---------------- */
export function modal({ title, body, footer, side = true, onClose }) {
  const root = $("#modal-root");
  clear(root);
  const scrim = h("div", { class: "scrim", onclick: close });
  const panel = h("div", { class: side ? "modal" : "modal modal--center", role: "dialog", "aria-modal": "true" },
    h("div", { class: "modal__head" },
      h("h3", {}, title || ""),
      h("button", { class: "iconbtn", style: { marginInlineStart: "auto" }, onclick: close, "aria-label": "إغلاق" }, "✕")
    ),
    h("div", { class: "modal__body" }, body || ""),
    footer ? h("div", { class: "modal__foot" }, footer) : null
  );
  root.append(scrim, panel);
  document.body.style.overflow = "hidden";
  function close() {
    document.body.style.overflow = "";
    clear(root);
    onClose?.();
  }
  document.addEventListener("keydown", function esc(e) {
    if (e.key === "Escape") { close(); document.removeEventListener("keydown", esc); }
  });
  return { close, panel };
}

export function confirmDialog({ title = "تأكيد", message, confirmText = "تأكيد", danger = false }) {
  return new Promise((resolve) => {
    let done = false;
    const finish = (v) => { if (done) return; done = true; m.close(); resolve(v); };
    const m = modal({
      title, side: false,
      body: h("p", { style: { fontSize: "14.5px", lineHeight: "1.7" } }, message),
      footer: [
        h("button", { class: `btn ${danger ? "btn--danger" : "btn--primary"}`, onclick: () => finish(true) }, confirmText),
        h("button", { class: "btn btn--ghost", onclick: () => finish(false) }, "إلغاء"),
      ],
      onClose: () => finish(false),
    });
  });
}

/* ---------------- Skeleton / empty ---------------- */
export function skeletonKpis(n = 4) {
  return h("div", { class: "kpis" }, ...Array.from({ length: n }, () => h("div", { class: "skel skel--kpi" })));
}

export function skeletonRows(n = 6) {
  return h("div", { style: { padding: "14px" } }, ...Array.from({ length: n }, () => h("div", { class: "skel skel--row" })));
}

export function emptyState({ icon: ic = "inbox", title = "مفيش حاجة للعرض هنا", text = "لو ده مش متوقع، حدّث الصفحة أو جرّب تاني.", action } = {}) {
  return h("div", { class: "empty" },
    h("div", { class: "empty__icon", html: icon(ic, 24) }),
    h("h4", {}, title),
    text ? h("p", { class: "small" }, text) : null,
    action || null
  );
}

/* كشف رفض الصلاحية اتنقل لملف ورقة (denial.js) عشان يبقى مستقل عن الواجهة،
   وبنعيد تصديره من هنا فكل اللي بيستورده من ui.js يفضل شغال. */
export { denialOf };

/* كارت الصلاحية: بيقول صلاحية ناقصة صريح، ومش بيتوهّم إنه «مفيش بيانات» */
export function permissionCard({ permission = "", title = "مش مسموح لك تشوف البيانات دي", text = "" } = {}) {
  return h("div", { class: "empty empty--denied" },
    h("div", { class: "empty__icon", html: icon("shield", 24) }),
    h("h4", {}, title),
    permission ? h("p", { class: "small", dir: "ltr", style: { fontFamily: "ui-monospace, SFMono-Regular, Menlo, monospace" } }, permission) : null,
    h("p", { class: "small" }, text || "الحساب اللي داخل مش معاه الصلاحية دي، فمفيش أي بيانات بتتحمّل."),
    h("p", { class: "small muted" }, "دي مش «مفيش بيانات» — دي صلاحية ناقصة. كلّم مدير النظام لو المفروض تكون معاك.")
  );
}

export function errorState(err, retry) {
  const dn = denialOf(err);
  if (dn) return permissionCard({ permission: dn.permission, text: dn.message });
  return h("div", { class: "empty" },
    h("div", { class: "empty__icon", html: icon("alert", 24) }),
    h("h4", {}, "حصلت مشكلة في تحميل البيانات"),
    h("p", { class: "small" }, err?.message || "خطأ غير معروف"),
    retry ? h("button", { class: "btn btn--ghost", style: { marginTop: "12px" }, onclick: retry }, "جرّب تاني") : null
  );
}

/* ---------------- Pills ---------------- */
export function pill(status, map = {}) {
  const s = map[status] || { label: status || "—", tone: "gray" };
  return h("span", { class: `pill pill--${s.tone}` }, s.label);
}

/* ---------------- Table ---------------- */
export function table({ columns, rows, rowKey = "id", onRowClick, empty }) {
  const wrap = h("div", { class: "tableWrap" });
  if (!rows || !rows.length) {
    wrap.append(empty || emptyState({}));
    return wrap;
  }
  const t = h("table", { class: "table" },
    h("thead", {}, h("tr", {}, ...columns.map((c) => h("th", { style: c.width ? { width: c.width } : {}, class: c.align === "end" ? "num" : "" }, c.label)))),
    h("tbody", {}, ...rows.map((r) => {
      const tr = h("tr", { style: onRowClick ? { cursor: "pointer" } : {} },
        ...columns.map((c) => h("td", { class: c.align === "end" ? "num" : "" }, c.render ? c.render(r) : (r[c.key] ?? "—"))));
      if (onRowClick) tr.addEventListener("click", (e) => {
        if (e.target.closest("button,a,input,select")) return;
        onRowClick(r);
      });
      return tr;
    }))
  );
  wrap.append(t);
  return wrap;
}

export function pager({ total, page, pageSize, onPage }) {
  const pages = Math.max(1, Math.ceil((total || 0) / pageSize));
  const from = total ? (page - 1) * pageSize + 1 : 0;
  const to = Math.min(total || 0, page * pageSize);
  return h("div", { class: "card__foot" },
    h("span", { class: "small muted" }, `عرض ${num(from)}–${num(to)} من ${num(total || 0)}`),
    h("div", { style: { marginInlineStart: "auto" }, class: "row" },
      h("button", { class: "btn btn--ghost btn--sm", disabled: page <= 1, onclick: () => onPage(page - 1) }, "السابق"),
      h("span", { class: "small muted" }, `صفحة ${num(page)} / ${num(pages)}`),
      h("button", { class: "btn btn--ghost btn--sm", disabled: page >= pages, onclick: () => onPage(page + 1) }, "التالي")
    )
  );
}

/* ---------------- Charts ---------------- */
export function areaChart(points, { height = 240, color = "#E2603A", labels = [], valueFmt = (v) => num(v) } = {}) {
  const w = 720, pad = { t: 18, r: 16, b: 30, l: 78 };
  let vals = (points || []).map((p) => Number(p) || 0);
  let labs = (labels || []).slice();
  if (!vals.length) vals = [0];
  if (vals.length === 1) { vals = [vals[0], vals[0]]; labs = [labs[0] || "", ""]; }

  /* مقياس من البيانات نفسها: أعلى رقم مستدير فوق أعلى قيمة، والأرضية صفر */
  const dataMax = Math.max(0, ...vals);
  const niceMax = (v) => {
    if (v <= 0) return 1;
    const mag = Math.pow(10, Math.floor(Math.log10(v)));
    const n = v / mag;
    const step = n <= 1 ? 1 : n <= 2 ? 2 : n <= 5 ? 5 : 10;
    return step * mag;
  };
  const max = niceMax(dataMax * 1.15);
  const axisFmt = (v) => num(Math.round(v));

  const innerW = w - pad.l - pad.r;
  const innerH = height - pad.t - pad.b;
  const px = (i) => pad.l + (vals.length > 1 ? (i * innerW) / (vals.length - 1) : innerW / 2);
  const py = (v) => pad.t + innerH - (Math.min(Math.max(v, 0), max) / max) * innerH;
  const xy = vals.map((v, i) => [px(i), py(v)]);
  const line = xy.map((p, i) => `${i ? "L" : "M"}${p[0].toFixed(1)},${p[1].toFixed(1)}`).join(" ");
  const area = `${line} L${(pad.l + innerW).toFixed(1)},${pad.t + innerH} L${pad.l},${pad.t + innerH} Z`;

  const grid = [0, 0.25, 0.5, 0.75, 1].map((f) => {
    const y = pad.t + innerH - f * innerH;
    return `<line x1="${pad.l}" y1="${y.toFixed(1)}" x2="${w - pad.r}" y2="${y.toFixed(1)}" stroke="#EEF1F7" stroke-width="1"/>`
      + `<text x="8" y="${(y + 3.5).toFixed(1)}" font-size="12.5" fill="#4A5670" text-anchor="start" style="direction:ltr;unicode-bidi:isolate" font-family="Cairo,sans-serif">${axisFmt(max * f)}</text>`;
  }).join("");

  const seen = new Set();
  const dots = xy.map((p, i) => {
    const key = `${p[0].toFixed(1)},${p[1].toFixed(1)}`;
    if (seen.has(key)) return "";
    seen.add(key);
    return `<circle cx="${p[0].toFixed(1)}" cy="${p[1].toFixed(1)}" r="4" fill="#fff" stroke="${color}" stroke-width="2"><title>${labs[i] ? labs[i] + ": " : ""}${valueFmt(vals[i])}</title></circle>`;
  }).join("");

  const xlabels = labs.map((l, i) => {
    if (!l || (labs.length > 8 && i % 2)) return "";
    return `<text x="${px(i).toFixed(1)}" y="${height - 8}" font-size="12" fill="#4A5670" text-anchor="middle" font-family="Cairo,sans-serif">${l}</text>`;
  }).join("");

  const svg = `<svg class="chart chart--area" viewBox="0 0 ${w} ${height}" style="width:100%;height:auto;display:block" role="img" aria-label="رسم بياني">
    <defs><linearGradient id="ag" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="${color}" stop-opacity=".24"/>
      <stop offset="100%" stop-color="${color}" stop-opacity=".02"/>
    </linearGradient></defs>
    ${grid}
    <path d="${area}" fill="url(#ag)"/>
    <path d="${line}" fill="none" stroke="${color}" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round"/>
    ${dots}${xlabels}
  </svg>`;
  return h("div", { html: svg });
}

export function barList(items, { valueFmt = (v) => num(v), max } = {}) {
  const top = max || Math.max(1, ...items.map((i) => Number(i.value) || 0));
  return h("div", { class: "bars" },
    ...items.map((i) => h("div", { class: "bar" },
      h("span", {}, i.label),
      h("b", { class: "mono" }, valueFmt(i.value)),
      h("div", { class: "bar__track", style: { gridColumn: "1 / -1" } },
        h("div", { class: "bar__fill", style: { width: `${Math.max(2, ((Number(i.value) || 0) / top) * 100)}%` } }))
    ))
  );
}

export function donut(segments, { size = 148, thickness = 18 } = {}) {
  const total = segments.reduce((s, x) => s + (Number(x.value) || 0), 0) || 1;
  const r = (size - thickness) / 2;
  const c = 2 * Math.PI * r;
  let offset = 0;
  const circles = segments.map((s) => {
    const frac = (Number(s.value) || 0) / total;
    const dash = `${(frac * c).toFixed(2)} ${c.toFixed(2)}`;
    const el = `<circle cx="${size / 2}" cy="${size / 2}" r="${r}" fill="none" stroke="${s.color}" stroke-width="${thickness}"
      stroke-dasharray="${dash}" stroke-dashoffset="${(-offset * c).toFixed(2)}" transform="rotate(-90 ${size / 2} ${size / 2})" stroke-linecap="butt"/>`;
    offset += frac;
    return el;
  }).join("");
  const svg = `<svg width="${size}" height="${size}" viewBox="0 0 ${size} ${size}">
    <circle cx="${size / 2}" cy="${size / 2}" r="${r}" fill="none" stroke="#EEF1F7" stroke-width="${thickness}"/>
    ${circles}
    <text x="${size / 2}" y="${size / 2 - 2}" text-anchor="middle" font-size="20" font-weight="700" fill="#141D33" font-family="Cairo,sans-serif">${num(total)}</text>
    <text x="${size / 2}" y="${size / 2 + 16}" text-anchor="middle" font-size="11" fill="#6C7893" font-family="Cairo,sans-serif">الإجمالي</text>
  </svg>`;
  return h("div", { class: "donut" },
    h("div", { html: svg }),
    h("div", { class: "legend", style: { flexDirection: "column", gap: "8px", alignItems: "flex-start" } },
      ...segments.map((s) => {
        const share = ((Number(s.value) || 0) / total) * 100;
        return h("span", {}, h("i", { style: { background: s.color } }),
          `${s.label} — ${num(share, { decimals: 1 })}٪ (${num(s.value)})`);
      }))
  );
}

/* ---------------- أدوات نماذج ---------------- */
export function field(label, control, hint) {
  return h("label", { class: "field" },
    h("span", { class: "field__label" }, label),
    control,
    hint ? h("span", { class: "field__hint" }, hint) : null
  );
}

export function input(attrs = {}) { return h("input", { type: "text", ...attrs }); }
export function selectEl(options, attrs = {}) {
  return h("select", attrs, ...options.map((o) => h("option", { value: o.value, selected: o.selected ? "" : null }, o.label)));
}
export function textarea(attrs = {}) { return h("textarea", { rows: 4, ...attrs }); }

export function money0(v) { return money(v); }
export function pctLabel(v) { return pct(v); }
