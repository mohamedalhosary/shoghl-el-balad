import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shoghl_el_balad/main.dart';

/// إقلاع كامل: بنعمل pump للتطبيق نفسه (ShoghlApp) وبنعدّي أول كام frame.
/// ده بيمسك أي استثناء في Dart عند الإقلاع: provider ناقص، ثيم غلط، config فاضي، null.
/// مش بديل عن تشغيل على جهاز — لكنه بيقفل أكبر جزء من خطر «بيكراش عند الفتح».
///
/// تشغيل بدون باك اند (مسار AppConfig.hasBackend == false):
///   flutter test test/boot_smoke_test.dart \
///     --dart-define=SUPABASE_URL= --dart-define=SUPABASE_ANON_KEY=
void main() {
  setUpAll(() {
    // الاختبار مفيهوش نت: من غير كده google_fonts بيحاول ينزّل الخط ويرمي استثناء،
    // والاستثناء ده بتاع بيئة الاختبار مش التطبيق. بنوقفه فيقع على الخط الافتراضي.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('التطبيق بيفتح ويعدّي أول frame من غير استثناء', (tester) async {
    final errors = <Object>[];

    await tester.runAsync(() async {
      await tester.pumpWidget(const ShoghlApp());
      // شاشة البداية بتعمل دورات async (قراءة التخزين، الجلسة). بنسيبها تتنفس.
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        await tester.pump(const Duration(milliseconds: 120));
      }
    });

    final ex = tester.takeException();
    if (ex != null) errors.add(ex);

    // لازم يكون فيه widget tree مبني فعلًا، مش شاشة فاضية
    expect(find.byType(MaterialApp), findsOneWidget,
        reason: 'الشجرة مبنية وفيها MaterialApp');
    expect(errors, isEmpty, reason: 'مفيش استثناء عند الإقلاع');
  });
}
