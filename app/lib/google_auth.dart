import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

/// عميل الويب بتاع جوجل (نفس العميل اللي Supabase متظبط عليه).
const googleWebClientId =
    '717456493541-5mk7m0dp7e62n9rc67dp52ohpapmcsrn.apps.googleusercontent.com';

bool _ready = false;

/// شيت اختيار الحساب الأصلي بتاع أندرويد (Credential Manager) — من غير متصفح.
/// بيرجّع ID token، أو null لو المستخدم قفل الشيت.
Future<String?> googleIdToken() async {
  if (kIsWeb) return null;
  final gsi = GoogleSignIn.instance;
  if (!_ready) {
    await gsi.initialize(serverClientId: googleWebClientId);
    _ready = true;
  }
  try {
    final account = await gsi.authenticate();
    return account.authentication.idToken;
  } on GoogleSignInException catch (e) {
    if (e.code == GoogleSignInExceptionCode.canceled) return null;
    rethrow;
  }
}

/// خروج من حساب جوجل على الجهاز (وقت تسجيل الخروج) — آمن لو مفيش حساب.
/// مابنهيّئش جوجل هنا عن قصد: تهيئة Credential Manager على أندرويد ممكن تفتح
/// شيت اختيار الحساب من غير ما المستخدم يطلب. بنعمل signOut بس لو المستخدم
/// دخل بجوجل فعلًا في الجلسة دي (يعني googleIdToken اتنادى ونجح).
Future<void> googleSignOutQuietly() async {
  if (kIsWeb || !_ready) return;
  try {
    await GoogleSignIn.instance.signOut();
  } catch (_) {}
}
