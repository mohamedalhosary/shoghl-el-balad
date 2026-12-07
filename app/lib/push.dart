import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';

import 'app_version.dart';
import 'data/api.dart';
import 'screens/orders.dart';

/// مفتاح التنقل العام — الإشعار لما يتفتح لازم يوصل لشاشة معيّنة من غير ما نكون
/// جوّه شجرة الشاشات (التطبيق ممكن يكون مقفول أو في الخلفية).
final GlobalKey<NavigatorState> pushNavigatorKey = GlobalKey<NavigatorState>();

/// مفتاح الـScaffoldMessenger العام — بنستخدمه نعرض الإشعار والتطبيق مفتوح،
/// لأن أندرويد مش بيعرض إشعار النظام والتطبيق في المقدمة.
final GlobalKey<ScaffoldMessengerState> pushScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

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


/// قناة الإشعارات على أندرويد 8+ — لازم تتنشئ قبل أي إشعار،
/// والاسم لازم يطابق الـmeta-data
/// com.google.firebase.messaging.default_notification_channel_id في المانيفست.
const String pushChannelId = 'shoghl_notifications';
const String pushChannelName = 'إشعارات شغل البلد';
const String pushChannelDesc = 'تحديثات الطلبات والعروض والرسايل وأخبار البلد';

Future<void> ensureNotificationChannel() async {
  if (kIsWeb) return;
  try {
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ));
    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(const AndroidNotificationChannel(
      pushChannelId,
      pushChannelName,
      description: pushChannelDesc,
      importance: Importance.high,
    ));
    debugPrint('PUSH_CHANNEL_OK $pushChannelId');
  } catch (e) {
    debugPrint('PUSH_CHANNEL_ERROR $e');
  }
}

/// حالة الإشعارات على الجهاز — بتتعرض في «الإعدادات» عشان أي فشل يبقى ظاهر
/// بالنص بدل ما يفضل صامت. أول ١٠ حروف من التوكن بس، مش التوكن كامل.
Future<Map<String, String>> pushDiagnostics() async {
  var permission = 'مش معروف';
  var token = 'مفيش';
  final errs = <String>[];
  // الإذن والتوكن بيتقاسوا في بلوكين منفصلين — عشان سطر «الإذن» ما يقولش
  // «خطأ» لما الفشل أصلًا في التوكن، والعكس.
  try {
    final s = await FirebaseMessaging.instance.getNotificationSettings();
    permission = switch (s.authorizationStatus) {
      AuthorizationStatus.authorized => 'مقبول',
      AuthorizationStatus.denied => 'مرفوض',
      AuthorizationStatus.provisional => 'مقبول مؤقتًا',
      AuthorizationStatus.notDetermined => 'لسه ما اتسألش',
    };
  } catch (e) {
    permission = 'خطأ';
    debugPrint('PUSH_DIAG_PERMISSION_ERROR $e');
    errs.add('الإذن: النظام ماردّش — جرّب تقفل الإشعارات وتفتحها من إعدادات الجهاز.');
  }
  try {
    final t = await FirebaseMessaging.instance.getToken();
    if (t == null || t.isEmpty) {
      token = 'مفيش';
      errs.add('التوكن: مفيش توكن راجع من فايربيز.');
    } else {
      token = '${t.substring(0, 10)}…';
    }
  } catch (e) {
    token = 'خطأ';
    debugPrint('PUSH_DIAG_TOKEN_ERROR $e');
    errs.add('التوكن: فشل التسجيل في خدمة الإشعارات — جرّب تاني بعد شوية.');
  }
  final last = SupabaseApi.lastPushTokenError ?? '';
  if (last.isNotEmpty) {
    debugPrint('PUSH_DIAG_SERVER_ERROR $last');
    errs.add('آخر محاولة تسجيل على السيرفر فشلت — جرّب تاني بعد شوية.');
  }
  return {
    'permission': permission,
    'token': token,
    'error': errs.join('\n'),
    'version': kAppVersion,
  };
}

/// بيسجّل مستمعي فتح الإشعارات: واحد والتطبيق شغّال، وواحد والتطبيق كان مقفول
/// (getInitialMessage بترجّع الإشعار اللي فتح التطبيق).
Future<void> wirePushTaps() async {
  if (kIsWeb) return;
  try {
    FirebaseMessaging.onMessageOpenedApp.listen((m) {
      handlePushTap(m.data);
    });
    // والتطبيق مفتوح: أندرويد مش بيعرض إشعار النظام، فبنعرض بانر جوه التطبيق.
    FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      final title = (n?.title ?? m.data['title'] ?? 'شغل البلد').toString();
      final body = (n?.body ?? m.data['body'] ?? '').toString();
      showInAppPushBanner(title, body, m.data);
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
    // قبل كده كنا بنرجع هنا لو الإذن مش notDetermined، فالمستخدم اللي رفض
    // مرة كان بيقفل عليه الباب خلاص. دلوقتي بنحاول دايمًا إلا لو الإذن ممنوح:
    // أندرويد نفسه هو اللي بيحدد إذا كان يسمح بسؤال تاني ولا لأ.
    if (s.authorizationStatus == AuthorizationStatus.authorized ||
        s.authorizationStatus == AuthorizationStatus.provisional) return;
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


/// بانر بسيط للإشعار اللي بييجي والتطبيق مفتوح.
void showInAppPushBanner(String title, String body, Map<String, dynamic> data) {
  final messenger = pushScaffoldMessengerKey.currentState;
  if (messenger == null) return;
  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 5),
      behavior: SnackBarBehavior.floating,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          if (body.isNotEmpty) Text(body, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
      action: SnackBarAction(
        label: 'افتح',
        onPressed: () => handlePushTap(data),
      ),
    ),
  );
}
