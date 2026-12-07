/// رقم النسخة اللي الـAPK اتبنى بيها — الـworkflow بيحطه وقت البناء
/// عبر --dart-define=APP_VERSION=$VERSION (نفس قيمة app/pubspec.yaml).
/// أي بناء من غير الـdefine بيرجع 'dev'.
const String kAppVersion = String.fromEnvironment('APP_VERSION', defaultValue: 'dev');
