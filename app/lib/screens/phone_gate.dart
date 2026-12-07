import 'package:flutter/material.dart';
import '../data/api.dart';
import '../push.dart';
import '../theme.dart';

/// شاشة بتظهر مرة واحدة بعد الدخول بجوجل: بناخد رقم الموبايل والاسم بس،
/// من غير كلمة سر ولا تأكيد رسالة (حسب ترتيب التسجيل في التطبيق).
class PhoneGateScreen extends StatefulWidget {
  const PhoneGateScreen({super.key, this.onDone});
  final VoidCallback? onDone;
  @override
  State<PhoneGateScreen> createState() => _PhoneGateScreenState();
}

class _PhoneGateScreenState extends State<PhoneGateScreen> {
  final _phone = TextEditingController();
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final n = api.userName;
    if (n != null && n.trim().isNotEmpty) _name.text = n.trim();
  }

  @override
  void dispose() {
    _phone.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final phone = _phone.text.trim();
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10) {
      setState(() => _error = 'اكتب رقم موبايل صح (11 رقم).');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await api.updateProfile(
        name: _name.text.trim().isEmpty ? null : _name.text.trim(),
        phone: phone,
      );
      if (!mounted) return;
      if (widget.onDone != null) {
        widget.onDone!();
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            const SizedBox(height: 30),
            const Text('خطوة واحدة ونخلص',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.navy)),
            const SizedBox(height: 8),
            const Text('حسابك اتفتح بجوجل. محتاجين رقم موبايلك عشان المزوّد يقدر يكلمك.',
                style: TextStyle(fontSize: 15, color: AppColors.gray, height: 1.6)),
            const SizedBox(height: 26),
            TextField(
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'اسمك', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم الموبايل', hintText: '01xxxxxxxxx', border: OutlineInputBorder()),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 22),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _busy ? null : _save,
                style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('احفظ وكمّل', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _busy ? null : () async { await signOutWithPushCleanup(); },
              child: const Text('تسجيل خروج', style: TextStyle(color: AppColors.gray)),
            ),
          ],
        ),
      ),
    );
  }
}
