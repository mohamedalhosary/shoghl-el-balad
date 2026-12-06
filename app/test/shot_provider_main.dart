// مدخل خاص بالصور فقط: شاشة المزوّد ببيانات تجريبية على مقاس موبايل.
// مش بيتحط في التطبيق — بيتستخدم بـ flutter build web -t test/shot_provider_main.dart
import 'package:flutter/material.dart';
import 'package:shoghl_el_balad/data/api.dart';
import 'package:shoghl_el_balad/screens/provider.dart';
import 'package:shoghl_el_balad/theme.dart';

class ShotApi extends MockApi {
  @override
  String? get userName => 'صالح كهرباء';

  @override
  Future<String?> myProviderId() async => 'p1';

  @override
  Future<Map<String, dynamic>> me() async => {'unread_notifications': 3};

  @override
  Future<Map<String, dynamic>> providerDetail(String providerId) async => {
        'id': 'p1',
        'available': true,
        'travel_fee': 20,
        'headline': 'كهرباء منازل — فاقوس والقرى',
        'portfolio': [],
        'hours': [],
      };

  @override
  Future<List<Map<String, dynamic>>> providerOrders() async => [
        {
          'id': 'o1',
          'code': 'SHB-7K2M9',
          'service': 'كهرباء',
          'description': 'لمبة في المطبخ مش بتولّع',
          'status': 'sent',
          'scheduled_at': '2026-12-07T16:00:00Z',
        },
        {
          'id': 'o2',
          'code': 'SHB-4P8N1',
          'service': 'كهرباء',
          'description': 'تركيب سخان كهربائي',
          'status': 'quoted',
          'scheduled_at': '2026-12-08T10:00:00Z',
        },
      ];

  @override
  Future<List<Map<String, dynamic>>> myJobs() async => [
        {'id': 'j1', 'code': 'SHB-3T5R7', 'status': 'started', 'agreed_price': 350},
      ];

  @override
  Future<List<Map<String, dynamic>>> myCommissions() async => [
        {'id': 'c1', 'order_code': 'SHB-9W1Q2', 'amount': 350, 'commission_amount': 35, 'status': 'collected'},
        {'id': 'c2', 'order_code': 'SHB-6Z4L8', 'amount': 500, 'commission_amount': 50, 'status': 'pending'},
      ];

  @override
  Future<List<Map<String, dynamic>>> myPayouts() async => [
        {'id': 'p1', 'net': 315, 'status': 'paid'},
      ];
}

void main() {
  api = ShotApi();
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
    home: const ProviderHomeScreen(),
  ));
}
