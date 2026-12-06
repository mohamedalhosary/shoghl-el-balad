import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'data/api.dart';
import 'theme.dart';
import 'screens/auth.dart';
import 'screens/home.dart';
import 'screens/provider.dart';
import 'screens/role_select.dart';
import 'screens/pages.dart';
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
  runApp(const ShoghlApp());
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
    } catch (_) {}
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
