import 'package:flutter/foundation.dart';

/// التطبيق فيه تجربتين منفصلتين: تجربة العميل وتجربة المزوّد.
/// الدور بييجي من الحساب في القاعدة وبس. مفيش أي زرار تبديل في التطبيق.
/// الحساب الجديد بيبدأ عميل، والمسار الوحيد إنه يبقى مزوّد هو طلب تسجيل
/// بيراجعه فريق الإدارة، ولما يتوافق عليه بيتغيّر دوره في القاعدة.
class RoleState {
  static const String client = 'client';
  static const String provider = 'provider';

  /// الدور الحالي — الشاشات بتسمع عليه وبتبني نفسها حسبه.
  static final ValueNotifier<String> role = ValueNotifier<String>(client);

  /// نوع الشروط اللي المستخدم بيقراها قبل التسجيل (التسجيل دايماً عميل).
  static const String intent = client;

  /// هل الحساب ده عنده ملف مزوّد؟ (طلب مرفوع أو ملف معتمد)
  static bool hasProviderProfile = false;

  static bool get isProvider => role.value == provider;

  /// بتتنده بعد جلب بيانات الحساب من السيرفر. مصدر الدور هو `svc_profiles.role`.
  static void applyFromMe(Map<String, dynamic> me) {
    final prof = (me['profile'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    hasProviderProfile = me['provider'] != null;
    role.value = prof['role']?.toString() == provider ? provider : client;
  }
}
