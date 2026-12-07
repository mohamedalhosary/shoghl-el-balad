import 'package:flutter/material.dart';
import '../data/api.dart';
import '../push.dart';
import '../theme.dart';
import 'auth.dart';

/// نسيت كلمة المرور — بالإيميل الحقيقي لو الحساب مسجّل واحد، وإلا بنقول للمستخدم
/// يكلّم الإدارة. مفيش SMS خالص (مفيش مزوّد مجاني) ومفيش أي وعد بكود.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController(text: api.userEmail ?? '');
  bool _busy = false;
  bool _sent = false;
  String? _error;

  /// إيميل بالشكل الصح — بنرفضه هنا قبل ما نروح للسيرفر، عشان الرسالة
  /// تقول للمستخدم إنه هو اللي كتب حاجة غلط، مش إن السيرفر عطلان.
  static bool _validEmail(String v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(v.trim());

  Future<void> _send() async {
    if (!_validEmail(_email.text)) {
      setState(() => _error = 'الإيميل ده مش صحيح — اكتبه بالشكل: example@mail.com');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await api.sendPasswordReset(_email.text);
      if (!mounted) return;
      setState(() { _sent = true; _busy = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('نسيت كلمة المرور')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('اكتب الإيميل اللي مربوط بحسابك، وهنبعتلك رابط تغيّر بيه كلمة المرور.',
              style: TextStyle(color: AppColors.gray, height: 1.8)),
          const SizedBox(height: 18),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: 'example@mail.com'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy || _sent ? null : _send,
            child: Text(_busy ? 'جاري الإرسال…' : (_sent ? 'اتبعت' : 'ابعت رابط الاستعادة')),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: const Color(0xFFFDECEC), borderRadius: BorderRadius.circular(14)),
              child: Text(_error!,
                  style: const TextStyle(color: Color(0xFF9B1C1C), fontSize: 12.5, height: 1.8)),
            ),
          ],
          if (_sent) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: const Color(0xFFEAF6EC), borderRadius: BorderRadius.circular(14)),
              child: const Text(
                  'لو الإيميل ده مربوط بحساب، الرابط في طريقه إليك. بص كمان في مجلد «غير المرغوب» لو ملقيتوش.',
                  style: TextStyle(color: Color(0xFF1E6B2E), fontSize: 12.5, height: 1.8)),
            ),
          ],
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7E6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFF0DCA8)),
            ),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('حسابك مسجّل برقم موبايل ومفيش عليه إيميل؟',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: Color(0xFF7A5B12), fontSize: 13)),
              SizedBox(height: 6),
              Text(
                'كلّم الإدارة من وسائل التواصل في «المساعدة». الإدارة بتتأكد من رقمك بالتليفون الأول، وبعدها بتديك كلمة سر مؤقتة تغيّرها أول ما تدخل.',
                style: TextStyle(color: Color(0xFF7A5B12), fontSize: 12, height: 1.8),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

/// شاشة إجبارية بعد الدخول لما الإدارة تكون عملت إعادة تعيين لكلمة المرور.
/// المستخدم مش بيدخل التطبيق قبل ما يحطّ كلمة سر جديدة بنفسه.
class ChangePasswordScreen extends StatefulWidget {
  final VoidCallback onDone;
  const ChangePasswordScreen({super.key, required this.onDone});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    final p1 = _pass.text;
    final p2 = _pass2.text;
    if (p1.length < 6) {
      setState(() => _error = 'كلمة المرور لازم ٦ حروف على الأقل');
      return;
    }
    if (p1 != p2) {
      setState(() => _error = 'الكلمتين مش زي بعض');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await api.changePassword(p1);
      if (!mounted) return;
      widget.onDone();
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('كلمة سر جديدة'), automaticallyImplyLeading: false),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('الإدارة عملتلك كلمة سر مؤقتة. اختار كلمة سر جديدة بنفسك عشان تكمل.',
              style: TextStyle(color: AppColors.gray, height: 1.8)),
          const SizedBox(height: 18),
          TextField(
            controller: _pass,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pass2,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'أكّد كلمة المرور'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'جاري الحفظ…' : 'احفظ وكمّل'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: const Color(0xFFFDECEC), borderRadius: BorderRadius.circular(14)),
              child: Text(_error!,
                  style: const TextStyle(color: Color(0xFF9B1C1C), fontSize: 12.5, height: 1.8)),
            ),
          ],
          const SizedBox(height: 20),
          TextButton(
            onPressed: _busy
                ? null
                : () async {
                    await signOutWithPushCleanup();
                    if (!mounted) return;
                    Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const AuthScreen()), (_) => false);
                  },
            child: const Text('تسجيل خروج', style: TextStyle(color: AppColors.gray)),
          ),
        ],
      ),
    );
  }
}
