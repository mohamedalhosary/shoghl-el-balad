# shoghl-el-balad — قاعدة البيانات (Supabase)

مشروع Supabase: `shoghl-elbalad` — ref `inunyrqprjwhgwzrvquw`
كل الجداول والدوال في schema `public` وبادئة `svc_`.

هذا الملف هو المرجع الوحيد لتشغيل المشروع من الصفر. أي تعديل على الـschema بيدخل من هنا
كـmigration جديدة، ومفيش أي تغيير بيتعمل باليد على قاعدة البيانات الحقيقية.

---

## 1. التشغيل من الصفر

الترتيب مهم. الملفات في `db/migrations/` بتتنفّذ بالترتيب الرقمي، ومفيش migration بتفترض
إن اللي قبلها اتنفّذ باليد.

الترتيب الإلزامي:

1. `bootstrap`
2. `baseline`
3. `part2`
4. `000_seed`
5. `035`
6. `039`
7. `040`
8. باقي الأرقام تصاعديًا حتى `060`

مينفعش أي خطوة تتخطى اللي قبلها.

**تحذير ترتيب:** `040_commission_rate_10pct.sql` بيفشل لو اتنفّذ قبل `000_seed.sql`،
لأنه بيتأكد إن `svc_commission_rate()` = 0.10 وصف الإعدادات لسه مش موجود.
الترتيب الصحيح: bootstrap → baseline → part2 → seed → 035 → 039 → 040 → باقي الأرقام.

كل الهجرات idempotent (`create or replace` / `if not exists`)، فإعادة تشغيل واحدة مش بتكسر حاجة.

## 2. خط الأساس (baseline) — مطابق للإنتاج

آخر تحقق ببناء كامل من الصفر على قاعدة فاضية (2026-12-06):

| العنصر | العدد |
|---|---|
| جداول `public` | 85 |
| دوال التطبيق (`svc_*`) | 272 |
| سياسات RLS | 78 |
| triggers | 51 |
| indexes | 232 |
| سياسات storage | 16 |
| buckets | 8 |
| feature flags | 6 |

أي فرق بين الأرقام دي واللي بيتطلع من البناء من الصفر = فيه object اتعمل باليد على
الإنتاج ومش موجود في migration، ولازم يتضاف في migration (زي ما حصل في 057 و058).

البيانات الأساسية: 160 قسم، 363 خدمة، 2 قرية، 6 أدوار، 33 صلاحية، 24 حقل قسم،
عمولة 0.10، 17 صف سياسة احتفاظ.

## 3. قواعد الأمان المتّبعة في كل الجداول والدوال

1. **مفيش كتابة مباشرة على الجداول.** الجداول `select` فقط للـ`authenticated`؛ كل كتابة
   بتمر من دالة `security definer`.
2. **كل دالة إدارية بتبدأ بفحص صلاحية** (`svc_require_admin()` أو
   `svc_require_permission('...')`) قبل أي شغل.
3. **`search_path` مثبّت** على `public, pg_temp` في كل دالة `security definer`.
4. **السجلات المالية append-only.** التصحيح بقيد عكسي، مش بتعديل.
5. **الـaudit إجباري.** كل دالة إدارية بتكتب صف في `svc_audit` بالـactor والسبب
   (`p_reason`). triggers `svc_audit_row` بتسجّل insert/update/delete على 17 جدول حساس،
   وبتخزّن القيم قبل/بعد في `meta.before` / `meta.after`.
6. **مفيش أسرار في الكود.** لا مفاتيح ولا باسوردات ولا توكنات في أي migration أو سكربت.
7. **`is_test` من أول لحظة.** أي صف اختبار في الكتالوج بيتعلّم `is_test = true` وقت
   الإنشاء، وبيتشال بعد الاختبار.

## 4. ملفات الرفع (storage)

8 buckets: `svc-avatars`, `svc-catalog-images`, `svc-chat-media`, `svc-local-media`,
`svc-order-photos`, `svc-proofs`, `svc-provider-docs`, `svc-report-attachments`.

- مسار أي ملف بيرفعه مستخدم لازم يبدأ بـ`<auth.uid()>/` (ما عدا صور الكتالوج اللي
  بترفعها الإدارة تحت `categories/` و`services/`).
- `svc_storage_file_check(path, mime, size)` هو الفحص الموحّد للنوع والحجم والمسار.
- الحذف المباشر من `storage.objects` محجوب بـ`storage.protect_delete` إلا لو
  `storage.allow_delete_query = 'true'`، واللي بيتظبط جوه الدالة بس.

## 5. البحث العربي (052)

`svc_norm_ar(text)` بيوحّد النص (همزات، تاء مربوطة، تشكيل، تطويل، أرقام عربية).
كل جدول قابل للبحث عنده عمود `<col>_norm` بيتحدّث بـtrigger `svc_norm_apply`،
وفوقه فهرس `GIN (gin_trgm_ops)`.

**مهم:** الأعمدة `_norm` عادية مش `generated always as ... stored`، لأن العمود المولّد
بيمنع الـplanner من استخدام فهرس الـtrigram. لو حوّلتها لعمود مولّد، البحث بيرجع
sequential scan.

## 6. الاختبارات

كل هجرة ليها سكربت قبول في `db/tests/` بنفس الرقم: `acceptance_0NN*.sql`.
كل سكربت بيطبع جدول PASS/FAIL في الآخر، وبيشتغل جوه transaction واحدة بتنتهي بـ`rollback`
فمش بيسيب أثر على البيانات.

```
psql -X -v ON_ERROR_STOP=1 -f db/tests/acceptance_059.sql
```

سكربتات القبول بتشتغل ببيانات جلسة مدير عام
(`select set_config('request.jwt.claims', '{"sub":"<admin uuid>"}', true)`)
وبتختبر كمان حالات الرفض (مستخدم عادي، صف حقيقي، معرّف غلط).

## 7. الهجرات 043 → 059 (شغل وكيل الباك-إند)

الأساس 001 → 042 جاي من حزمة الريبو الأصلية. اللي بعدها:

| # | الموضوع |
|---|---|
| 043 | صور الكتالوج (أقسام وخدمات) |
| 044 | حذف من storage + فحص معرض الأعمال |
| 045 | تحقق رفع الميديا |
| 046 | أحداث الطلب |
| 047 | لقطة الطلب (snapshot) |
| 048 | إتمام الشغل |
| 049 | تاريخ مستندات المزوّد |
| 050 | سياسة الاحتفاظ بالبيانات |
| 051 | تفريغ صور الكتالوج + حالات hidden/archived |
| 052 | توحيد البحث العربي |
| 053 | تحليلات الإدارة (بدون بيانات شخصية) |
| 054 | مرفقات البلاغات |
| 055 | تحقق ميديا المحادثات |
| 056 | `is_test` في حفظ الكتالوج |
| 057 | buckets وسياسات storage الأساسية |
| 058 | feature flags الأساسية |
| 059 | فلاجز الإنشاء في حفظ الأقسام + حذف صفوف الاختبار |
| 060 | is_active عند إنشاء الخدمة + is_test في الأماكن والمستندات + التدخّل الإداري + svc_admin_audit_list + حي |
| 061 | تدقيق قبل/بعد لدفعة أولى من الدوال القديمة + بروفايل المزوّد لنفسه + تعطيل الحساب فعلًا + svc_admin_user_set_test |
| 062 | توحيد اسم الكيان في التدقيق (svc_audit_canonical) + الدفعة التانية من التدقيق + إصلاح svc_admin_settings_set |

## 8. ما تغيّر في 059

- `svc_admin_category_save` — مسار الإنشاء بقى يحترم `is_hidden` و`is_active`
  اللي جايين من الداشبورد. نفس التوقيع ونفس شكل الرد. **المتأثر:** الداشبورد (إصلاح سلوك،
  مفيش تغيير في الكود المطلوب).
- `svc_admin_delete_test_row(p_kind text, p_id uuid, p_reason text default null)` — دالة
  جديدة بتحذف صفوف `is_test = true` بس، مع صف audit. **المتأثر:** الداشبورد (زر تنضيف
  اختياري)، التطبيق (مفيش).

## 8-ب. ما تغيّر في 060

- `svc_admin_service_save` — الإنشاء بقى يحترم `is_active:false` (كان بيخزّن true دايمًا). نفس التوقيع. **المتأثر:** اللوحة (إصلاح، مفيش كود مطلوب).
- `svc_admin_place_save` — بيقبل `is_test` على مستوى الحي/القرية. نفس التوقيع. **المتأثر:** اللوحة.
- `svc_admin_service_requirement_save` — بيقبل `is_test`. نفس التوقيع. **المتأثر:** اللوحة.
- `svc_admin_category_save` / `svc_admin_service_save` — صف التدقيق بقى فيه `before` و`after` (كان بيخزّن الطلب الخام). نفس الشكل الخارجي. **المتأثر:** اللوحة (سجل التدقيق).
- `svc_admin_audit_list(p_entity, p_entity_id, p_from, p_to, p_limit, p_offset)` — جديدة، صلاحية `audit.read`. **المتأثر:** اللوحة.
- `svc_admin_order_intervene(p_order, p_action, p_reason)` — جديدة، صلاحية `orders.intervene`، الإجراءات: `cancel` و`expire`، سبب إلزامي، `cancelled_by='admin'`، تدقيق قبل/بعد. **المتأثر:** اللوحة. التطبيق: مفيش.
- `svc_admin_job_intervene(p_job, p_action, p_reason)` — جديدة، صلاحية `jobs.intervene`، الإجراء `cancel`، بتتخطى تجميد النزاع عن قصد. **المتأثر:** اللوحة.
- `svc_areas.kind` — زاد `neighborhood` (حي). **المتأثر:** اللوحة (اختيار النوع).
- صلاحيات جديدة: `orders.intervene`، `jobs.intervene` (ممنوحة لـ`admin_super` و`admin_ops`).

## 8-ج. ما تغيّر في 061

- 7 دوال قديمة بقت تسجّل `before`/`after` في التدقيق بدل الطلب الخام: `svc_admin_field_save`، `svc_admin_field_delete`، `svc_admin_specialization_save`، `svc_admin_service_area_set`، `svc_admin_provider_specializations`، `svc_admin_notify`، `svc_admin_points`. نفس التوقيعات. **المتأثر:** اللوحة (سجل التدقيق).
- `svc_provider_detail` — صاحب الحساب (والأدمن) بيشوف صف المزوّد مهما كانت حالة التوثيق، والتليفون بيظهر لصاحب الحساب كمان. نفس التوقيع. **المتأثر:** التطبيق (شاشة «ملفي»).
- `svc_admin_user_set` — التعطيل بقى يحط `auth.users.banned_until` مع `is_blocked`، يعني الحساب بيتقفل فعلًا مش بس علم. نفس التوقيع. **المتأثر:** اللوحة.
- `svc_admin_user_set_test(p_user, p_is_test, p_reason)` — جديدة، صلاحية `users.block`، بتعلّم `is_test` وبتعطّل الحساب، مع تدقيق قبل/بعد. **المتأثر:** اللوحة.

## 8-د. ما تغيّر في 062

- `svc_audit_canonical(text)` — جديدة. بتحوّل أي اسم كيان قصير (`order`, `job`, `settings`, `dispute`, ...) لاسم الجدول الكامل. الاسم النهائي الموحّد في سجل التدقيق هو **اسم الجدول الكامل**: `svc_orders`, `svc_jobs`, `svc_categories`, `svc_services`, `svc_providers`, `svc_disputes`, `svc_settings`, ... **المتأثر:** اللوحة (فلتر واحد بدل اتنين).
- `svc_audit_write` — بقت تخزّن الاسم الموحّد.
- `svc_admin_audit_list` — بتقبل الاسم القصير أو الكامل، وبترجّع `entity` موحّد + `entity_raw` للاسم المخزَّن. الصفوف القديمة بتظهر بالاسم الموحّد من غير تعديل السجل.
- 7 دوال بقت تسجّل قبل/بعد: `svc_admin_provider_review`, `svc_admin_doc_review`, `svc_admin_dispute_resolve`, `svc_open_dispute`, `svc_dispute_attach_evidence`, `svc_admin_settings_set`, `svc_admin_set_test_mode`. نفس التوقيعات. **المتأثر:** اللوحة.
- `svc_admin_settings_set` — **إصلاح**: كانت بتشير لأعمدة مش موجودة (`min_topup`, `min_payout`, `daily_topup_limit`, `max_balance`, `app_instapay`) وكانت بتفشل على أي نداء. بقت بتحدّث الأعمدة الحقيقية بس (بدون `commission_rate`، دي ليها مسارها). **المتأثر:** اللوحة.

## 9. قواعد التعديل

1. تغيير في شكل خرج دالة → نفس التوقيع، شكل الخرج يفضل زي ما هو.
2. أي حاجة جديدة → دالة جديدة. ممنوع تغيير باراميترات دالة موجودة.
3. ممنوع breaking change من غير تنسيق مسبق مع التطبيق والداشبورد.
4. كل تغيير بيتبلّغ في سطرين: الدالة / اللي اتغير / مين المتأثر.
5. أي تغيير schema بيمر من وكيل الباك-إند بس.

## 8-هـ. ما تغيّر في 063 و064

- `svc_admin_jobs` — **إصلاح**: كان فيها `and not j.is_test` فالشغلانات التجريبية ما كانتش بتظهر أبدًا للوحة. بقت تحترم `svc_settings.hide_test_data` زي باقي الشاشات، وبترجّع `is_test` في كل صف. نفس التوقيع. **المتأثر:** اللوحة (شاشة الشغلانات).
- `svc_settings` — أعمدة جديدة: `contact_email`, `contact_whatsapp`, `contact_address` (text). **المتأثر:** اللوحة + التطبيق (صفحة «تواصل معنا»).
- `svc_admin_settings_patch(p jsonb, p_reason)` — **إصلاح**: بقت ترفض أي مفتاح مش معروف بخطأ واضح (`مفاتيح غير معروفة: ...`) بدل ما تتجاهله، وبقت تحفظ أعمدة التواصل + `marketplace_enabled`، وبتسجّل تدقيق قبل/بعد. نفس التوقيع. **المتأثر:** اللوحة (شاشة الإعدادات).
- `svc_admin_place_save(p jsonb)` — **إصلاح**: بتولّد `slug` من الاسم لو مش مبعوت (بدل ما الإنشاء يفشل)، وبترجّع `is_test` و`slug` في الرد. نفس التوقيع. **المتأثر:** اللوحة (شاشة الأماكن).
- `svc_report_content(p_target_type, p_target_id, p_reason_code, p_body)` — أي بلاغ من حساب `is_test` بيتخزّن بـ`is_test = true` أوتوماتيك. نفس التوقيع. **المتأثر:** التطبيق (مفيش تغيير مطلوب).
- `svc_admin_job_listing_save(p jsonb)` — كانت موجودة بتوقيع `(jsonb)` من غير تدقيق ومن غير `is_test` وبتتجاهل المحافظة/الحي/القرية في التحديث. اترقّت في نفس المكان، توقيع واحد بس (مفيش overload)، صلاحية `community.publish`، تدقيق قبل/بعد، والسبب من `p->>'reason'`. بتقبل `employer`/`employer_name` و`contact`/`phone`. **المتأثر:** اللوحة.
- تنظيف: اتحذفوا بلاغين اختبار من حساب `01100000101` (مع المرفق وملفه في `svc-report-attachments`)، 6 منشورات محلية تجريبية، قرية اختبار `a69b12f1`، وطلبَي مستندات على المزوّدين التجريبيين. سجل التدقيق ما اتلمسش.
