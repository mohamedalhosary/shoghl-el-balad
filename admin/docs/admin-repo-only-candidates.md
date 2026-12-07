# قايمة مرشحين: سطور موجودة في الريبو ومش في زيب .7 المنشور

دي **مرشحين للنقل**، مش محذوفين. المصدر: `admin/` عند الكوميت `7137abb` مقابل الـ٣٦ ملف المنشور (المسحوبة من `shoghl-admin.surge.sh` ومتحققة بالهاش).

كل سطر مرقّم برقمه في نسخة الريبو. العمود «في المنشور بس» بيقول كام سطر في المنشور مش في الريبو (للمقارنة، مش مطلوب نقله).

## assets/js/app.js  —  15 سطر في الريبو بس · 1 سطر في المنشور بس

- `8:` import { refsNotice } from "./lib/parts.js";
- `9:` import { denialOf } from "./lib/denial.js";
- `96:` /* رفض صلاحية مش فشل شبكة: لو السيرفر قال «مش عندك صلاحية»، الرسالة
- `97:` لازم تقول كده — مش «مش قادر أوصل للسيرفر» اللي بتخلي اللي بيصلّح
- `98:` يدوّر في المكان الغلط. */
- `99:` const dn = denialOf(e);
- `100:` if (dn) return { ok: false, denied: dn };
- `228:` /* القراءة من الجداول بدل الدالة مش «عادي» — لازم تبان بسببها */
- `229:` const rf = refsNotice();
- `230:` if (rf) view.prepend(rf);
- `338:` const dn = denialOf(err);
- `339:` if (dn) return `الحساب مش مصرّح${dn.permission ? ` — صلاحية ${dn.permission}` : ""}. كلّم مدير النظام.`;
- `361:` if (boot.denied) {
- `362:` showTransient(`السيرفر رفض فتح اللوحة للحساب ده${boot.denied.permission ? ` — صلاحية ${boot.denied.permission}` : ""}. ده رفض صلاحية مش عطل شبكة.`);
- `363:` } else if (boot.error) showTransient();

## assets/js/lib/api.js  —  4 سطر في الريبو بس · 8 سطر في المنشور بس

- `199:` export async function signOut() {
- `201:` if (session.token) {
- `202:` await raw("/auth/v1/logout", { method: "POST", timeout: 6000 });
- `204:` } catch { /* تجاهل */ }

## assets/js/lib/parts.js  —  12 سطر في الريبو بس · 0 سطر في المنشور بس

- `5:` import { refsFallbackNotes } from "./refs.js";
- `160:` /* =========================================================
- `161:` القراءة من الجداول بدل الدالة مش حالة عادية — لازم تبان
- `162:` بسببها. بترجع null لو مفيش مسار بديل حصل.
- `163:` ========================================================= */
- `164:` export function refsNotice() {
- `165:` const notes = refsFallbackNotes();
- `166:` if (!notes.length) return null;
- `167:` return h("div", { class: "alert alert--warn", style: { marginBottom: "10px" } },
- `168:` h("b", {}, "القراءة مباشرة من الجداول — النداء الأساسي فشل."),
- `169:` h("div", { class: "small", style: { marginTop: "4px" } },
- `170:` ...notes.map((n) => h("div", {}, `${n.source}: ${n.reason}${n.detail ? " — " + n.detail : ""}`))));

## assets/js/lib/refs.js  —  24 سطر في الريبو بس · 0 سطر في المنشور بس

- `17:` /* =========================================================
- `18:` المسار البديل (قراءة الجداول بدل نداء الدالة) ممنوع يبقى صامت.
- `19:` كل مرة بنمشي فيه بنسجّل السبب في console.warn وبنسلّمه للواجهة
- `20:` عشان يطلع فوق الشاشة. «فاضي» غير «مش قادر أقرا».
- `21:` ========================================================= */
- `22:` const fallbackNotes = new Map();
- `24:` export function refsFallbackNotes() { return [...fallbackNotes.values()]; }
- `26:` function noteFallback(source, err, detail) {
- `27:` const reason = String(err?.message || err || "سبب مش معروف");
- `28:` fallbackNotes.set(source, { source, reason, detail: detail || "" });
- `29:` console.warn(`[refs] مسار بديل: نداء ${source} فشل — ${reason}${detail ? " · " + detail : ""}`);
- `32:` function clearFallback(source) { fallbackNotes.delete(source); }
- `37:` let err = null;
- `40:` clearFallback("svc_catalog");
- `43:` err = e;
- `51:` noteFallback("svc_catalog", err, (!cats.rows.length && !svcs.rows.length)
- `52:` ? "والجداول المباشرة (svc_categories · svc_services) رجعت فاضية كمان — القوايم هتفضل فاضية، والسبب مكتوب فوق."
- `53:` : "بنقرا من svc_categories · svc_services مباشرة.");
- `70:` let err = null;
- `73:` clearFallback("svc_places");
- `76:` err = e;
- `85:` noteFallback("svc_places", err, (!govs.rows.length && !areas.rows.length && !villages.rows.length)
- `86:` ? "والجداول المباشرة (svc_governorates · svc_areas · svc_villages) رجعت فاضية كمان — قوايم الأماكن هتفضل فاضية، والسبب مكتوب فوق."
- `87:` : "بنقرا من svc_governorates · svc_areas · svc_villages مباشرة.");

## assets/js/lib/ui.js  —  4 سطر في الريبو بس · 15 سطر في المنشور بس

- `153:` export function emptyState({ icon: ic = "inbox", title = "مفيش حاجة للعرض هنا", text = "لو ده مش متوقع، حدّث الصفحة أو جرّب تاني.", action } = {}) {
- `163:` const isAuth = err?.status === 401 || err?.code === "42501" || /permission denied/i.test(err?.message || "");
- `166:` h("h4", {}, isAuth ? "مش مسموح لك تشوف البيانات دي" : "حصلت مشكلة في تحميل البيانات"),
- `168:` isAuth ? h("p", { class: "small muted" }, "الحساب ده مش عليه دور إدارة، أو صلاحياته مش كافية.") : null,

## assets/js/pages/audit.js  —  1 سطر في الريبو بس · 6 سطر في المنشور بس

- `258:` toast(e.message, "error", 6000);

## assets/js/pages/catalog.js  —  6 سطر في الريبو بس · 22 سطر في المنشور بس

- `5:` import { kpiCard, sectionCard } from "../lib/parts.js";
- `167:` select("svc_villages", { columns: "id,name_ar,area_id,sort", order: "sort.asc", limit: 1000 }).then((r) => r.rows).catch(() => []),
- `168:` select("svc_areas", { columns: "id,name_ar,sort", order: "sort.asc", limit: 500 }).then((r) => r.rows).catch(() => []),
- `394:` rpc(RPCS.serviceAreas, { p_service: svc.id }).then((r) => (Array.isArray(r) ? r : [])).catch(() => []),
- `432:` const rows = await rpc(RPCS.serviceRequirements, { p_service: svc.id }).then((r) => (Array.isArray(r) ? r : [])).catch(() => []);
- `475:` const rows = await rpc(RPCS.specializations, { p_service: svc.id }).then((r) => (Array.isArray(r) ? r : [])).catch(() => []);

## assets/js/pages/cms.js  —  16 سطر في الريبو بس · 19 سطر في المنشور بس

- `5:` import { kpiCard, sectionCard, listController } from "../lib/parts.js";
- `33:` await Promise.all([loadCatalog().catch(() => {}), loadPlaces().catch(() => {})]);
- `154:` let rows = [];
- `155:` try { rows = asArray(await rpc(RPCS.templates, {}), ["templates"]); } catch { rows = []; }
- `167:` empty: "مفيش قوالب معرّفة لسه",
- `211:` let rows = [];
- `212:` try { rows = asArray(await rpc(RPCS.cmsPages, {}), ["pages"]); } catch { rows = []; }
- `225:` empty: "مفيش صفحات لسه",
- `272:` let rows = [];
- `273:` try { rows = asArray(await rpc(RPCS.banners, {}), ["banners"]); } catch { rows = []; }
- `286:` empty: "مفيش بانرات لسه",
- `336:` let rows = [];
- `337:` try { rows = asArray(await rpc(RPCS.faqs, {}), ["faqs"]); } catch { rows = []; }
- `349:` empty: "مفيش أسئلة لسه",
- `394:` let rows = [];
- `395:` try { rows = asArray(await rpc(RPCS.featureFlags, {}), ["flags"]); } catch { rows = []; }

## assets/js/pages/community.js  —  6 سطر في الريبو بس · 7 سطر في المنشور بس

- `126:` } catch { /* لو القراءة فشلت نكمل باللي عندنا */ }
- `128:` const places = await loadPlaces().catch(() => null);
- `231:` catch { failed++; }
- `311:` await Promise.all([loadCatalog().catch(() => {}), loadPlaces().catch(() => {})]);
- `425:` await loadPlaces().catch(() => {});
- `433:` } catch { metaById = {}; }

## assets/js/pages/dashboard.js  —  25 سطر في الريبو بس · 52 سطر في المنشور بس

- `4:` import { h, icon, areaChart, barList, donut, emptyState, errorState, input, field, clear } from "../lib/ui.js";
- `5:` import { kpiCard, sectionCard } from "../lib/parts.js";
- `15:` let d = {}, fin = {}, jobs = [], auditRows = [], orders = [], errTotal = NaN, err24 = NaN, errHour = NaN, errPrev = NaN;
- `16:` try {
- `17:` const [dash, summary, jobRows, audit, ordRows, errRes] = await Promise.all([
- `19:` rpc(RPCS.financeSummary, {}).catch(() => ({})),
- `20:` rpc(RPCS.jobs, { p_status: "all", p_limit: 500 }).catch(() => []),
- `21:` rpc(RPCS.audit, { p_limit: 200 }).catch(() => []),
- `22:` rpc(RPCS.orders, { p_status: "all", p_limit: 500 }).catch(() => []),
- `23:` rpcAny([RPCS.errorsSummary], {}).catch(() => ({ ok: false })),
- `25:` d = dash || {};
- `26:` fin = summary || {};
- `27:` jobs = asArray(jobRows, ["jobs"]);
- `28:` auditRows = asArray(audit, ["audit"]);
- `29:` orders = asArray(ordRows, ["orders"]);
- `32:` /* svc_admin_errors_summary بيرجع: last_hour, last_24h, prev_24h_count, repeated[], trend_pct */
- `34:` err24 = errTotal;
- `36:` errPrev = Number(es.prev_24h_count ?? NaN);
- `38:` } catch (e) {
- `39:` return errorState(e, () => location.reload());
- `72:` : "المصدر لسه مش نازل",
- `152:` h("div", { class: "kv" }, h("span", {}, "تحصيلات بانتظار المراجعة"), h("b", {}, `${num(fin.collections_pending_count)} · ${money(fin.collections_pending_amount)}`))
- `159:` h("div", { class: "kv" }, h("span", {}, "عمولات معفاة"), h("b", {}, money(fin.commission_waived))),
- `162:` h("div", { class: "kv" }, h("span", {}, "مزوّدون معتمدون"), h("b", {}, num(d.providers)))
- `282:` h("td", { class: "small muted" }, entityLabel(a.entity))))))) : h("div", {}),

## assets/js/pages/docs.js  —  1 سطر في الريبو بس · 2 سطر في المنشور بس

- `61:` } catch { providers = {}; }

## assets/js/pages/finance.js  —  8 سطر في الريبو بس · 24 سطر في المنشور بس

- `5:` import { kpiCard, sectionCard } from "../lib/parts.js";
- `414:` const providers = await rpc(RPCS.providers, { p_status: "approved" }).then((x) => asArray(x, ["providers"])).catch(() => []);
- `440:` try { providers = asArray(await rpc(RPCS.providers, { p_status: "approved" }), ["providers"]); } catch { providers = []; }
- `451:` let items = [];
- `452:` try { items = asArray(await rpc(RPCS.commissionDue, { p_provider: pid }), ["items"]); } catch (e) { items = []; }
- `454:` if (!items.length) {
- `478:` let items = [];
- `482:` } catch { items = []; }

## assets/js/pages/jobs.js  —  1 سطر في الريبو بس · 2 سطر في المنشور بس

- `101:` try { detail = await rpc(RPCS.jobDetail, { p_job: j.id }); } catch { detail = null; }

## assets/js/pages/locations.js  —  24 سطر في الريبو بس · 6 سطر في المنشور بس

- `6:` import { kpiCard, sectionCard, permissionState } from "../lib/parts.js";
- `8:` import { can } from "../lib/me.js";
- `24:` /* بوابة الصلاحية: من غير places.read مفيش شاشة أصلاً، ومن غير places.write
- `25:` أزرار الفتح والقفل والتعديل والإضافة بتتقفل وبنقول السبب. */
- `26:` if (!can("places.read")) {
- `27:` wrap.append(permissionState("places.read", {
- `28:` title: "الأماكن مقفولة عليك",
- `29:` text: "شاشة التغطية الجغرافية محتاجة صلاحية places.read.",
- `33:` const mayWrite = can("places.write");
- `34:` const lockProps = () => (mayWrite ? {} : { disabled: "disabled", title: "محتاج صلاحية places.write" });
- `35:` if (!mayWrite) {
- `36:` wrap.append(h("div", { class: "card" },
- `37:` h("div", { class: "card__body small muted" },
- `38:` "الفتح والقفل والتعديل وإضافة الأماكن محتاجين صلاحية places.write — الأزرار دي مقفولة على حسابك.")));
- `140:` h("button", { ...lockProps(), class: "btn btn--primary btn--sm", onclick: () => editPlace("village", null), "aria-label": "إضافة قرية جديدة" }, "+ قرية"))),
- `157:` h("button", { ...lockProps(), class: "btn btn--ghost btn--sm", onclick: () => editPlace("village", v) }, "تعديل"),
- `159:` ...lockProps(),
- `169:` if (!mayWrite) { toast("محتاج صلاحية places.write", "error"); return; }
- `196:` if (!mayWrite) { toast("محتاج صلاحية places.write", "error"); return; }
- `244:` h("button", { ...lockProps(), class: "btn btn--ghost btn--sm", onclick: () => editPlace("governorate", null), "aria-label": "إضافة محافظة" }, "+")),
- `249:` h("button", { ...lockProps(), class: "btn btn--ghost btn--sm", onclick: () => editPlace("area", null), "aria-label": "إضافة مركز أو مدينة" }, "+")),
- `347:` if (!mayWrite) { toast("محتاج صلاحية places.write", "error"); return; }
- `378:` h("td", {}, h("button", { ...lockProps(), class: "btn btn--primary btn--sm", onclick: () => openPlace(item) }, "افتح")))))))
- `410:` ...lockProps(),

## assets/js/pages/moderation.js  —  9 سطر في الريبو بس · 18 سطر في المنشور بس

- `70:` const [rep, rev, dis] = await Promise.all([
- `71:` rpc(RPCS.reportsList, { p_status: "all", p_limit: 200 }).catch(() => []),
- `72:` select(TABLES.reviews, { columns: "*", order: "created_at.desc", limit: 100 }).catch(() => ({ rows: [] })),
- `73:` rpc(RPCS.disputes, { p_status: "open" }).catch(() => []),
- `75:` reports = asArray(rep, ["reports"]);
- `76:` reviews = rev.rows || [];
- `77:` disputes = asArray(dis, ["disputes"]);
- `78:` } catch (e) {
- `79:` return errorState(e, () => location.reload());

## assets/js/pages/notifications.js  —  1 سطر في الريبو بس · 2 سطر في المنشور بس

- `190:` } catch (e) { return null; }

## assets/js/pages/orders.js  —  2 سطر في الريبو بس · 3 سطر في المنشور بس

- `135:` try { detail = await rpc(RPCS.orderDetail, { p_order: o.id }); } catch { detail = null; }
- `221:` await Promise.all([loadCatalog().catch(() => {}), loadPlaces().catch(() => {})]);

## assets/js/pages/payments.js  —  1 سطر في الريبو بس · 3 سطر في المنشور بس

- `201:` title: "كود الطلب مش متاح دلوقتي",

## assets/js/pages/providers.js  —  3 سطر في الريبو بس · 9 سطر في المنشور بس

- `30:` const mine = await rpc(RPCS.providerSpecializationsGet, { p_provider: p.id }).catch(() => []);
- `37:` box.append(h("div", { class: "small muted" }, "مش قادر أجيب التخصصات دلوقتي."));
- `137:` await loadCatalog().catch(() => {});

## assets/js/pages/settings.js  —  13 سطر في الريبو بس · 25 سطر في المنشور بس

- `4:` import { h, toast, field, input, errorState, pill } from "../lib/ui.js";
- `5:` import { kpiCard, sectionCard } from "../lib/parts.js";
- `16:` const [sett, rl, ad] = await Promise.all([
- `18:` rpc(RPCS.rolesList, {}).catch(() => ({})),
- `19:` rpc(RPCS.audit, { p_limit: 40 }).catch(() => []),
- `21:` s = sett?.settings || sett || {};
- `22:` roles = asArray(rl.roles || rl, ["roles"]);
- `23:` audit = asArray(ad, ["audit"]);
- `24:` } catch (e) {
- `25:` return errorState(e, () => location.reload());
- `26:` }
- `135:` body: roles.length
- `149:` body: audit.length

## assets/js/pages/users.js  —  4 سطر في الريبو بس · 4 سطر في المنشور بس

- `5:` import { listController, kvList, sectionCard } from "../lib/parts.js";
- `158:` let roles = [];
- `163:` } catch { roles = []; }
- `226:` roles.length ? h("div", { class: "field" }, h("span", { class: "field__label" }, "صلاحيات إدارية (أدوار)"), ...roleChecks.map((r) => r.el)) : null,

## assets/js/version.js  —  4 سطر في الريبو بس · 8 سطر في المنشور بس

- `3:` (مثال: publish-2026-12-07.3). الاسم ثابت هنا، والـtag بيتعمل بنفس الاسم.
- `4:` committed_at: وقت الكوميت (بيتحدّث مع كل نشرة). */
- `6:` release: "publish-2026-12-07.3",
- `7:` committed_at: "2026-12-07T13:00:00+02:00",
