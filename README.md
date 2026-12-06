# شغل البلد — منصة الخدمات المحلية

تطبيق خدمات محلية لفاقوس وقرى الشرقية: العميل يطلب الخدمة، المزوّد يبعت عرض سعر،
وبعد الاتفاق فيه متابعة للشغلانة والتقييم والشكاوى، ولوحة إدارة كاملة للمنصة.

المشروع مستقل تمامًا عن أي مشروع تاني على نفس الحساب.

## أجزاء المشروع

| المجلد | إيه اللي جواه |
|---|---|
| `app/` | تطبيق Flutter (عميل + مزوّد) — أندرويد هو الهدف الرسمي، ونسخة الويب للمعاينة والمراجعة |
| `admin/` | لوحة الإدارة — موقع static بـ HTML/CSS/JS من غير build |
| `db/migrations/` | ملفات SQL الأساسية بالترتيب (الباك اند كامل + بيانات البداية) |
| `db/tests/` | سكربتات القبول ونتائجها |
| `core/` و`supabase/migrations/` | المراحل الأولى من السكيما (تاريخيًا) — المرجع النهائي هو `db/migrations/` |
| `.github/workflows/` | بناء الـAPK وإصدار Release لكل tag، ومعاينة الويب |

## الباك اند

- Supabase project ref: **`inunyrqprjwhgwzrvquw`**، السكيما: **`public`**، وكل الكائنات ببادئة `svc_`.
- البناء من الصفر اتأكد على نسخة فاضية وطابق الـlive: **79 جدول، 231 دالة، 72 سياسة، 34 trigger، 213 index**.
- ترتيب التنفيذ:

| # | الملف | المحتوى |
|---|---|---|
| 1 | `db/migrations/000_platform_bootstrap.sql` | محاكاة `auth` (الدوال والأدوار) لتشغيل السكيما بره Supabase |
| 2 | `db/migrations/000_baseline.sql` | الجداول والفهارس والدوال والسياسات — الجزء الأول |
| 3 | `db/migrations/000_baseline_part2.sql` | المنح (grants) وباقي كائنات الباك اند |
| 4 | `db/migrations/000_seed.sql` | بيانات البداية: الأماكن، التصنيفات والخدمات، الإعدادات، القوالب |
| 5 | `db/migrations/035_collection_record_message.sql` | رسالة تسجيل التحصيل |
| 6 | `db/migrations/039_provider_requires_phone.sql` | منع المزوّد من غير رقم موبايل |
| 7 | `db/migrations/040_commission_rate_10pct.sql` | نسبة العمولة 10% |
| 8 | `db/migrations/041_activate_categories.sql` | تفعيل الأقسام (إلغاء حالة «قريبًا») |
| 9 | `db/migrations/042_commission_on_agreed_when_uncollected.sql` | احتساب العمولة على السعر المتفق عليه لما التحصيل لسه ما اتسجلش |

> على مشروع Supabase الحقيقي السكيما مطبّقة بالفعل. الملفات دي لإعادة البناء من الصفر أو لمراجعة الكود.

**ملاحظة عن الأرقام الناقصة:** مفيش ملفات مستقلة للأرقام من `017` لـ`034` — دي تغييرات اتطبقت
مباشرة على المشروع وقت التطوير. الحالة النهائية الكاملة بتاعتها موجودة جوه `000_baseline.sql`
و`000_baseline_part2.sql`، فالبناء من الصفر بيدي نفس السكيما بالظبط (اتأكد: 79 جدول، 231 دالة،
72 سياسة، 34 trigger، 213 index — مطابق للـlive). اللي بعد الـbaseline بيتضاف كملفات مرقّمة
(`035`, `039`, `040`, `041`, ...) عشان يفضل فيه أثر لكل تغيير جديد.

- اختبارات القبول: `db/tests/acceptance_21.sql` ومعاها النتائج في `db/tests/acceptance_21_results.txt`
  (آخر تشغيل: **68 ناجح، 0 فاشل، 8 لم يُختبر** — اللي لم يُختبر بنود محتاجة خطوة يدوية أو مزوّد خارجي).

## التطبيق (Flutter)

```bash
cd app
flutter pub get
# نسخة متصلة بالباك اند الحقيقي
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://inunyrqprjwhgwzrvquw.supabase.co \
  --dart-define=SUPABASE_KEY=<publishable key> \
  --build-name=0.21.0 --build-number=21
# نسخة الويب (للمعاينة فقط) — لازم --no-web-resources-cdn
flutter build web --release --no-web-resources-cdn \
  --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...
```

- التطبيق بيقرا المفتاح من `--dart-define` وقت البناء، مفيش أي مفتاح مكتوب في الكود.
- نسخة الويب لازم تتبني بـ`--no-web-resources-cdn`، وإلا الصفحة تفضل على شاشة بيضا (محرك Flutter
  بيتحمّل من CDN وبيعلق).
- مجلد `app/android` بيتولّد في الـCI بـ`flutter create --platforms=android`، فمش محتاج تحطه في الريبو.

### الإصدارات (APK)

كل tag بالشكل `vX.Y.Z` بيشغّل `.github/workflows/release-apk.yml`، اللي:

1. بيقرا النسخة من `app/pubspec.yaml` ويفشل لو الـtag مش مطابق لها.
2. يبني APK release متصل بالباك اند الحقيقي.
3. يعمل **GitHub Release** بالـAPK وملف `sha256` مرفقين عليه.

صفحة الإصدارات: <https://github.com/mohamedalhosary/shoghl-el-balad/releases>

## لوحة الإدارة

موقع static بدون build — افتح `admin/index.html` من أي سيرفر (مثلًا `npx serve admin`)
أو ارفعه على أي استضافة static. تفاصيل التشغيل والصفحات في `admin/README.md`.

## الأسرار

- **مفيش أي سر في الريبو**: لا مفاتيح `service_role`، ولا كلمات سر، ولا توكنات، ولا سلاسل اتصال بقاعدة البيانات.
- المفتاح الوحيد الموجود في كود اللوحة والتطبيق هو **المفتاح العام (publishable)**، وده آمن للعرض.
- أي مفتاح إداري أو سر لازم يفضل في مكان آمن (متغيرات الـCI أو خزنة الأسرار)، مش في الملفات.

## ملاحظات

- كل الكتابة على البيانات بتحصل عبر دوال `svc_` (SECURITY DEFINER)، والجداول للقراءة بس حسب الـRLS.
- الزائر يقرا الكتالوج والمزوّدين المعتمدين فقط، من غير أي أرقام موبايل.
