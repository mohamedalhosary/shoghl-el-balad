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

Future<void> _loadArabicFont() async {
  final f = File('test/fonts/NotoSansArabic-Regular.ttf');
  if (!f.existsSync()) return;
  final bytes = await f.readAsBytes();
  final loader = FontLoader('NotoArabic')
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  testWidgets('صورة شاشة المحادثة على مقاس موبايل ٣٦٠×٨٠٠', (tester) async {
    await _loadArabicFont();

    tester.view.physicalSize = const Size(360 * 2, 800 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    api = ChatDemoApi();
    // نخلي كل رسايل الحساب التاني مش "بتاعتي" عشان تبان على اليمين.

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'NotoArabic'),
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
