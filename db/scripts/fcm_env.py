# db/scripts/fcm_env.py — يبني ~/fcm.env و~/msg.json من مفتاح service account اللي على الجهاز.
# المفتاح نفسه مايدخلش الريبو؛ السكربت بيقرأه من ~/fcm-sa.json بس.
import json, os
p = os.path.expanduser
d = json.load(open(p('~/fcm-sa.json')))
pk = d['private_key'].replace('\n', '\\n')
with open(p('~/fcm.env'), 'w') as f:
    f.write('FCM_PROJECT_ID=' + d['project_id'] + '\n')
    f.write('FCM_CLIENT_EMAIL=' + d['client_email'] + '\n')
    f.write('FCM_PRIVATE_KEY="' + pk + '"\n')
json.dump({"message": {"topic": "all", "notification": {"title": "شغل البلد", "body": "إشعار اختبار من السيرفر"}}}, open(p('~/msg.json'), 'w'), ensure_ascii=False)
print('OK', len(pk))
