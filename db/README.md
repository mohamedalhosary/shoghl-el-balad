# شغل البلد — الباك إند (Supabase / PostgreSQL)

باك إند منصّة الخدمات المحلية: قاعدة بيانات PostgreSQL على Supabase، كل منطق العمل جوه دوال
`SECURITY DEFINER`، والجداول قراءة فقط للعميل عبر RLS.

- المشروع: Supabase، ref `inunyrqprjwhgwzrvquw`، سكيما `public`، كل الجداول بادئتها `svc_`.
- مفيش أي سر أو مفتاح أو كلمة سر في هذا الريبو. الاتصال بيتعمل من الخزنة.

## الوضع الحالي (6 ديسمبر 2026، بعد 055)

| العنصر | العدد |
|---|---|
| جداول | 85 |
| دوال تطبيق | 266 |
| سياسات RLS (public) | 78 |
| سياسات تخزين | 16 |
| triggers | 51 |
| indexes | 232 (منها 9 trigram) |
| views | 3 (`svc_public_providers`, `svc_public_reviews`, `svc_public_settings`) |
| buckets | 8 |

## ترتيب تشغيل الملفات

| # | الملف | المحتوى |
|---|---|---|
| 1 | `000_platform_bootstrap.sql` | سكيما `auth` و`auth.uid()` و`auth.users` والأدوار — no-op على مشروع Supabase قائم |
| 2 | `000_baseline.sql` | الجداول والقيود والفهارس والدوال والسياسات والـtriggers والصلاحيات |
| 3 | `000_baseline_part2.sql` | الجزء المكمّل (CMS، الفعاليات، الرياضة، السوق، تسويات العمولات، push) |
| 4 | `000_seed.sql` | الداتا الأساسية (أقسام، خدمات، قرى، أدوار، صلاحيات، حقول نماذج) |
| 5 | `035_collection_record_message.sql` | رسالة تسجيل التحصيل |
| 6 | `039_provider_requires_phone.sql` | رقم الهاتف مطلوب للمزوّد |
| 7 | `040_commission_rate_10pct.sql` | العمولة 10% |
| 8 | `041_activate_categories.sql` | تفعيل الأقسام غير المخفية |
| 9 | `042_commission_on_agreed_when_uncollected.sql` | توثيق قاعدة العمولة عند غياب المبلغ المحصّل |
| 10 | `043_catalog_images.sql` | bucket صور الكتالوج + دوال ربط الصور |
| 11 | `044_storage_delete_and_portfolio_check.sql` | حذف ملفات المستخدم + فحص صور شغل المزوّد |
| 12 | `045_media_upload_validation.sql` | فحص إن ملفات الطلب مرفوعة فعلاً + PDF للطلبات |
| 13 | `046_order_events.sql` | سجل أحداث الطلب + `svc_order_events_list` |
| 14 | `047_order_snapshot.sql` | تجميد بيانات الخدمة والنموذج وقت الطلب + `svc_order_snapshot_get` |
| 15 | `048_job_completions.sql` | سجل إتمام الشغل + ملاحظات الطرفين + إثبات الإتمام |
| 16 | `049_provider_doc_history.sql` | سجل مستندات المزوّد + `svc_provider_doc_history_list` |
| 17 | `050_retention_policy.sql` | سياسة الاحتفاظ والمسح + معاينة + تنفيذ محكوم بسويتش |
| 18 | `051_catalog_media_clear_and_status.sql` | إزالة صورة/أيقونة + حالات `hidden`/`archived` للأقسام |
| 19 | `052_arabic_search_normalization.sql` | تطبيع البحث العربي + فهارس trigram + `svc_search_all` |
| 20 | `053_admin_analytics.sql` | تحليلات الأدمن (تحويل، إلغاء، نزاعات، زمن أول عرض، نشاط) |
| 21 | `054_report_attachments.sql` | مرفقات البلاغات (bucket + جدول + 3 دوال) |
| 22 | `055_chat_media_validation.sql` | فحص ميديا المحادثات في bucket خاص |
| 23 | `056_admin_save_is_test.sql` | `is_test` يتسجّل في حفظ القسم والخدمة |
| 24 | `057_storage_baseline_buckets.sql` | 5 buckets + 3 سياسات تخزين كانت على الـlive ومش في الملفات |
| 25 | `058_seed_feature_flags.sql` | 5 سويتشات كانت على الـlive ومش في الملفات |

### متطلبات قبل التشغيل من الصفر
1. مشروع Supabase فيه سكيما `storage` (بيوفرها Supabase تلقائيًا).
2. الامتدادات: `pg_trgm`, `pgcrypto`, `uuid-ossp`.
3. ملفات `000_*` بتفترض سكيما `auth` موجودة؛ `000_platform_bootstrap.sql` بيوفّرها لو مش موجودة.

## الأمان

- **RLS مفعّلة على 85/85 جدول**. الجداول قراءة فقط لـ`authenticated`، وكل الكتابة بتمرّ من دوال `SECURITY DEFINER`.
- 7 جداول عليها RLS بدون سياسة (`svc_push_outbox`, `svc_notification_templates`, `svc_referrals`,
  `svc_sports_tournaments`, `svc_sports_standings`, `svc_mkt_sellers`, `svc_feature_flags`) — deny-all مقصود،
  والوصول بدوال `SECURITY DEFINER` فقط.
- صلاحيات الأدمن: `svc_admins` + `svc_roles` + `svc_role_permissions` + `svc_permissions`، وكل دالة إدارية
  بتبدأ بـ`svc_require_permission('<code>')`.
- السجلات المالية append-only: `svc_commission_immutable`, `svc_ledger_immutable`, `svc_receipt_immutable`,
  `svc_audit_immutable` — والتصحيح بقيد عكسي موثّق.
- كل عملية إدارية بتتسجل في `svc_audit` (مين، إيه، إمتى، على أي سجل، القيمة قبل وبعد، والسبب).

## التخزين (8 buckets)

| bucket | النوع | الحد | الأنواع | مين يكتب |
|---|---|---|---|---|
| `svc-avatars` | عام | 5MB | jpeg/png/webp | المستخدم نفسه |
| `svc-local-media` | عام | 10MB | jpeg/png/webp | المستخدم نفسه (صور شغل المزوّد) |
| `svc-catalog-images` | عام | 2MB | jpeg/png/webp | الأدمن بس |
| `svc-order-photos` | خاص | 10MB | jpeg/png/webp/pdf | صاحب الملف أو الأدمن |
| `svc-proofs` | خاص | 10MB | jpeg/png/webp/pdf | صاحب الملف أو الأدمن |
| `svc-provider-docs` | خاص | 10MB | jpeg/png/webp/pdf | صاحب الملف أو الأدمن |
| `svc-report-attachments` | خاص | 10MB | jpeg/png/webp/pdf | المُبلِّغ (قراءة للمُبلِّغ والأدمن) |
| `svc-chat-media` | خاص | 10MB | jpeg/png/webp | مشاركي المحادثة (قراءة للمشاركين بس) |

> **كل ملف يرفعه مستخدم لازم يكون مساره `<auth.uid()>/...`** — أي رفعة بمسار مختلف بترفضها سياسة RLS.

أمثلة المسارات:
- صورة شخصية: `<uid>/avatar.webp` في `svc-avatars`
- صورة شغل مزوّد: `<uid>/portfolio/work1.webp` في `svc-local-media`
- صور طلب: `<uid>/orders/<order-id>/1.webp` في `svc-order-photos`
- مستند طلب: `<uid>/orders/<order-id>/1.pdf` في `svc-order-photos` (الفيديو ممنوع حاليًا)
- إثبات إتمام: `<uid>/jobs/<job-id>/1.webp` أو `.pdf` في `svc-proofs`
- مرفق بلاغ: `<uid>/reports/<report-id>/1.jpg` في `svc-report-attachments`
- ميديا محادثة: `<uid>/chat/<conversation-id>/1.jpg` في `svc-chat-media`

كل الدوال اللي بتسجّل مرفق بتتأكد إن الملف **مرفوع فعلاً** في الـbucket (`svc_storage_file_check`)،
وإن الحجم والنوع مطابقين للسياسة، قبل ما تكتب أي صف.

## البحث العربي (052)

- التطبيع في دالة واحدة `svc_norm_ar`: الهمزات (أ إ آ ٱ → ا)، الياء (ى ئ → ي)، الواو (ؤ → و)،
  التاء المربوطة (ة → ه)، التشكيل، التطويل (ـ)، والمسافات الزايدة.
- أعمدة مطبَّعة (`*_norm`) على 12 عمود في 9 جداول، بتتحدّث بـtrigger (`svc_norm_apply`)،
  وعليها 9 فهارس GIN trigram.
- **سبب استخدام عمود عادي مش `generated`**: PostgreSQL بيحوّل الـindex على عمود generated إلى index على
  التعبير، والـplanner مش بيطابق استعلام بيستخدم العمود نفسه مع التعبير — فالـindex بيبقى مش مستخدم.
- الدوال المطبَّعة: `svc_search_services`, `svc_search_providers`, `svc_mkt_listings_feed`, `svc_admin_users`
  (نفس التوقيع ونفس شكل الرجوع)، ودالة جديدة `svc_search_all(p_q, p_limit)` بتغطي الخدمات والأقسام
  والمزوّدين والمجتمع والأماكن.

## التحليلات (053)

`svc_admin_analytics(p_from timestamptz default null, p_to timestamptz default null)` — للأدمن بس
(`dashboard.read`)، آخر 30 يوم افتراضيًا، ومفيش أي داتا شخصية في الرد (أسماء أقسام وأماكن بس).
بتفصل بوضوح بين: المطلوب، المعروض، المقبول، المحصّل، العمولة المستحقة، والمسوّاة.

## سياسة الاحتفاظ والمسح (050)

الأرقام متسجلة كبيانات في `svc_retention_policy` (17 فئة) — تتعدّل من غير migration.
- الطلبات المغلقة: تشويه الحقول الشخصية بعد 24 شهر (الصف والمبالغ بيفضلوا).
- مرفقات الطلبات: مسح الملفات بعد 12 شهر. الإشعارات 3 شهور، طابور الإشعارات شهر، التدقيق 36 شهر.
- المستندات المرفوضة: 3 شهور. الشكاوى والنزاعات: 36 شهر.
- السجلات المالية (7 جداول): `keep` — ممنوع أي مسح.
- `svc_admin_retention_preview()` أعداد بس، و`svc_admin_retention_run(p_dry_run boolean default true)`
  بحد 500 صف لكل فئة.
- **السويتش `retention_enabled` في `svc_feature_flags` مقفول** — التنفيذ الفعلي بيرفض لحد ما المالك يفتحه.
  مفيش `pg_cron`؛ التشغيل يدوي من اللوحة.

## الاختبارات

كل السكربتات في `tests/` وبتشتغل بأمر واحد، وكلها جوه ترانزكشن و`rollback` (مفيش أي أثر على الداتا):

```
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_21.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_043_catalog_images.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_044_storage.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_045_media_validation.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_046_order_events.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_047_order_snapshot.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_048_job_completions.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_049_provider_doc_history.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_050_retention_policy.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_051_catalog_media_clear.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_052_arabic_search.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_053_admin_analytics.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_054_report_attachments.sql
psql "$DSN" -v ON_ERROR_STOP=1 -f tests/acceptance_055_chat_media.sql
```

`acceptance_21.sql` بيغطي 21.1 → 21.8: 68 PASS / 0 FAIL / 8 NOT TESTED (الـ8 كلها Auth وStorage،
محتاجة عميل GoTrue حقيقي مش SQL).

## قواعد ثابتة في المنطق

- العمولة **10%** على المبلغ **المحصّل فعليًا**؛ ولو العميل أكّد الإتمام من غير تسجيل مبلغ محصّل،
  بتتحسب على المبلغ المتفق عليه (موثّقة في 042 ووصف الدالة).
- العمولات القديمة بنسبة 7% بتفضل 7% (قرار المالك).
- مفيش عمولة على طلب ملغي أو غير محصّل، ومفيش عمولة بمجرد قبول عرض أو بدء شغل.
- كل عملية مالية idempotent: قيود unique على `svc_commissions(job_id/order_id)` و`svc_receipts(order_id)`
  و`svc_reviews(order_id)`.
- snapshot الطلب بيتجمّد وقت الإنشاء؛ تعديل الكتالوج بعد كده مبيغيّرش الطلبات القديمة.
- أي صف اختبار في الكتالوج لازم `is_test = true` من أول لحظة ويتشال بعد الاختبار.

## حاجات مقفولة بالسويتشات (مقصودة)

| السويتش | الحالة | السبب |
|---|---|---|
| `marketplace` | مقفول | السوق (Part 11) مستني قرار إطلاق وسياسة مالية منفصلة |
| `marketplace_payments` | مقفول | سياسة دفع السوق منفصلة |
| `push_notifications` | مقفول | محتاج Edge Function ومفاتيح |
| `sms` | مقفول | محتاج مزوّد وموافقة |
| `retention_enabled` | مقفول | التنفيذ الفعلي للاحتفاظ محتاج قرار المالك |

`hide_test_data` في `svc_settings` بيخفي الداتا التجريبية من كل الواجهات العامة والتحليلات لما يتفتح.
