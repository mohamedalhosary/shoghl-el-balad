import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'data/api.dart';
import 'theme.dart';
import 'screens/auth.dart';
import 'screens/home.dart';
import 'screens/provider.dart';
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
      home: api.isSignedIn
          ? (AppMode.isProvider ? const ProviderHomeScreen() : const HomeScreen())
          : const AuthScreen(),
    );
  }
}
