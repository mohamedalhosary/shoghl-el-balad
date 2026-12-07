/* المستخدمون: توثيق، حظر، أدوار */
import { RPCS, STATUS, statusOf } from "../config.js";
import { rpc } from "../lib/api.js";
import { h, pill, emptyState, toast, modal, field, input, selectEl, textarea, icon, clear } from "../lib/ui.js";
import { listController, kvList, sectionCard, failureBody } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { date, num, phone } from "../lib/format.js";
import { can } from "../lib/me.js";

const ROLE_TABS = [
  { key: "", label: "الكل" },
  { key: "resident", label: "عملاء" },
  { key: "provider", label: "مزوّدون" },
  { key: "admin", label: "إدارة" },
];

const ADMIN_LEVELS = [
  { value: "", label: "مش إداري" },
  { value: "super", label: "مدير عام" },
  { value: "ops", label: "تشغيل" },
  { value: "finance", label: "مالية" },
];


/* سجل إجراءات الحساب من سجل التدقيق */
async function loadHistory(u, box) {
  try {
    const payload = await rpc(RPCS.audit, { p_limit: 300 });
    const rows = asArray(payload, ["audit"]).filter((r) => String(r.entity_id) === String(u.user_id)).slice(0, 8);
    clear(box);
    if (!rows.length) {
      box.append(h("div", { class: "note" }, "مفيش إجراءات إدارية مسجّلة على الحساب ده."));
      return;
    }
    const head = h("tr", {}, h("th", {}, "الوقت"), h("th", {}, "الموظف"), h("th", {}, "الإجراء"));
    const trs = rows.map((r) => h("tr", {},
      h("td", { class: "small muted" }, date(r.created_at, { withTime: true })),
      h("td", {}, r.actor_name || "النظام"),
      h("td", {}, String(r.action || "").replace(":", " · "))));
    box.append(sectionCard({
      title: "سجل الحساب",
      subtitle: "آخر الإجراءات الإدارية عليه",
      body: h("div", { class: "tableWrap" }, h("table", { class: "table" }, h("thead", {}, head), h("tbody", {}, ...trs))),
    }));
  } catch (e) {
    clear(box);
    box.append(h("div", { class: "note" }, "مش قادر أجيب سجل الحساب دلوقتي."));
  }
}

/* الحظر وفك الحظر بسبب إلزامي بيتسجل في سجل التدقيق */
function blockDialog(u, parentModal) {
  const blocking = !u.is_blocked;
  const reason = textarea({ rows: 3, placeholder: blocking ? "سبب الحظر (إلزامي)…" : "سبب فك الحظر (إلزامي)…" });
  const m = modal({
    title: blocking ? "حظر الحساب" : "فك الحظر",
    body: h("div", {},
      h("p", { class: "small muted" },
        `الحساب: ${u.full_name || "—"} · ${phone(u.phone) || "—"}. السبب بيتسجل في سجل التدقيق مع اسمك ووقت الإجراء.`),
      field("السبب", reason)),
    footer: [h("button", {
      class: "btn " + (blocking ? "btn--danger" : "btn--primary"),
      onclick: async () => {
        const note = reason.value.trim();
        if (note.length < 5) { toast("اكتب سبب واضح (٥ حروف على الأقل)", "error"); return; }
        try {
          await rpc(RPCS.userSet, { p_user: u.user_id, p_block: blocking, p_note: note });
          toast(blocking ? "تم حظر الحساب" : "تم فك الحظر", "ok");
          m.close();
          parentModal?.close?.();
          location.hash === "#/users" ? window.dispatchEvent(new HashChangeEvent("hashchange")) : null;
        } catch (e) { toast(e.message, "error", 6000); }
      },
    }, blocking ? "تأكيد الحظر" : "تأكيد فك الحظر")],
  });
}

/* تعليم حساب كاختباري أو رفعه — بسبب إلزامي بيتسجل في التدقيق */

/// إعادة تعيين كلمة السر: للمستخدم اللي نسيها وكلّم الإدارة بس.
/// الأدمن لازم يتأكد من رقمه بالتليفون الأول، والباسورد المؤقت بيظهر مرة واحدة.
function resetPasswordDialog(u, parentModal) {
  const note = h("div", { class: "small", style: { lineHeight: "1.9", color: "#7A5B12" } },
    "اتأكد من رقم المستخدم بالتليفون الأول. الباسورد المؤقت هيظهر مرة واحدة بس هنا — انقله له، وهو هيغيّره أول ما يدخل.");
  const out = h("div", {});
  const m = modal({
    title: "إعادة تعيين كلمة السر",
    body: h("div", { class: "stack" },
      h("div", { class: "card card--pad", style: { background: "#FFF7E6", border: "1px solid #F0DCA8" } }, note),
      h("div", { class: "small muted" }, `${u.full_name || "مستخدم"} · ${phone(u.phone) || "—"}`),
      out),
    footer: [
      h("button", {
        class: "btn btn--primary",
        onclick: async (ev) => {
          const btn = ev.currentTarget;
          if (btn.dataset.busy === "1") return;
          if (!confirm("متأكد إنك اتأكدت من رقم المستخدم؟ كلمة السر هتتغيّر فورًا.")) return;
          btn.dataset.busy = "1";
          btn.disabled = true;
          try {
            const r = await rpc(RPCS.resetPassword, { p_user: u.user_id });
            clear(out);
            out.appendChild(h("div", { class: "card card--pad" },
              h("div", { class: "small muted" }, "كلمة السر المؤقتة"),
              h("div", { style: { fontFamily: "monospace", fontSize: "20px", fontWeight: 800, letterSpacing: "1px", direction: "ltr" } }, r.temp_password || "—"),
              h("div", { class: "small muted", style: { marginTop: "8px" } },
                "المستخدم هيُطلب منه يغيّرها أول ما يدخل. لو قفلت النافذة مش هتقدر تشوفها تاني — لازم تعمل إعادة تعيين جديدة.")));
            toast("اتعملت إعادة تعيين — انقل الباسورد للمستخدم دلوقتي", "ok", 8000);
          } catch (e) {
            toast(e.message, "error", 6000);
          } finally {
            btn.dataset.busy = "";
            btn.disabled = false;
          }
        },
      }, "إعادة تعيين"),
      h("button", { class: "btn btn--ghost", onclick: () => m.close() }, "إغلاق"),
    ],
  });
}

function testToggleDialog(u, parentModal) {
  const makingTest = !u.is_test;
  const reason = textarea({ rows: 3, placeholder: "سبب الإجراء (إلزامي)…" });
  const m = modal({
    title: makingTest ? "تعليم الحساب كاختباري" : "رفع صفة الاختبار",
    body: h("div", {},
      h("p", { class: "small muted" },
        `الحساب: ${u.full_name || "—"} · ${phone(u.phone) || "—"}. الحسابات الاختبارية بتتستثنى من التحليلات والتقارير.`),
      field("السبب", reason)),
    footer: [
      h("button", { class: "btn btn--ghost", onclick: () => m.close() }, "رجوع"),
      h("button", {
        class: "btn btn--primary",
        onclick: async () => {
          const note = reason.value.trim();
          if (note.length < 5) { toast("اكتب سبب واضح (٥ حروف على الأقل)", "error"); return; }
          try {
            await rpc(RPCS.userSetTest, { p_user: u.user_id, p_is_test: makingTest, p_reason: note });
            toast(makingTest ? "الحساب بقى اختباري" : "اترفعت صفة الاختبار", "ok");
            m.close();
            parentModal?.close?.();
            window.dispatchEvent(new HashChangeEvent("hashchange"));
          } catch (e) { toast(e.message, "error", 7000); }
        },
      }, "تأكيد"),
    ],
  });
}

export default {
  title: "المستخدمون",
  subtitle: "الحسابات والتوثيق والحظر والصلاحيات",
  async render() {
    let role = "";
    let query = "";
    let roles = [], rolesErr = null;

    try {
      const r = await rpc(RPCS.rolesList, {});
      roles = asArray(r.roles || r, ["roles"]);
    } catch (e) { rolesErr = e; }

    const tabs = h("div", { class: "seg", style: { marginBottom: "14px", flexWrap: "wrap" } },
      ...ROLE_TABS.map((t) => h("button", {
        class: t.key === role ? "is-active" : "",
        onclick: (e) => {
          role = t.key;
          [...tabs.children].forEach((b) => b.classList.remove("is-active"));
          e.currentTarget.classList.add("is-active");
          list.reload();
        },
      }, t.label))
    );

    async function setUser(u, patch) {
      await rpc(RPCS.userSet, {
        p_user: u.user_id,
        p_block: patch.block ?? null,
        p_role: patch.role ?? null,
        p_admin_level: patch.admin_level ?? null,
        p_note: patch.note ?? null,
      });
    }

    async function openUser(u) {
      const roleSel = selectEl(
        [{ value: "resident", label: "عميل" }, { value: "provider", label: "مزوّد" }, { value: "admin", label: "إدارة" }]
          .map((o) => ({ ...o, selected: o.value === u.role })),
      );
      const levelSel = selectEl(ADMIN_LEVELS.map((o) => ({ ...o, selected: o.value === (u.admin_level || "") })));
      const note = textarea({ placeholder: "سبب التغيير (بيتسجّل في سجل التدقيق)…", rows: 3 });
      const roleCodes = (u.roles || []).map((r) => (typeof r === "string" ? r : r.code));

      const roleChecks = roles.filter((r) => r.scope === "admin").map((r) => {
        const cb = h("input", { type: "checkbox", checked: roleCodes.includes(r.code) });
        return { code: r.code, el: h("label", { class: "row", style: { marginBottom: "6px", fontSize: "13.5px" } }, cb, r.name_ar || r.code), cb };
      });

      const historyBox = h("div", {}, h("div", { class: "small muted" }, "بنجيب سجل الحساب…"));
      loadHistory(u, historyBox);

      const body = h("div", { class: "stack" },
        h("div", { class: "row row--between" },
          h("div", {},
            h("div", { style: { fontSize: "17px", fontWeight: 800 } }, u.full_name || "مستخدم"),
            h("div", { class: "small muted" }, phone(u.phone) || "—")),
          pill(u.role, { [u.role]: statusOf(STATUS.role, u.role) })
        ),
        h("div", { class: "card card--pad" },
          kvList([
            ["الدور", statusOf(STATUS.role, u.role).label],
            ["درجة الإدارة", u.admin_level || "—"],
            ["التسجيل", date(u.created_at, { withTime: true })],
            ["طلبات كعميل", num(u.orders_as_resident)],
            ["ملفات مزوّد", num(u.provider_profiles)],
            ["حساب اختباري", u.is_test ? "أيوه" : "لأ"],
            ["محظور", u.is_blocked ? "أيوه" : "لأ"],
            ["المعرّف", String(u.user_id).slice(0, 8)],
          ])
        ),
        h("div", {},
          field("الدور", roleSel),
          field("درجة الإدارة", levelSel),
          roles.length ? h("div", { class: "field" }, h("span", { class: "field__label" }, "صلاحيات إدارية (أدوار)"), ...roleChecks.map((r) => r.el)) : (rolesErr ? failureBody(rolesErr, "users.roles", "قايمة الأدوار مش بتتحمّل للحساب ده.") : null),
          field("ملاحظة", note)
        ),
        historyBox
      );

      const m = modal({
        title: "إدارة المستخدم",
        body,
        footer: [
          can("users.roles") ? h("button", {
            class: "btn btn--primary",
            onclick: async () => {
              try {
                await setUser(u, { role: roleSel.value, admin_level: levelSel.value || null, note: note.value || null });
                if (roles.length) {
                  const codes = roleChecks.filter((r) => r.cb.checked).map((r) => r.code);
                  await rpc(RPCS.userRolesSet, { p_user: u.user_id, p_codes: codes });
                }
                toast("تم تحديث المستخدم", "ok");
                m.close(); list.reload();
              } catch (e) { toast(e.message, "error", 6000); }
            },
          }, "حفظ") : null,
          can("users.roles") ? h("button", {
            class: "btn btn--soft",
            onclick: () => resetPasswordDialog(u, m),
          }, "إعادة تعيين كلمة السر") : null,
          can("users.block") ? h("button", {
            class: `btn ${u.is_blocked ? "btn--ghost" : "btn--danger"}`,
            onclick: () => blockDialog(u, m),
          }, u.is_blocked ? "فك الحظر" : "تعطيل الحساب") : null,
          !can("users.roles") || !can("users.block")
            ? h("div", { class: "small muted", style: { marginTop: "6px" } },
                `أزرار مقفولة على حسابك: ${[!can("users.roles") ? "الأدوار/كلمة السر (users.roles)" : null, !can("users.block") ? "الحظر (users.block)" : null].filter(Boolean).join(" · ")}`)
            : null,
        ],
      });
    }

    const list = listController({
      searchPlaceholder: "ابحث بالاسم أو التليفون…",
      pageSize: 25,
      load: async ({ search, page, pageSize }) => {
        const payload = await rpc(RPCS.users, {
          p_q: search || null,
          p_role: role || null,
          p_limit: pageSize,
          p_offset: (page - 1) * pageSize,
        });
        const rows = asArray(payload, ["users"]);
        return { rows, total: rows.length < pageSize ? (page - 1) * pageSize + rows.length : page * pageSize + 1 };
      },
      columns: [
        { label: "المستخدم", render: (u) => h("div", { class: "cellMain" },
            h("span", { class: "avatar avatar--sm" }, (u.full_name || "؟").slice(0, 2)),
            h("div", { class: "cellMain__text" }, h("b", {}, u.full_name || "—"), h("small", {}, phone(u.phone) || "—"))) },
        { label: "الدور", render: (u) => pill(u.role, { [u.role]: statusOf(STATUS.role, u.role) }) },
        { label: "درجة الإدارة", render: (u) => u.admin_level || "—" },
        { label: "نشاط", render: (u) => h("span", { class: "small muted" }, `${num(u.orders_as_resident)} طلب · ${num(u.provider_profiles)} ملف مزوّد`) },
        { label: "الحالة", render: (u) => u.is_blocked
            ? h("span", { class: "pill pill--red" }, "محظور")
            : u.is_test ? h("span", { class: "pill pill--gray" }, "اختباري") : h("span", { class: "pill pill--green" }, "نشط") },
        { label: "التسجيل", render: (u) => h("span", { class: "small muted" }, date(u.created_at)) },
      ],
      onRowClick: openUser,
      empty: emptyState({ icon: "users", title: "مفيش مستخدمين", text: "جرّب بحث تاني أو فلتر دور مختلف." }),
    });

    return h("div", {}, tabs, list.node);
  },
};
