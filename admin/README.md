# لوحة إدارة «شغل البلد»

لوحة ويب مستقلة (مش شاشة جوه التطبيق) لإدارة منصة شغل البلد — سوق الخدمات المحلية لفاقوس والقرى اللي حواليها.

- عربي بالكامل، اتجاه RTL أصلي.
- هوية التطبيق: كحلي `#1B2440` وبرتقالي `#E2603A`، خط Cairo.
- متجاوبة مع الموبايل والتابلت.
- **من غير أي build step**: HTML + CSS + JavaScript خام. تفتح الملف مباشرة أو تنشر على أي استضافة ساكنة.

## المحتوى

| الصفحة | بتعمل إيه | مصدر البيانات |
|---|---|---|
| لوحة التحكم | مؤشرات المنصة: مستخدمين، مزوّدين، طلبات، إتمام، حجم تعاملات، عمولات، إيرادات محصّلة، نزاعات، أكثر المناطق نشاطًا | `svc_admin_dashboard` + `svc_admin_finance_summary` |
| المستخدمون | كل الحسابات، توثيق، حظر، وتعديل الأدوار والصلاحيات | `svc_admin_users` + `svc_admin_user_set` + `svc_admin_user_roles_set` + `svc_admin_roles_list` |
| مقدّمو الخدمات | اعتماد/رفض، نقاط انضباط، تقييمات | `svc_admin_providers` + `svc_admin_provider_review` + `svc_admin_points` |
| التوثيق | مراجعة مستندات المزوّدين: النوع والحالة وفتح الملف وقرار قبول/رفض بسبب | `svc_provider_docs` + `svc_admin_provider_review` |
| الأقسام والخدمات | شجرة أقسام رئيسية/فرعية، خدمات، أسئلة ديناميكية، ولكل خدمة: التوفير في المناطق (٦ حالات) والمستندات المطلوبة والتخصصات | `svc_admin_categories` + `svc_admin_category_save` + `svc_admin_service_save` + `svc_admin_field_save` / `_delete` + `svc_admin_service_areas` / `_set` + `svc_admin_service_requirements` / `_save` + `svc_admin_specializations` / `_save` |
| الأماكن | محافظات ← مراكز/مدن ← قرى وعزب، فتح/غلق التغطية | `svc_admin_places` + `svc_admin_place_save` |
| الطلبات والعروض | كل طلب بحالته وتفاصيله وعروضه | `svc_admin_orders` + `svc_order_detail` |
| الشغلانات | الاتفاقات المنفّذة والعمولات | `svc_admin_jobs` + `svc_job_detail` |
| المالية | ملخص مالي، عمولات، سندات تحصيل بمراجعة، تحويلات للمزوّدين، استردادات، نزاعات | `svc_admin_finance_summary` + `svc_admin_commissions` + `svc_admin_collections` / `_review` + `svc_admin_payouts` / `_create` / `_set` + `svc_admin_refunds` / `_decide` + `svc_admin_disputes` / `_resolve` |
| المجتمع المحلي | أخبار/إعلانات/فعاليات وفرص عمل ومراجعة قبل النشر | `svc_admin_local_posts` + `svc_admin_job_listings` + دوال الحفظ وتغيير الحالة |
| المراجعة والبلاغات | بلاغات المحتوى وقراراتها، النزاعات، تقييمات | `svc_admin_reports_list` + `svc_admin_report_resolve` + `svc_admin_review_moderate` |
| سجل التدقيق | كل إجراء إداري: الموظف والتاريخ والكيان ورقم السجل، وتفاصيل قبل/بعد لما تتوفر | `svc_admin_audit` |
| التقارير | ملخص مالي + تقارير حسب القسم/المزوّد/الشهر + تصدير CSV | `svc_admin_reports` + `svc_admin_finance_summary` + دوال القراءة |
| الإعدادات | العمولة، الحد الأدنى للطلب، مدة رد المزوّد، وضع الاختبار، الأدوار، سجل التدقيق | `svc_admin_settings_get` / `_set` + `svc_admin_commission_set` + `svc_admin_set_test_mode` + `svc_admin_audit` |

## التشغيل محليًا

اللوحة ملفات ساكنة، وأي سيرفر ساكن بيفي بالغرض:

```bash
cd shoghl-admin
python3 -m http.server 8080
# افتح http://localhost:8080
```

أو:

```bash
npx serve .
```

## النشر

المجلد جاهز للدفع زي ما هو: مفيش build ولا خطوة تجهيز. المسار اللي بينشر على `shoghl-admin.surge.sh` يدفع محتوى `shoghl-admin/` مباشرة.

### Surge

```bash
npm i -g surge
cd shoghl-admin
surge . shoghl-admin.surge.sh
```

### Netlify

```bash
npm i -g netlify-cli
netlify deploy --prod --dir .
```
أو اسحب مجلد المشروع على https://app.netlify.com/drop.

### Vercel

```bash
npm i -g vercel
vercel --prod
```

### GitHub Pages

ارفع المجلد على فرع `gh-pages` في الريبو، وفعّل Pages من إعدادات الريبو.

كل الاستضافات دي مجانية للمشروع بالحجم ده. حجم المجلد ٢٤٨ كيلوبايت.

### ملاحظة مهمة عن الروابط
اللوحة بتستخدم `location.hash` في التوجيه (`#/users`)، فمحتاجة أي rewrite fallback على الاستضافة لو حبيت روابط نضيفة. الفتح المباشر `https://shoghl-admin.surge.sh/#/finance` شغال على أي استضافة ساكنة من غير إعداد.

## الدخول والصلاحيات

- الدخول بحساب إدارة من Supabase Auth (بريد + كلمة مرور).
- الحساب لازم يكون موجود في جدول `svc_admins` — كل دوال `svc_admin_*` بتتحقق من كده.
- لإضافة مدير جديد:

```sql
insert into public.svc_admins(user_id, level) values ('<uuid>', 'super'); -- أو 'ops' أو 'finance'
update public.svc_profiles set role = 'admin' where user_id = '<uuid>';
```

## الإعداد

كل حاجة في ملف واحد: `assets/js/config.js`

- `SUPABASE_URL` و`SUPABASE_KEY` (المفتاح العام — الحماية الحقيقية في RLS).
- أسماء الجداول والدوال.
- خرائط الحالات وألوانها.

المفتاح المستخدم مفتاح عام (publishable)، فمفيش أي سر داخل الكود. ممنوع تحط مفتاح `service_role` في اللوحة.

## البنية

```
index.html
assets/
  css/app.css          نظام التصميم كامل (متغيّرات، مكوّنات، استجابة)
  js/
    app.js             الدخول، التنقل، التوجيه
    config.js          إعدادات الاتصال والعقد
    lib/api.js         HTTP + الجلسة + PostgREST + تصدير CSV
    lib/ui.js          عناصر، أيقونات، جداول، نوافذ، رسوم SVG
    lib/parts.js       بطاقات المؤشر والقوائم
    lib/refs.js        الأقسام والأماكن المشتركة
    lib/format.js      تنسيق الأرقام والتواريخ بالعربي
    lib/data.js        قراءة ردود jsonb
    pages/*.js         صفحة لكل قسم (١٤ صفحة)
```

## ملاحظات هندسية

- كل الكتابة عن طريق RPC (`SECURITY DEFINER`) — اللوحة ما بتكتبش في الجداول مباشرة، زي ما العقد بينص.
- مفيش أي مكتبة خارجية غير خط Cairo. الرسوم البيانية SVG مكتوبة بالإيد.
- الجلسة محفوظة في `localStorage` وبتتجدد تلقائيًا قبل الانتهاء.
- الأخطاء بتتعرض بالعربي، ورسالة الصلاحيات منفصلة عن أخطاء الشبكة.
- الجداول فيها حالات فاضية (empty state) وسكيلتون أثناء التحميل.
