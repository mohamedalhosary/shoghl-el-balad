import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';
import 'home.dart';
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
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('ApiException: ', ''));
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
              Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
            ],
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(_login ? 'دخول' : 'إنشاء الحساب'),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => setState(() { _login = !_login; _error = null; }),
              child: Text(_login ? 'معنديش حساب — سجل جديد' : 'عندي حساب — ادخل',
                  style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 8),
            const Text('المشروع تجريبي — البيانات كلها تجريبية',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.gray, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
