# تشغيل السكيما على مشروع Supabase

1. افتح SQL Editor بتاع المشروع.
2. شغّل الملفات بترتيب: `core/001_schema_core.sql` ← `core/002_functions_core.sql` ← `core/003_admin_core.sql` ← `core/004_rls_core.sql` ← `core/005_seed_core.sql`.
3. `scripts/run_sql_in_dashboard.sh <file.sql> <MARKER> <out.js>` بيبني سكربت يتحقن في محرر Supabase
   (بيتعامل مع حوار RLS وحوار «Run query»، وبيبعت العربي UTF-8 صح، وبيتأكد من التنفيذ بـ marker).
4. `scripts/phase1_money_e2e_reference.py` اختبار شامل اتعمل على النسخة اللي فيها الفلوس — يترشّح للنواة بس.
