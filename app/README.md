# شغل البلد — تطبيق الموبايل (Flutter)

## تشغيل محلي
```
cd app
flutter pub get
flutter run                      # بيشتغل على طبقة mock محلية (من غير سيرفر)
flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_KEY=sb_publishable_xxx
```

## بناء APK من GitHub (مجاني)
Workflow: `.github/workflows/flutter-apk.yml` — بيبني APK على كل push في `app/`، والملف بينزل في Artifacts.
لو عايز نسخة متوصلة بالمشروع: حط في Settings → Variables → Actions:
`SUPABASE_URL` = https://<project-ref>.supabase.co و `SUPABASE_KEY` = المفتاح العام (publishable).

## الشاشات
الدخول والتسجيل · اختيار المكان · الرئيسية (3 أقسام + قريبًا) · قائمة المزوّدين · ملف المزوّد · إنشاء طلب ·
العروض والتفاوض · الاتفاق · تأكيد الإتمام · الإيصال · طلباتي · حسابي.
