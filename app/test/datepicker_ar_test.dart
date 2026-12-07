import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// إثبات بصري إن منتقي التاريخ بيظهر عربي بالكامل تحت ar_EG،
/// وإن ولا نص فارسي/أوردو/أويغوري بيوصل للشجرة.
Future<void> _loadFonts() async {
  final arabic = FontLoader('Roboto');
  for (final f in [
    'test/fonts/NotoSansArabic-Regular.ttf',
    'test/fonts/NotoSansArabic-SemiBold.ttf',
    'test/fonts/NotoSansArabic-Bold.ttf',
  ]) {
    final file = File(f);
    if (file.existsSync()) {
      final bytes = await file.readAsBytes();
      arabic.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
  }
  await arabic.load();

  final icons = FontLoader('MaterialIcons');
  final iconFile = File('test/fonts/MaterialIcons-Regular.otf');
  if (iconFile.existsSync()) {
    final bytes = await iconFile.readAsBytes();
    icons.addFont(Future.value(ByteData.view(bytes.buffer)));
    await icons.load();
  }
}

void main() {
  testWidgets('منتقي التاريخ بالعربي تحت ar_EG', (tester) async {
    await _loadFonts();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar', 'EG'),
        supportedLocales: const [Locale('ar', 'EG')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDatePicker(
                  context: context,
                  initialDate: DateTime(2026, 12, 7),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2030),
                ),
                child: const Text('افتح'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('افتح'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    final texts = <String>[];
    for (final w in tester.widgetList<Text>(find.byType(Text))) {
      final s = (w.data ?? w.textSpan?.toPlainText() ?? '').trim();
      if (s.isNotEmpty) texts.add(s);
    }
    // ignore: avoid_print
    print('VISIBLE_TEXTS >>> ${texts.join(" | ")}');

    const forbidden = ['قالب نامعتبر', 'خارج از محدوده', 'غلط فارمیٹ', 'انتخاب زمان', 'بۈگۈن'];
    final hits = <String>[];
    for (final t in texts) {
      for (final f in forbidden) {
        if (t.contains(f)) hits.add(f);
      }
      if (RegExp(r'[\u067E\u0686\u0698\u06AF\u06C7]').hasMatch(t)) hits.add('persian-letter:$t');
    }
    // ignore: avoid_print
    print('FORBIDDEN_HITS >>> ${hits.isEmpty ? "none" : hits.join(" | ")}');

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/datepicker_ar_360x800.png'),
    );

    expect(hits, isEmpty);
  });
}
