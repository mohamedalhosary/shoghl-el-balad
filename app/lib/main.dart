import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'data/api.dart';
import 'theme.dart';
import 'screens/auth.dart';
import 'screens/home.dart';
import 'screens/provider.dart';
import 'screens/role_select.dart';
import 'screens/pages.dart';
import 'screens/phone_gate.dart';
import 'role.dart';
import 'app_mode.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.hasBackend) {
    await Supabase.initialize(url: AppConfig.supabaseUrl, anonKey: AppConfig.supabaseKey);
    api = SupabaseApi();
  } else {
    api = MockApi();
  }
  await _initPush();
  runApp(const ShoghlApp());
}

/// تهيئة الإشعارات (FCM). لو Firebase مش مضبوط على المنصة، التطبيق يشتغل عادي.
Future<void> _initPush() async {
  if (kIsWeb) return;
  try {
    await Firebase.initializeApp();
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    await messaging.subscribeToTopic('all');
    final token = await messaging.getToken();
    if (token != null && api.isSignedIn) {
      await api.registerPushToken(token, 'android');
    }
    messaging.onTokenRefresh.listen((t) async {
      if (api.isSignedIn) await api.registerPushToken(t, 'android');
    });
  } catch (_) {
    // مفيش Firebase على المنصة دي — مش مشكلة
  }
}

class ShoghlApp extends StatelessWidget {
  const ShoghlApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppMode.title,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const RootGate(),
    );
  }
}

/// بوابة الدخول: بتتحقق من الجلسة، وبتحمّل بيانات الحساب، وبعدها تفتح التجربة حسب الدور.
class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  bool _loading = true;
  bool _askRole = false;
  bool _onboarded = false;
  bool _needPhone = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    if (!api.isSignedIn) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final me = await api.me();
      RoleState.applyFromMe(me);
      // لو الحساب عنده الدورين، نسأله يبدأ بأنهي تجربة.
      _askRole = RoleState.hasProviderProfile;
      // حساب جوجل جديد: مفيش رقم موبايل — نطلبه مرة واحدة.
      _needPhone = (me['phone'] ?? '').toString().trim().isEmpty;
    } catch (_) {
      _needPhone = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!api.isSignedIn) {
      if (!_onboarded) {
        return OnboardingScreen(onDone: () => setState(() => _onboarded = true));
      }
      return const AuthScreen();
    }
    if (_needPhone) {
      return PhoneGateScreen(onDone: () => setState(() => _needPhone = false));
    }
    return ValueListenableBuilder<String>(
      valueListenable: RoleState.role,
      builder: (context, role, _) {
        if (_askRole) {
          return RoleSelectScreen(
            onPicked: () => setState(() => _askRole = false),
          );
        }
        return role == RoleState.provider ? const ProviderHomeScreen() : const HomeScreen();
      },
    );
  }
}
