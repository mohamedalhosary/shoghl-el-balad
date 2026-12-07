import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

/// عميل الويب بتاع جوجل (نفس العميل اللي Supabase متظبط عليه).
const googleWebClientId =
    '717456493541-5mk7m0dp7e62n9rc67dp52ohpapmcsrn.apps.googleusercontent.com';

bool _ready = false;

/// نتيجة محاولة جوجل: توكن، أو إلغاء من المستخدم، أو فشل برسالة عربية.
class GoogleAuthResult {
  final String? idToken;
  final String? accessToken;
  final bool canceled;
  final String? error;
  const GoogleAuthResult({this.idToken, this.accessToken, this.canceled = false, this.error});
}

/// شيت اختيار الحساب الأصلي بتاع أندرويد (Credential Manager) — من غير متصفح.
/// بيرجّع توكن، أو إلغاء، أو سبب فشل واضح (عشان الشاشة تعرضه للمستخدم).
Future<GoogleAuthResult> googleSignIn() async {
  if (kIsWeb) return const GoogleAuthResult(error: 'الدخول بجوجل شغّال على الموبايل بس دلوقتي.');
  final gsi = GoogleSignIn.instance;
  try {
    if (!_ready) {
      await gsi.initialize(serverClientId: googleWebClientId);
      _ready = true;
    }
    final account = await gsi.authenticate();
    final auth = account.authentication;
    if (auth.idToken == null || auth.idToken!.isEmpty) {
      return const GoogleAuthResult(
          error: 'جوجل رجّع حساب من غير توكن. إعداد جوجل ناقص (serverClientId/الحزمة/SHA-1) — كلمنا.');
    }
    return GoogleAuthResult(idToken: auth.idToken);
  } on GoogleSignInException catch (e) {
    if (e.code == GoogleSignInExceptionCode.canceled) {
      return const GoogleAuthResult(canceled: true);
    }
    return GoogleAuthResult(error: 'جوجل رفض الدخول. اتأكد إن الحساب متسجل على الجهاز، أو جرّب بحساب تاني.');
  } catch (e) {
    return GoogleAuthResult(error: 'مش قادرين نوصل لجوجل. اتأكد من النت وجرّب تاني.');
  }
}

/// مابنهيّئش جوجل هنا عن قصد: تهيئة Credential Manager على أندرويد ممكن تفتح
/// شيت اختيار الحساب من غير ما المستخدم يطلب. بنعمل signOut بس لو المستخدم
/// دخل بجوجل فعلًا في الجلسة دي (يعني googleIdToken اتنادى ونجح).
Future<void> googleSignOutQuietly() async {
  if (kIsWeb || !_ready) return;
  try {
    await GoogleSignIn.instance.signOut();
  } catch (_) {}
}
