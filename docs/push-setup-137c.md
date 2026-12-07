# 137c — إشعارات Push · دليل التركيب (بعد فشل 137 و137b)

## اللي كان غلط في 137b
كنت بعيد بناء `svc_admin_push_outbox` وهي بتقرا أعمدة الجدول الجديد **قبل** ما الجدول يتعمل
⇒ `42703 column b.kind does not exist`. الترتيب في 137c بقى:
مسح القديم ⇒ إنشاء الجدول ⇒ الترايجرز والدوال ⇒ وبعد كده أي حاجة بتقرا من الجدول.

## اللي كان غلط في 137
المشروع كان فيه `svc_push_outbox` قديم بـ١١ عمود. `create table if not exists` مابيغيّرش جدول موجود،
فالفهرس على `next_attempt_at` وقع لأن العمود مش موجود. ومعاه كان فيه `svc_push_enqueue` قديمة
و`trigger svc_notifications_push` و`svc_admin_push_outbox` بتقرا من الجدول القديم.

## 137b بيعمل إيه بالترتيب
1. يشيل ترايجر `svc_notifications_push` من أي جدول شايله.
2. يحفظ توقيع `svc_admin_push_outbox`، يشيلها، ويرجّعها **بنفس الاسم ونفس التوقيع** وهي بتقرا من الجدول الجديد (لو كانت بترجع `jsonb`؛ لو نوع الإرجاع مختلف بتتشال وبتتقال في التقرير).
3. يشيل كل نسخ `svc_push_enqueue` القديمة.
4. **يتأكد إن الجدول القديم فاضي** (لو فيه صف واحد بيوقف ويرمي رسالة — مابيمسحش داتا).
5. يمسح الجدول ويعمله من الأول بالأعمدة الصح.
6. يعيد بناء الترايجرز والدوال، ويضيف `svc_admin_push_list` للوحة.

## إزاي الإرسال بيبدأ (`pg_net` بقى مثبّت 0.20.4)
الترايجر بيسجّل في `svc_push_outbox` بس. اللي بيصحّي الدالة (Edge Function) واحدة من تلات طرق،
مرتبة من الأسهل للأضمن:

**أ) Database Webhook من اللوحة (الطريقة الأساسية دلوقتي)** — Database → Webhooks → Create:
Table `svc_push_outbox` · Event **Insert** · Type *Supabase Edge Function* · Function `push-send`
· Header: `x-push-secret: <السر>`.
> `pg_net` بقى مثبّت، فالـWebhook متاح فعلًا. و137c بيعمل كمان `svc_push_kick_http(url, secret)` — تقدر تناديها من أي دالة/ترايجر لو حبيت تبعته من SQL مباشرة.
> **ليه مابربطهاش بترايجر أوتوماتيك:** عشان السر مايتخزنش في القاعدة. لو حبيت ده، السر بيتحط في `vault` ونتفق عليه الأول.

**ب) Cron من Supabase** (لو متاح على الباقة) — نفس النداء كل دقيقة على URL الدالة.

**ج) مؤقّت خارجي — الأضمن ومش محتاج أي امتداد:**
أي خدمة cron مجانية (cron-job.org · GitHub Actions schedule · أي سيرفر) تعمل كل دقيقة:
```
POST https://<project-ref>.supabase.co/functions/v1/push-send
Content-Type: application/json
x-push-secret: <السر>
{"mode":"drain"}
```
الدالة بترجع `{processed: n}`. التأخير الأقصى دقيقة، وده كويس لأن المزوّد عنده ٢٤ ساعة يبعت عرضه.
> لو `pg_net` اتحط بعدين، 137b هيعمل أوتوماتيك دالة `svc_push_kick_http(url, secret)` تقدر تناديها من SQL مباشرة.

## Secrets الدالة (ولا واحد منهم في الكود ولا في أي رسالة)
`FCM_PROJECT_ID` · `FCM_CLIENT_EMAIL` · `FCM_PRIVATE_KEY` · `PUSH_WEBHOOK_SECRET`
كلهم من Firebase Console → Service accounts → Generate new private key (أول تلاتة)، والرابع انت اللي بتعمله.
لو أي واحد منهم اتبعت في شات، اعتبره محروق واعمله rotate.

## النشر
```
supabase functions deploy push-send --no-verify-jwt
```
`--no-verify-jwt` مقصود: الـcron/الـwebhook مش بيبعتوا JWT، والتأمين بالسر في الهيدر.

## التحقق إنه شغّال فعلًا
1. نفّذ `137b_push_notifications_fix.sql` ⇒ لازم «النتيجة = PASS» وسطر `٧ب) pg_net`.
2. جهاز مزوّد يسجّل توكن (`svc_device_tokens`).
3. انشر طلب مطابق ⇒ `select * from svc_push_outbox order by created_at desc limit 3;` لازم يظهر صف `pending`، وبعد أقل من دقيقة يبقى `sent`.
4. لو `failed`: العمود `last_error` فيه رد Google بالحرف.

## سلوك متعمول
- داتا تجريبية (`is_test`) عمرها ما تتبعت لموبايل حقيقي ⇒ `skipped`.
- توكن ميت (UNREGISTERED/404) بيتشال من `svc_device_tokens`.
- فشل إرسال: ٥ محاولات بانتظار متزايد (١، ٢، ٤، ٨، ١٦ دقيقة) وبعدها `failed`.
- مفيش تكرار: `dedupe_key` فريد لكل حدث.

## لسه ناقص (بصراحة)
- **مفيش تنظيف دوري للصندوق** — الصفوف `sent` بتتراكم. مقترح لاحق: حذف الأقدم من ٣٠ يوم.
- **الدالة ماتشغّلتش ولا مرة** — الكود على FCM HTTP v1 من غير مكتبات خارجية، وأول تشغيل حقيقي هو اللي يثبت.
