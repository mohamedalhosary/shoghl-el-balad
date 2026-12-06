import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shoghl_el_balad/data/api.dart';
import 'package:shoghl_el_balad/screens/chat.dart';
import 'package:shoghl_el_balad/theme.dart';

/// نسخة من الـmock بترجّع محادثة حقيقية عشان الصورة تبان زي الشاشة الفعلية.
class ChatDemoApi extends MockApi {
  @override
  Future<Map<String, dynamic>> orderDetail(String orderId) async => {
        'order': {'id': orderId, 'code': 'SHB-B2E66', 'status': 'agreed'},
        'messages': [
          {
            'id': 'm1',
            'sender_id': 'other',
            'role': 'provider',
            'body': 'السلام عليكم، أنا صالح كهرباء. أقدر أكون عندك ٦ ونص.',
            'created_at': '2026-12-06T16:02:00Z',
          },
          {
            'id': 'm2',
            'sender_id': 'me',
            'role': 'resident',
            'body': 'تمام، البيت على ناصية شارع الجامع. الاستلام ١٢٠٠ جنيه؟',
            'created_at': '2026-12-06T16:04:00Z',
          },
          {
            'id': 'm3',
            'sender_id': 'other',
            'role': 'provider',
            'body': '١٢٠٠ مناسب، وهجيب معايا المفاتيح واللمبة.',
            'created_at': '2026-12-06T16:06:00Z',
          },
        ],
      };
}

Future<void> _loadFonts() async {
  // خط عربي بكل الأوزان اللي الشاشة بتستخدمها (عادي/عريض/نصف عريض)
  // الخط اللي التطبيق بيستخدمه فعلاً في الثيم هو Almarai (google_fonts)،
  // وفي الاختبار مفيش نت فبيقع على خط من غير عربي — فبنحمّل نفس ملف العربي
  // تحت الاسمين.
  final arabic = FontLoader('NotoArabic');
  final almarai = FontLoader('Almarai');
  for (final f in [
    'test/fonts/NotoSansArabic-Regular.ttf',
    'test/fonts/NotoSansArabic-SemiBold.ttf',
    'test/fonts/NotoSansArabic-Bold.ttf',
  ]) {
    final file = File(f);
    if (file.existsSync()) {
      final bytes = await file.readAsBytes();
      arabic.addFont(Future.value(ByteData.view(bytes.buffer)));
      almarai.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
  }
  await arabic.load();
  await almarai.load();

  // أيقونات Material — من غيرها الأيقونات بتطلع مربعات في الاختبار.
  final icons = FontLoader('MaterialIcons');
  final iconFile = File('test/fonts/MaterialIcons-Regular.otf');
  if (iconFile.existsSync()) {
    final bytes = await iconFile.readAsBytes();
    icons.addFont(Future.value(ByteData.view(bytes.buffer)));
    await icons.load();
  }
}

void main() {
  testWidgets('صورة شاشة المحادثة على مقاس موبايل ٣٦٠×٨٠٠', (tester) async {
    // تحميل الخط بيحتاج IO حقيقي — لازم بره الـfake async.
    await tester.runAsync(() => _loadFonts());

    tester.view.physicalSize = const Size(360 * 2, 800 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    api = ChatDemoApi();
    // نخلي كل رسايل الحساب التاني مش "بتاعتي" عشان تبان على اليمين.

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Almarai'),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Scaffold(
          backgroundColor: const Color(0xFFEDEFE8),
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ChatSheet(orderId: 'o1', title: 'محادثة الطلب SHB-B2E66'),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/chat_360x800.png'),
    );
  });
}
