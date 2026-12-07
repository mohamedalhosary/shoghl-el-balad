# 137 — إشعارات Push حقيقية · طريقة التركيب

## الفكرة في سطرين
الترايجر بيسجّل الحدث في جدول `svc_push_outbox` (صندوق صادر) وخلاص. الإرسال الفعلي لـ FCM
بيحصل في Edge Function اسمها `push-send`. لو الشبكة أو FCM وقعوا، العملية الأصلية
(نشر طلب / قبول عرض / قرار توثيق) **مابتتضربش**، والصف بيفضل في الصندوق ويتعاد إرساله.

## الملفات
| الملف | إيه ده | مين بينفذه |
|---|---|---|
| `137_push_notifications.sql` | الجدول + التسجيل + ٤ ترايجرز + `svc_push_due` + `svc_push_result` + بلوك تحقق | SQL Editor (زي باقي الملفات) |
| `137_push_send_edge_function.ts` | الدالة اللي بتبعت لـ FCM | نشر Edge Function |
| `137_README.md` | ده | — |

## ليه Database Webhook مش pg_net في الـSQL
- الـWebhook مابيحتاجش أي امتداد نضيفه ولا أي سر جوه القاعدة: السر في هيدر الـWebhook وفي secrets الدالة.
- `pg_net` نفسه هو اللي شغّال تحت Database Webhooks في Supabase، فلو الـWebhook شغّال يبقى `pg_net` موجود فعلًا.
- الملف بيسجّل في التقرير هل `pg_net` مثبّت/متاح على المشروع عشان تشوفه بعينك.
- لو حبيت تبعته من الـSQL مباشرة بعدين، الدالة `svc_push_due` جاهزة للنداء من أي مكان.

## خطوات التركيب (بالترتيب)
1. **نفّذ `137_push_notifications.sql`** في SQL Editor وابعتلي الجدول (لازم «النتيجة = PASS»).
2. **Firebase Console** → Project Settings → Service accounts → *Generate new private key*. هينزل ملف JSON.
3. **Secrets الدالة** (Project Settings → Edge Functions → Secrets):
   - `FCM_PROJECT_ID` = project_id اللي في الملف
   - `FCM_CLIENT_EMAIL` = client_email
   - `FCM_PRIVATE_KEY` = private_key (بالـ`\n` زي ما هي)
   - `PUSH_WEBHOOK_SECRET` = نص عشوائي طويل انت بتعمله
   > **ممنوع** أي واحد منهم يتكتب في الكود أو يتبعت في رسالة. لو اتبعت في شات، اعتبره محروق واعمله rotate.
4. **انشر الدالة:** `supabase functions deploy push-send --no-verify-jwt`
   (الـ`--no-verify-jwt` مقصود: الـWebhook مش بيبعت JWT، والتأمين بيحصل بالسر في الهيدر.)
5. **Database Webhook:** Dashboard → Database → Webhooks → *Create*:
   - Table: `svc_push_outbox` · Events: **Insert** · Type: Supabase Edge Function · Function: `push-send`
   - HTTP Headers: `x-push-secret: <نفس السر>`
6. **اختبار حقيقي:** من التطبيق، سجّل دخول مزوّد وجهازه (عشان يتحفظ توكن في `svc_device_tokens`)،
   وبعدين انشر طلب مطابق له من حساب عميل. المفروض الإشعار يوصل في ثواني.
   - لو ماجاش: `select * from svc_push_outbox order by created_at desc limit 5;`
     العمود `last_error` بيقول السبب بالحرف.

## السلوك اللي متعمول بالظبط
- **داتا تجريبية (`is_test`) عمرها ما تتبعت** لموبايل حقيقي؛ بتتعلّم `skipped`. ده تطبيق لقاعدة «مفيش داتا وهمية في مسارات الإنتاج».
- **توكن ميت** (UNREGISTERED/404) بيتشال من `svc_device_tokens` أوتوماتيك.
- **فشل إرسال:** المحاولة بتتسجل، والانتظار بيزيد (١ دقيقة، ٢، ٤، ٨، ١٦) لحد ٥ محاولات، وبعدها الحالة `failed` وبتبان في الجدول للمراجعة.
- **مفيش تكرار:** كل حدث له `dedupe_key` فريد (زي `target:<id>`)، فإعادة تشغيل نفس الترايجر مابتولدش إشعار تاني.

## اللي لسه ناقص (وقلته صراحةً)
- **مفيش تنظيف دوري للصندوق** — الصفوف بتتراكم. مقترح: حذف الصفوف `sent` الأقدم من ٣٠ يوم بمهمة مجدولة.
- **الدالة ماتشغّلتش ولا مرة** (مش عندي وصول لـSupabase ولا مفاتيح FCM). الكود مكتوب على أساس FCM HTTP v1، لكن أول تشغيل حقيقي هو اللي يثبت.
