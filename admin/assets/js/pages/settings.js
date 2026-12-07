/* الإعدادات: العمولة والحدود والأدوار وسجل التدقيق */
import { RPCS } from "../config.js";
import { rpc } from "../lib/api.js";
import { h, toast, field, input, errorState, denialOf, pill } from "../lib/ui.js";
import { kpiCard, sectionCard, permissionBody } from "../lib/parts.js";
import { asArray } from "../lib/data.js";
import { money, pct, date, num } from "../lib/format.js";
import { can } from "../lib/me.js";

export default {
  title: "الإعدادات",
  subtitle: "العمولة والحدود والأدوار وسجل التدقيق",
  async render() {
    let s = {}, roles = [], audit = [];
    /* تلات مصادر مستقلة: فشل قايمة الأدوار أو سجل التدقيق مش بيسقّط الإعدادات،
       ومش بيتحوّل لـ{} أو [] — الخطأ بيتحفظ ويتقال صريح. */
    const [settR, rolesR, auditR] = await Promise.allSettled([
      rpc(RPCS.settingsGet, {}),
      rpc(RPCS.rolesList, {}),
      rpc(RPCS.audit, { p_limit: 40 }),
    ]);
    if (settR.status === "rejected") return errorState(settR.reason, () => location.reload());
    s = settR.value?.settings || settR.value || {};
    const rolesDenial = rolesR.status === "rejected" ? denialOf(rolesR.reason) : null;
    const rolesError = rolesR.status === "rejected" ? rolesR.reason : null;
    if (rolesR.status === "fulfilled") { const rl = rolesR.value || {}; roles = asArray(rl.roles || rl, ["roles"]); }
    const auditDenial = auditR.status === "rejected" ? denialOf(auditR.reason) : null;
    const auditError = auditR.status === "rejected" ? auditR.reason : null;
    if (auditR.status === "fulfilled") audit = asArray(auditR.value, ["audit"]);

    /* فترة العرض خلصت — النسبة سارية على طول */
    const promoActive = () => !!(s.commission_promo_until && new Date(s.commission_promo_until) > new Date());
    const rate = Number((Number(s.commission_rate ?? 0.10) * 100).toFixed(2));
    const rateAfter = Number((Number(s.commission_rate_after ?? 0.10) * 100).toFixed(2));

    const f = {
      provider_response_min: input({ type: "number", value: s.provider_response_min ?? 15 }),
      max_quote_targets: input({ type: "number", value: s.max_quote_targets ?? 3 }),
      max_counters: input({ type: "number", value: s.max_counters ?? 2 }),
      auto_review_hours: input({ type: "number", value: s.auto_review_hours ?? 24 }),
      min_order_amount: input({ type: "number", value: s.min_order_amount ?? 150 }),
      max_orders_per_day: input({ type: "number", min: "1", max: "100", value: s.max_orders_per_day ?? 10 }),
      support_phone: input({ value: s.support_phone || "", dir: "ltr" }),
      contact_whatsapp: input({ value: s.contact_whatsapp || "", dir: "ltr", placeholder: "01xxxxxxxxx" }),
      contact_email: input({ type: "email", value: s.contact_email || "", dir: "ltr", placeholder: "support@shoghl.example" }),
      contact_address: input({ value: s.contact_address || "", placeholder: "العنوان الظاهر للناس" }),
      commission_rate: input({ type: "number", step: "0.1", value: rate }),
      commission_rate_after: input({ type: "number", step: "0.1", value: rateAfter }),
    };

    const mayWriteSettings = can("settings.write");
    const saveBtn = h("button", {
      class: "btn btn--primary",
      disabled: mayWriteSettings ? null : "disabled",
      title: mayWriteSettings ? "" : "محتاج صلاحية من مدير النظام عشان تعدّل الإعدادات.",
      onclick: async () => {
        saveBtn.disabled = true; saveBtn.textContent = "بنحفظ…";
        const perDay = Math.min(100, Math.max(1, Number(f.max_orders_per_day.value) || 10));
        try {
          await rpc(RPCS.settingsPatch, { p: {
            provider_response_min: Number(f.provider_response_min.value),
            max_quote_targets: Number(f.max_quote_targets.value),
            max_counters: Number(f.max_counters.value),
            auto_review_hours: Number(f.auto_review_hours.value),
            min_order_amount: Number(f.min_order_amount.value),
            max_orders_per_day: perDay,
            /* بنبعت نص فاضي مش null — الباك اند بيتجاهل null فالحقل مش بيتفضّى */
            support_phone: f.support_phone.value.trim(),
            contact_whatsapp: f.contact_whatsapp.value.trim(),
            contact_email: f.contact_email.value.trim(),
            contact_address: f.contact_address.value.trim(),
          }});
          await rpc(RPCS.commissionSet, {
            p_rate: Number(f.commission_rate.value) / 100,
            p_after: Number(f.commission_rate_after.value) / 100,
            p_promo_until: promoActive() ? s.commission_promo_until : null,
          });
          toast("الإعدادات والعمولة اتحفظوا", "ok");
          f.max_orders_per_day.value = perDay;
        } catch (e) { toast(e.message, "error", 6000); }
        finally { saveBtn.disabled = false; saveBtn.textContent = "حفظ الإعدادات"; }
      },
    }, "حفظ الإعدادات");

    const testBtn = h("button", {
      class: `btn ${s.hide_test_data ? "btn--ghost" : "btn--soft"}`,
      disabled: mayWriteSettings ? null : "disabled",
      onclick: async (e) => {
        const next = !s.hide_test_data;
        try {
          await rpc(RPCS.testMode, { p_hide: next });
          s.hide_test_data = next;
          e.currentTarget.textContent = next ? "البيانات الاختبارية مخفية — إظهارها" : "إخفاء البيانات الاختبارية";
          toast(next ? "البيانات الاختبارية اتخفت" : "البيانات الاختبارية ظاهرة", "ok");
        } catch (err) { toast(err.message, "error"); }
      },
    }, s.hide_test_data ? "البيانات الاختبارية مخفية — إظهارها" : "إخفاء البيانات الاختبارية");

    return h("div", { class: "stack" },
      h("div", { class: "kpis", style: { gridTemplateColumns: "repeat(auto-fit, minmax(190px, 1fr))" } },
        kpiCard({ label: "نسبة العمولة", value: pct(rate, { decimals: 1 }), icon: "trend", tone: "", foot: promoActive() ? `سارية لحد ${date(s.commission_promo_until)}` : "سارية على كل الشغلانات" }),
        rateAfter !== rate
          ? kpiCard({ label: "النسبة البديلة", value: pct(rateAfter, { decimals: 1 }), icon: "wallet", tone: "blue", foot: "بتتطبق لو حددت لها تاريخ" })
          : null,
        kpiCard({ label: "الحد الأدنى للطلب", value: money(s.min_order_amount ?? 150), icon: "inbox", tone: "purple" }),
        kpiCard({ label: "مدة رد المزوّد", value: `${num(s.provider_response_min ?? 15)} دقيقة`, icon: "clock", tone: "amber" }),
        kpiCard({ label: "طلبات العميل يوميًا", value: num(s.max_orders_per_day ?? 10), icon: "shield", tone: "blue", foot: "أقصى حد لكل عميل" }),
      ),

      sectionCard({
        title: "قواعد التشغيل",
        subtitle: "أي تغيير هنا بيسري على التطبيق فورًا",
        body: h("div", { class: "card__body" },
          h("div", { class: "grid grid--3" },
            field("مدة رد المزوّد (دقيقة)", f.provider_response_min),
            field("أقصى عدد مزوّدين للطلب", f.max_quote_targets),
            field("أقصى عدد عروض مضادة", f.max_counters),
            field("ساعات المراجعة التلقائية", f.auto_review_hours),
            field("الحد الأدنى لقيمة الطلب", f.min_order_amount),
            field("أقصى عدد طلبات في اليوم للعميل", f.max_orders_per_day, "من ١ لـ١٠٠ — بيحمي من الطلبات الوهمية."),
            field("تليفون الدعم", f.support_phone, "بيظهر في شاشة المساعدة جوه التطبيق.")),
          h("div", { class: "grid grid--2" },
            field("نسبة العمولة الحالية (٪)", f.commission_rate, "النسبة اللي بتتحسب على كل شغلانة جديدة."),
            field("النسبة البديلة (٪)", f.commission_rate_after, "اختياري — بتتطبق لو حددت لها تاريخ سريان. سيبها زي الحالية لو مش محتاجها.")),
          h("div", { class: "field__label", style: { marginTop: "12px" } }, "بيانات التواصل"),
          h("div", { class: "grid grid--3" },
            field("واتساب", f.contact_whatsapp),
            field("إيميل", f.contact_email),
            field("العنوان", f.contact_address)),
          h("div", { class: "field__hint", style: { marginTop: "4px" } },
            "لو الباك اند رفض أي مفتاح مش معروف، الرسالة بتظهر هنا زي ما هي."),
          h("div", { class: "row", style: { marginTop: "6px" } }, saveBtn, testBtn)),
      }),

      sectionCard({
        title: "الأدوار والصلاحيات",
        subtitle: "الأدوار المتاحة لتعيينها للمستخدمين",
        body: rolesDenial
          ? permissionBody(rolesDenial.permission || "users.roles", { text: "قايمة الأدوار والصلاحيات مش بتتحمّل للحساب ده — مش إن مفيش أدوار معرّفة." })
          : rolesError
          ? h("div", { class: "card__body" }, errorState(rolesError, () => location.reload()))
          : roles.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {}, h("th", {}, "الدور"), h("th", {}, "الكود"), h("th", {}, "النطاق"), h("th", {}, "الصلاحيات"))),
              h("tbody", {}, ...roles.map((r) => h("tr", {},
                h("td", {}, h("b", {}, r.name_ar || r.code)),
                h("td", { class: "small muted", dir: "ltr" }, r.code),
                h("td", {}, r.scope === "admin" ? "إدارة" : r.scope || "—"),
                h("td", { class: "small muted" }, (r.permissions || []).slice(0, 6).join("، ") + ((r.permissions || []).length > 6 ? "…" : "")))))))
          : h("div", { class: "card__body" }, h("p", { class: "small muted" }, "مفيش أدوار معرّفة.")),
      }),

      sectionCard({
        title: "سجل التدقيق",
        subtitle: "آخر العمليات الحساسة على البيانات",
        body: auditDenial
          ? permissionBody(auditDenial.permission || "audit.read", { text: "سجل التدقيق مش بيتحمّل للحساب ده — مش إن مفيش عمليات مسجّلة." })
          : auditError
          ? h("div", { class: "card__body" }, errorState(auditError, () => location.reload()))
          : audit.length
          ? h("div", { class: "tableWrap" }, h("table", { class: "table" },
              h("thead", {}, h("tr", {}, h("th", {}, "العملية"), h("th", {}, "الجدول"), h("th", {}, "المنفّذ"), h("th", {}, "التاريخ"))),
              h("tbody", {}, ...audit.slice(0, 25).map((a) => h("tr", {},
                h("td", {}, h("b", {}, a.action || "—")),
                h("td", { class: "small muted" }, a.entity || "—"),
                h("td", {}, a.actor_name || "—"),
                h("td", { class: "small muted" }, date(a.created_at, { withTime: true })))))))
          : h("div", { class: "card__body" }, h("p", { class: "small muted" }, "مفيش عمليات مسجّلة.")),
      })
    );
  },
};
