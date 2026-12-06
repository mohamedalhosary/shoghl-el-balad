import 'package:flutter/foundation.dart';

/// التطبيق واحد فيه تجربتين: تجربة العميل وتجربة المزوّد.
/// الدور الحالي بيتحدد من حالة الحساب، والمستخدم يقدر يبدّل بينهم لو عنده ملف مزوّد.
class RoleState {
  static const String client = 'client';
  static const String provider = 'provider';

  /// الدور الحالي — الشاشات بتسمع عليه وبتبني نفسها حسبه.
  static final ValueNotifier<String> role = ValueNotifier<String>(client);

  /// الدور اللي المستخدم اختاره قبل ما يدخل (نيّة مش حساب).
  static String intent = client;

  /// هل الحساب ده عنده ملف مزوّد؟ (يعني يملك الدورين)
  static bool hasProviderProfile = false;

  static bool get isProvider => role.value == provider;

  /// بتتنده بعد جلب بيانات الحساب من السيرفر.
  static void applyFromMe(Map<String, dynamic> me) {
    final prof = (me['profile'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    hasProviderProfile = me['provider'] != null;
    final r = prof['role']?.toString();
    role.value = (r == provider && hasProviderProfile) ? provider : client;
  }

  /// التبديل مسموح للمزوّد بس؛ العميل العادي لازم يفتح ملف مزوّد الأول.
  static bool switchTo(String next) {
    if (next == provider && !hasProviderProfile) return false;
    role.value = next;
    return true;
  }
}
