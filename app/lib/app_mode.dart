/// بيانات التطبيق الثابتة: الاسم والإصدار.
/// التطبيق واحد فيه تجربتين (عميل ومزوّد)، والتبديل بينهم في RoleState.
class AppMode {
  static const String title = 'شغل البلد';

  /// نص الإصدار اللي يظهر في شاشة الحساب.
  /// شعار التطبيق — مكان واحد بس، بيتغيّر من هنا.
  static const String tagline = 'هنا تلاقي شغل... أو تلاقي اللي يعمله';

  /// نسخة التطبيق اللي بتظهر في شاشة الدخول والحساب.
  /// بتتغيّر مع pubspec.yaml، أو من الـbuild بـ--dart-define=APP_VERSION=...
  static const String version =
      String.fromEnvironment('APP_VERSION', defaultValue: '0.29.0');
}
