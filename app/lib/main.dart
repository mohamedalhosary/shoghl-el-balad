import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'dart:ui' show PlatformDispatcher;
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'push.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'data/api.dart';
import 'theme.dart';
import 'screens/auth.dart';
import 'screens/home.dart';
import 'screens/provider.dart';
import 'screens/role_pick.dart';
import 'screens/terms_flow.dart';
import 'screens/pages.dart';
import 'screens/phone_gate.dart';
import 'screens/splash.dart';
import 'screens/password_reset.dart';
import 'role.dart';
import 'app_mode.dart';
import 'ui/states.dart';
import 'secure_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.hasBackend) {
    // إعدادات جلسة صريحة: التوكن بيتجدد تلقائيًا والجلسة بتتحفظ على الجهاز،
    // فقفل التطبيق وفتحه تاني بيرجّع المستخدم داخل من غير تسجيل دخول جديد.
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseKey,
      authOptions: FlutterAuthClientOptions(
        autoRefreshToken: true,
        persistSession: true,
        authFlowType: AuthFlowType.pkce,
        localStorage: SecureLocalStorage(),
      ),
    );
    api = SupabaseApi();
  } else {
    api = MockApi();
  }
  runApp(const ShoghlApp());
  // الإشعارات بتبدأ بعد أول فريم — عشان أي تعطيل في Firebase مايقفلش فتح التطبيق.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _initPush();
    _initCrashlytics();
    wirePushTaps();
  });
}

/// تهيئة Firebase مرة واحدة (بيستخدمها المساعد والإشعارات).
Future<void>? _fbInit;
Future<void> ensureFirebase() {
  return _fbInit ??= Firebase.initializeApp().then((_) {}).catchError((e) {
    _fbInit = null;
    throw e;
  });
}

/// بيسجّل توكن الإشعارات الحالي في svc_device_tokens.
/// بينده بعد أي دخول ناجح وبعد تجديد الجلسة، مش مرة واحدة عند فتح التطبيق بس.
Future<void> syncPushToken() async {
  if (kIsWeb || !api.isSignedIn) return;
  const t = Duration(seconds: 10);
  try {
    await ensureFirebase().timeout(t);
    final messaging = FirebaseMessaging.instance;
    final token = await messaging.getToken().timeout(t);
    if (token == null || token.isEmpty) {
      debugPrint('PUSH_TOKEN_ERROR getToken رجع null');
      return;
    }
    await api.registerPushToken(token, 'android').timeout(t);
  } catch (e) {
    debugPrint('PUSH_TOKEN_ERROR $e');
    if (kDebugMode) rethrow;
  }
}

/// تهيئة Crashlytics: أي كراش أو خطأ غير متوقع يتسجل على Firebase.
/// لو Firebase مش مضبوط على المنصة، التطبيق يشتغل عادي وبنطبع الخطأ بس.
Future<void> _initCrashlytics() async {
  if (kIsWeb) return;
  const t = Duration(seconds: 8);
  try {
    await ensureFirebase().timeout(t);
    final crashlytics = FirebaseCrashlytics.instance;
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      crashlytics.recordFlutterFatalError(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      debugPrint('UNCAUGHT $error');
      crashlytics.recordError(error, stack, fatal: true);
      return true;
    };
    await crashlytics.setCrashlyticsCollectionEnabled(true).timeout(t);
    debugPrint('CRASHLYTICS_READY');
  } catch (e) {
    debugPrint('CRASHLYTICS_INIT_ERROR $e');
  }
}

/// هندلر الرسائل والتطبيق في الخلفية — لازم يكون top-level ومعلّم بـvm:entry-point.
@pragma('vm:entry-point')
Future<void> _pushBackgroundHandler(RemoteMessage m) async {
  debugPrint('PUSH_BG ${m.messageId}');
}

/// جاهزية الإشعارات بعد أي دخول: نطلب الإذن (مرة واحدة) ونسجّل التوكن.
/// النداء من هنا مش من شاشة معيّنة — قبل كده كان بيتنادى من «طلباتي» بس،
/// فالمستخدم اللي مابيفتحهاش عمره ما شاف طلب الإذن وعمره ما اتسجل توكنه.
Future<void> ensurePushReady() async {
  if (kIsWeb || !api.isSignedIn) return;
  const t = Duration(seconds: 10);
  try {
    await ensureFirebase().timeout(t);
    await ensureNotificationChannel();
    await maybeAskPushPermission();
    await syncPushToken();
  } catch (e) {
    debugPrint('PUSH_READY_ERROR $e');
  }
}

/// تهيئة الإشعارات (FCM). لو Firebase مش مضبوط على المنصة، التطبيق يشتغل عادي.
Future<void> _initPush() async {
  if (kIsWeb) return;
  const t = Duration(seconds: 8);
  try {
    await ensureFirebase().timeout(t);
    FirebaseMessaging.onBackgroundMessage(_pushBackgroundHandler);
    await ensureNotificationChannel();
    final messaging = FirebaseMessaging.instance;
    await messaging.subscribeToTopic('all').timeout(t);
    final token = await messaging.getToken().timeout(t);
    if (token != null && api.isSignedIn) {
      await api.registerPushToken(token, 'android').timeout(t);
    }
    messaging.onTokenRefresh.listen((tk) async {
      if (api.isSignedIn) await api.registerPushToken(tk, 'android');
    });
  } catch (e) {
    // مفيش Firebase أو مفيش نت — التطبيق بيفضل شغال عادي، بس بنسجّل الخطأ
    debugPrint('PUSH_INIT_ERROR $e');
  }
}

class ShoghlApp extends StatelessWidget {
  const ShoghlApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: pushNavigatorKey,
      scaffoldMessengerKey: pushScaffoldMessengerKey,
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
      home: const SplashGate(child: RootGate()),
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
  bool _onboarded = false;
  bool _needPlace = false;
  bool _needPhone = false;
  bool _needNewPassword = false;
  // الدور اللي المستخدم اختاره من شاشة «خدمات البلد» (محفوظ لكل حساب).
  String? _picked;
  // إذن الإشعارات بيُطلب مرة واحدة بعد ما نوصل للرئيسية، مش في المدخل.
  bool _pushReady = false;

  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    // الرجوع من صفحة تسجيل الدخول (ويب) بيوصل الجلسة بعد لحظة من فتح التطبيق،
    // فبنسمع تغيّر الحالة بدل ما نقرأ الجلسة مرة واحدة.
    if (AppConfig.hasBackend) {
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((s) {
        if (!mounted) return;
        if (s.event == AuthChangeEvent.signedIn || s.event == AuthChangeEvent.tokenRefreshed) {
          _boot();
        }
      });
    }
    _boot();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> _boot() async {
    // على الويب الجلسة بتتوصل بعد الرجوع من جوجل — بنستناها ثانية بدل ما نفلح للترحيب.
    if (kIsWeb && !api.isSignedIn) {
      for (var i = 0; i < 12 && !api.isSignedIn; i++) {
        await Future.delayed(const Duration(milliseconds: 400));
      }
    }
    if (!api.isSignedIn) {
      // موافقة الشروط محفوظة على الجهاز لكل حساب — قبل الدخول بنقراها لـ guest.
      await TermsState.load('guest');
      if (mounted) setState(() => _loading = false);
      return;
    }
    await TermsState.loadGuest();
    await TermsState.load(api.userId ?? 'guest');
    _picked = await _loadRolePick(api.userId ?? '');
    // بعد التسجيل الجديد الجلسة بتتفتح قبل ما svc_ensure_profile تخلص، فالقراءة الأولى
    // بترجع بروفايل من غير رقم. بنحاول تاني شوية بدل ما نفتح شاشة «خطوة واحدة ونخلص» بلا داعي.
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final me = await api.me();
        RoleState.applyFromMe(me);
        // svc_me بيرجّع {profile: {...}} — الرقم جوه profile مش في الجذر.
        final prof = (me['profile'] as Map?)?.cast<String, dynamic>() ??
            const <String, dynamic>{};
        // الدور واحد وثابت للحساب — مفيش سؤال تبديل بعد الدخول.
        final phone = (prof['phone'] ?? me['phone'] ?? '').toString().trim();
        _needPhone = phone.isEmpty;
        // العميل لازم يكون عنده مكان قبل أي طلب — المزوّد مش محتاج (مكانه في ملف المزوّد).
        final village = (prof['village_id'] ?? '').toString().trim();
        _needPlace = RoleState.role.value != RoleState.provider && village.isEmpty;
        if (!_needPhone) break;
        if (attempt < 2) await Future.delayed(const Duration(milliseconds: 700));
      } catch (_) {
        if (attempt == 2) {
          _needPhone = true;
        } else {
          await Future.delayed(const Duration(milliseconds: 700));
        }
      }
    }
    // الإدارة ممكن تكون عملت إعادة تعيين لكلمة السر — لازم المستخدم يغيّرها بنفسه
    // قبل ما يشوف أي شاشة تانية.
    if (!_needPhone) {
      try {
        _needNewPassword = await api.mustChangePassword();
      } catch (_) {
        _needNewPassword = false;
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  /// اختيار الدور محفوظ على الجهاز لكل حساب — مش بنسأل كل مرة.
  Future<String?> _loadRolePick(String uid) async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getString('role_pick_v1.$uid');
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveRolePick(String role) async {
    setState(() => _picked = role);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('role_pick_v1.${api.userId ?? ''}', role);
    } catch (_) {}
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
      // المدخل: سبليش/تعريف ← تسجيل الدخول. مفيش شروط ولا إذن إشعارات قبل الدخول.
      return const AuthScreen();
    }
    if (_needPhone) {
      return PhoneGateScreen(onDone: () => setState(() => _needPhone = false));
    }
    if (_needNewPassword) {
      return ChangePasswordScreen(onDone: () => setState(() => _needNewPassword = false));
    }
    // ٣) اختيار الدور «خدمات البلد» — بعد الدخول وقبل الشروط.
    // الحساب اللي دوره مزوّد أو عنده ملف مزوّد مش بنسأله تاني.
    final picked = _picked ??
        (RoleState.isProvider || RoleState.hasProviderProfile ? RoleState.role.value : null);
    if (picked == null) {
      return RolePickScreen(onPick: (r) => _saveRolePick(r));
    }
    // ٤) الشروط على حسب الاختيار: شروط عميل أو شروط مزوّد، مش الاتنين.
    if (!TermsState.acceptedForAnywhere(picked)) {
      return TermsFlowScreen(role: picked, onAccept: () => setState(() {}));
    }
    // ٥) البيانات على حسب الاختيار: المزوّد يمشي على نموذج التسجيل.
    if (picked == RoleState.provider && !RoleState.hasProviderProfile) {
      return ProviderRegisterScreen(
        onDone: () async {
          await _boot();
          if (mounted) setState(() {});
        },
      );
    }
    // بوابة إجبارية: عميل داخل من غير قرية — مفيش أي شاشة تانية قبل ما يحدد مكانه.
    if (_needPlace) {
      return PlaceGateScreen(
        onDone: () async {
          try {
            final me = await api.me();
            final prof = (me['profile'] as Map?)?.cast<String, dynamic>() ??
                const <String, dynamic>{};
            final v = (prof['village_id'] ?? '').toString().trim();
            if (mounted) setState(() => _needPlace = v.isEmpty);
          } catch (_) {}
        },
      );
    }
    // ٦) الرئيسية. وإذن الإشعارات يُطلب مرة واحدة هنا — مش خطوة في المدخل.
    if (!_pushReady) {
      _pushReady = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(ensurePushReady());
      });
    }
    return ValueListenableBuilder<String>(
      valueListenable: RoleState.role,
      builder: (context, role, _) {
        return role == RoleState.provider ? const ProviderHomeScreen() : const HomeScreen();
      },
    );
  }
}
