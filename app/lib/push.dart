import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';

import 'data/api.dart';
import 'screens/orders.dart';

/// مفتاح التنقل العام — الإشعار لما يتفتح لازم يوصل لشاشة معيّنة من غير ما نكون
/// جوّه شجرة الشاشات (التطبيق ممكن يكون مقفول أو في الخلفية).
final GlobalKey<NavigatorState> pushNavigatorKey = GlobalKey<NavigatorState>();

/// يفتح الشاشة اللي الإشعار بيتكلم عنها. البيانات بتيجي من الـEdge Function
/// (order_id / kind)، ولو مفيش حاجة مفهومة بنسيب المستخدم في مكانه.
void handlePushTap(Map<String, dynamic> data) {
  final nav = pushNavigatorKey.currentState;
  if (nav == null) return;
  final orderId = (data['order_id'] ?? data['orderId'] ?? '').toString();
  final code = (data['order_code'] ?? data['code'] ?? '').toString();
  if (orderId.isEmpty) return;
  nav.push(MaterialPageRoute(
    builder: (_) => OrderDetailScreen(orderId: orderId, orderCode: code.isEmpty ? null : code),
  ));
}

/// بيسجّل مستمعي فتح الإشعارات: واحد والتطبيق شغّال، وواحد والتطبيق كان مقفول
/// (getInitialMessage بترجّع الإشعار اللي فتح التطبيق).
Future<void> wirePushTaps() async {
  if (kIsWeb) return;
  try {
    FirebaseMessaging.onMessageOpenedApp.listen((m) {
      handlePushTap(m.data);
    });
    final first = await FirebaseMessaging.instance.getInitialMessage();
    if (first != null) {
      // بنستنى أول فريم عشان الـnavigator يبقى جاهز.
      WidgetsBinding.instance.addPostFrameCallback((_) => handlePushTap(first.data));
    }
  } catch (e) {
    debugPrint('PUSH_TAP_WIRE_ERROR $e');
  }
}

/// طلب إذن الإشعارات في سياق مفهوم (لما المستخدم يفتح طلباته أو يبعت طلب)،
/// مش عند أول فتح للتطبيق. لو رفض، التطبيق بيفضل شغال عادي وبنحترم رفضه.
Future<void> maybeAskPushPermission() async {
  if (kIsWeb) return;
  try {
    final messaging = FirebaseMessaging.instance;
    final s = await messaging.getNotificationSettings();
    if (s.authorizationStatus != AuthorizationStatus.notDetermined) return;
    final r = await messaging.requestPermission(alert: true, badge: true, sound: true);
    debugPrint('PUSH_PERMISSION ${r.authorizationStatus}');
    if (r.authorizationStatus == AuthorizationStatus.authorized) {
      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty && api.isSignedIn) {
        await api.registerPushToken(token, 'android');
      }
    }
  } catch (e) {
    debugPrint('PUSH_PERMISSION_ERROR $e');
  }
}

/// الخروج: بنمسح توكن الجهاز من السيرفر ومن فايربيز قبل ما نقفل الجلسة،
/// عشان الإشعارات ماتوصلش لجهاز حد تاني دخل عليه.
Future<void> signOutWithPushCleanup() async {
  try {
    if (!kIsWeb) {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) await api.removePushToken(token);
      await FirebaseMessaging.instance.deleteToken();
    }
  } catch (e) {
    debugPrint('PUSH_SIGNOUT_ERROR $e');
  }
  await api.signOut();
}
