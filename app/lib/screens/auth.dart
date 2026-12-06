import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';
import 'pages.dart';
import '../main.dart';
import '../app_mode.dart';
import 'place.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _login = true;
  bool _busy = false;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _pass = TextEditingController();
  String? _error;
  bool _offline = false;

  Future<void> _submit() async {
    setState(() { _busy = true; _error = null; });
    try {
      if (_login) {
        await api.signIn(_phone.text.trim(), _pass.text);
      } else {
        await api.signUp(_name.text, _phone.text.trim(), _pass.text);
        if (!mounted) return;
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlaceScreen()));
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => const RootGate()));
    } catch (e) {
      setState(() { _error = friendlyError(e); _offline = isOfflineError(e); });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// الدخول بحساب جوجل (عبر Supabase). بعد الرجوع، RootGate بيطلب الرقم لو مش موجود.
  Future<void> _google() async {
    setState(() { _busy = true; _error = null; });
    try {
      final ok = await api.signInWithGoogle();
      if (!ok) return;
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const RootGate()));
    } catch (e) {
      if (mounted) setState(() { _error = friendlyError(e); _offline = isOfflineError(e); });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// لو مفيش نت: نشغّل النسخة التجريبية بنفس الشكل من غير سيرفر
  Future<void> _useMock() async {
    setState(() { _busy = true; _error = null; });
    try {
      api = MockApi();
      final phone = _phone.text.trim().isEmpty ? '01000000000' : _phone.text.trim();
      await api.signIn(phone, '123456');
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => const RootGate()));
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 54, height: 54,
                  decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(16)),
                  alignment: Alignment.center,
                  child: const Text('شغ', style: TextStyle(color: AppColors.orange, fontSize: 20, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('شغل البلد', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    Text('خدمات فاقوس والقرى', style: TextStyle(color: AppColors.gray, fontSize: 13)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 34),
            Text(_login ? 'أهلاً بيك تاني' : 'اعمل حساب جديد',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(_login ? 'ادخل برقم موبايلك وكلمة السر' : 'دقيقة واحدة وتقدر تطلب أي صنايعي',
                style: const TextStyle(color: AppColors.gray)),
            const SizedBox(height: 22),
            if (!_login) ...[
              TextField(controller: _name, decoration: const InputDecoration(hintText: 'الاسم')),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(hintText: 'رقم الموبايل'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pass,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'كلمة السر'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1EC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF3C7B6)),
                ),
                child: Text(_error!, style: const TextStyle(color: Color(0xFF9B3417), fontSize: 13, height: 1.6)),
              ),
            ],
            if (_offline) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _busy ? null : _useMock,
                child: const Text('جرّب النسخة التجريبية'),
              ),
            ],
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(_login ? 'دخول' : 'إنشاء الحساب'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : _google,
              icon: const Text('G', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: AppColors.navy)),
              label: const Text('الدخول بحساب جوجل',
                  style: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                side: const BorderSide(color: Color(0xFFD5DBE3)),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => setState(() { _login = !_login; _error = null; }),
              child: Text(_login ? 'معنديش حساب — سجل جديد' : 'عندي حساب — ادخل',
                  style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700)),
            ),
            if (_login)
              TextButton(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ForgotPasswordScreen())),
                child: const Text('نسيت كلمة السر؟',
                    style: TextStyle(color: AppColors.gray, fontWeight: FontWeight.w700)),
              ),
            const SizedBox(height: 8),
            Text(AppConfig.hasBackend ? 'مشروع تجريبي — نسخة ${AppMode.version}' : 'نسخة تجريبية بدون سيرفر — ${AppMode.version}',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.gray, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
