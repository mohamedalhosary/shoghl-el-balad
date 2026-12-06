# شغل البلد — الباك اند (Supabase)

قاعدة البيانات والتخزين والصلاحيات كلها في مجلد `migrations/`. كل التغييرات بتمر من مالك الكتالوج، ومفيش أي تغيير بيتنفذ على الـDB من غير migration موثّق.

## ترتيب التشغيل (من قاعدة فاضية)

| # | الملف | بيعمل إيه |
|---|---|---|
| 1 | `000_platform_bootstrap.sql` | سكيما `auth` و`auth.uid()` و`auth.users` والأدوار — no-op على مشروع Supabase قائم |
| 2 | `000_baseline.sql` | الجداول والقيود والفهارس والدوال والسياسات والـtriggers والصلاحيات |
| 3 | `000_baseline_part2.sql` | الجزء المكمّل من الـlive (CMS، الفعاليات، الرياضة، السوق، تسويات العمولات، push) |
| 4 | `000_seed.sql` | الداتا الأساسية (أقسام، خدمات، قرى، أدوار، صلاحيات، حقول نماذج) |
| 5 | `035_collection_record_message.sql` | رسالة تسجيل التحصيل |
| 6 | `039_provider_requires_phone.sql` | رقم الهاتف مطلوب للمزوّد |
| 7 | `040_commission_rate_10pct.sql` | العمولة 10% |
| 8 | `041_activate_categories.sql` | تفعيل الأقسام غير المخفية |
| 9 | `042_commission_on_agreed_when_uncollected.sql` | توثيق قاعدة العمولة عند غياب المبلغ المحصّل |
| 10 | `043_catalog_images.sql` | bucket صور الكتالوج + دوال ربط الصور |
| 11 | `044_storage_delete_and_portfolio_check.sql` | حذف ملفات المستخدم + فحص صور شغل المزوّد |
| 12 | `045_media_upload_validation.sql` | فحص إن ملفات الطلب/صور الشغل مرفوعة فعلاً + PDF للطلبات |
| 13 | `046_order_events.sql` | سجل أحداث الطلب (إنشاء/تغيير حالة/تغيير مالي) + `svc_order_events_list` |
| 14 | `047_order_snapshot.sql` | تجميد بيانات الخدمة والقسم والنموذج وقت الطلب + `svc_order_snapshot_get` |
| 15 | `048_job_completions.sql` | سجل إتمام الشغل + ملاحظات الطرفين + إثبات الإتمام في `svc-proofs` |
| 16 | `049_provider_doc_history.sql` | سجل مستندات المزوّد (إضافة/مراجعة/تحديث) + `svc_provider_doc_history_list` |
| 17 | `050_retention_policy.sql` | سياسة الاحتفاظ والمسح + معاينة + تنفيذ محكوم بسويتش مقفول |

الوضع الحالي على الـlive بعد 050: 84 جدول، 253 دالة تطبيق (284 إجمالي مع 31 دالة pg_trgm)، 77 سياسة RLS، 42 trigger، 222 index، 3 views.
آخر تحقق من "البناء من الصفر" اتعمل قبل 043 وكان مطابق (79 جدول / 231 دالة). لازم يتعاد بعد 050 — لسه متعادش.

سكربتات القبول في `tests/` وبتشتغل بأمر واحد وكلها بتعمل rollback:
`acceptance_21.sql` (21.1 → 21.8)، `acceptance_043_catalog_images.sql`، `acceptance_044_storage.sql`، `acceptance_045_media_validation.sql`، `acceptance_046_order_events.sql`، `acceptance_047_order_snapshot.sql`، `acceptance_048_job_completions.sql`، `acceptance_049_provider_doc_history.sql`، `acceptance_050_retention_policy.sql`.

## قواعد التخزين (Storage)

| الـbucket | قراءة | الحجم الأقصى | الأنواع | مين يكتب |
|---|---|---|---|---|
| `svc-avatars` | عامة | 5MB | jpeg/png/webp | المستخدم نفسه |
| `svc-local-media` | عامة | 10MB | jpeg/png/webp | المستخدم نفسه (وصور شغل المزوّد) |
| `svc-catalog-images` | عامة | 2MB | jpeg/png/webp | الأدمن بس |
| `svc-order-photos` | خاصة | 10MB | jpeg/png/webp/pdf | صاحب الملف أو الأدمن |
| `svc-proofs` | خاصة | 10MB | jpeg/png/webp/pdf | صاحب الملف أو الأدمن |
| `svc-provider-docs` | خاصة | 10MB | jpeg/png/webp/pdf | صاحب الملف أو الأدمن |

### القاعدة اللي أي كلاينت يلتزم بيها

> **كل ملف يرفعه مستخدم لازم يكون مساره `<auth.uid()>/...` — أي رفعة بمسار مختلف بترفضها سياسة RLS على `storage.objects`.**

أمثلة:
- صورة شخصية: `<uid>/avatar.webp` في `svc-avatars`
- صورة شغل مزوّد: `<uid>/portfolio/work1.webp` في `svc-local-media`
- صور طلب: `<uid>/orders/<order-id>/1.webp` في `svc-order-photos`
- مستندات طلب: `<uid>/orders/<order-id>/1.pdf` في `svc-order-photos` (PDF لحد 10 ميجا) — الفيديو ممنوع حاليًا
- إثبات إتمام: `<uid>/jobs/<job-id>/1.webp` أو `.pdf` في `svc-proofs` (لحد 10 ميجا، 6 ملفات)
- صورة قسم/خدمة (أدمن بس): `categories/<slug>-<ts>.webp` أو `services/<slug>-<ts>.webp` في `svc-catalog-images`

المستخدم يقدر يمسح ملفاته (سياسة `svc_storage_delete`) في الـ5 buckets بتاعة المستخدمين، ومش قادر يمسح ملفات غيره.

## دوال الصور والملفات

| الدالة | الصلاحية | بتعمل إيه |
|---|---|---|
| `svc_catalog_image_policy()` | عامة | ترجّع bucket الصور والحدود والأنواع وقاعدة الرابط |
| `svc_admin_category_media_set(p_category, p_kind, p_value, p_reason)` | `catalog.write` | تربط صورة/أيقونة بقسم + تدقيق |
| `svc_admin_service_media_set(p_service, p_kind, p_value, p_reason)` | `catalog.write` | تربط صورة/أيقونة بخدمة + تدقيق |
| `svc_provider_portfolio_attach(p_path, p_caption)` | مزوّد | تتحقق من الملف (وجود/نوع/حجم) وتربط صورة شغل (أقصى 12) |
| `svc_storage_file_check(bucket, path, max_bytes, mimes)` | داخلية | فحص مشترك للملفات المرفوعة |

## ملاحظات

- الكتابة كلها عبر دوال `SECURITY DEFINER`؛ الجداول للقراءة بس على مستوى `authenticated`.
- السجلات المالية append-only، والتصحيح بيتم بقيد عكسي موثّق.
- `storage.protect_delete` بيمنع الحذف المباشر من جداول التخزين — الحذف عبر Storage API أو بضبط `storage.allow_delete_query` (للاختبارات بس).


## سياسة الاحتفاظ والمسح
الأرقام متسجلة كبيانات في `svc_retention_policy` (17 فئة) — تتعدّل من غير migration.
- الطلبات المغلقة: تشويه الحقول الشخصية بعد 24 شهر (الصف والمبالغ بيفضلوا).
- مرفقات الطلبات: مسح الملفات بعد 12 شهر. الإشعارات 3 شهور، طابور الإشعارات شهر، التدقيق 36 شهر.
- المستندات المرفوضة: 3 شهور. الشكاوى والنزاعات: 36 شهر.
- السجلات المالية (7 جداول): `keep` — ممنوع أي مسح.
- `svc_admin_retention_preview()` أعداد بس، و`svc_admin_retention_run(p_dry_run boolean default true)` بحد 500 صف لكل فئة.
- **السويتش `retention_enabled` في `svc_feature_flags` مقفول** — التنفيذ الفعلي بيرفض لحد ما المالك يفتحه. مفيش pg_cron؛ التشغيل يدوي.
