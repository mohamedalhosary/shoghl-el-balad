// مدخل خاص بالصور فقط: بيعرض شاشة المحادثة ببيانات تجريبية على مقاس موبايل.
// مش بيتحط في التطبيق — بيتستخدم بـ flutter build web -t test/shot_main.dart
import 'package:flutter/material.dart';
import 'package:shoghl_el_balad/data/api.dart';
import 'package:shoghl_el_balad/screens/chat.dart';
import 'package:shoghl_el_balad/theme.dart';

class ShotApi extends MockApi {
  @override
  Future<Map<String, dynamic>> orderDetail(String orderId) async => {
        'order': {'id': orderId, 'code': 'SHB-B2E66', 'status': 'agreed'},
        'messages': [
          {'id': 'm1', 'sender_id': 'other', 'role': 'provider', 'body': 'السلام عليكم، أنا صالح كهرباء. أقدر أكون عندك ٦ ونص.', 'created_at': '2026-12-06T16:02:00Z'},
          {'id': 'm2', 'sender_id': 'me', 'role': 'resident', 'body': 'تمام، البيت على ناصية شارع الجامع. الاستلام ١٢٠٠ جنيه؟', 'created_at': '2026-12-06T16:04:00Z'},
          {'id': 'm3', 'sender_id': 'other', 'role': 'provider', 'body': '١٢٠٠ مناسب، وهجيب معايا المفاتيح واللمبة.', 'created_at': '2026-12-06T16:06:00Z'},
        ],
      };
}

void main() {
  api = ShotApi();
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
    home: Scaffold(
      backgroundColor: const Color(0xFFEDEFE8),
      body: Align(
        alignment: Alignment.bottomCenter,
        child: ChatSheet(orderId: 'o1', title: 'محادثة الطلب SHB-B2E66'),
      ),
    ),
  ));
}
