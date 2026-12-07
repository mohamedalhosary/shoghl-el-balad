/// بيانات التطبيق الثابتة: الاسم والإصدار.
/// التطبيق واحد فيه تجربتين (عميل ومزوّد)، ودور الحساب واحد وثابت —
/// مفيش تبديل ذاتي؛ تغيير الدور بيتم بطلب للإدارة.
class AppMode {
  static const String title = 'شغل البلد';

  /// نص الإصدار اللي يظهر في شاشة الحساب.
  /// شعار التطبيق — مكان واحد بس، بيتغيّر من هنا.
  static const String tagline = 'هنا تلاقي اللي يعمل الشغل، أو تلاقي شغل تعمله.';

  /// نسخة التطبيق اللي بتظهر في شاشة الدخول والحساب.
  /// بتتغيّر مع pubspec.yaml، أو من الـbuild بـ--dart-define=APP_VERSION=...
  /// مفيش رقم ثابت هنا عن قصد: المصدر الوحيد هو app/pubspec.yaml والـworkflows
  /// بيبعتوه --dart-define=APP_VERSION. لو مش جاي من البناء منعرضش رقم غلط.
  static const String version = String.fromEnvironment('APP_VERSION');

  /// نص الإصدار للعرض، أو null لو الرقم مش متاح.
  static String? get versionLabel => version.isEmpty ? null : 'نسخة $version';
}
