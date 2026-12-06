/// وضع التطبيق: تطبيق العميل وتطبيق المزوّد بيتنوا من نفس الكود،
/// وكل واحد بيتبني بـ--dart-define=APP_MODE=provider أو client.
class AppMode {
  static const String raw = String.fromEnvironment('APP_MODE', defaultValue: 'client');

  static bool get isProvider => raw == 'provider';

  static String get title => isProvider ? 'شغل البلد — مزوّد' : 'شغل البلد';

  /// نص الإصدار اللي يظهر في شاشة الحساب.
  static const String version = '0.13.0';
}
