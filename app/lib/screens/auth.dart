import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';
import '../main.dart';
import '../app_mode.dart';
import 'place.dart';
import 'password_reset.dart';
import 'pages.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _login = true;
  bool _busy = false;
  bool _showPass = false;
  // الموافقة على الشروط — إلزامية لإنشاء حساب جديد (عيب 52).
  bool _agreeTerms = false;
  String? _termsErr;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _pass = TextEditingController();
  String? _error;
  String? _errorDetail;
  String? _nameErr;
  String? _phoneErr;
  String? _passErr;
  bool _offline = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _pass.dispose();
    super.dispose();
  }

  /// رقم موبايل مصري: 11 رقم ويبدأ بـ 010 / 011 / 012 / 015
  String? _phoneCheck(String v) {
    final t = v.trim().replaceAll(' ', '').replaceAll('-', '');
    if (t.isEmpty) return 'اكتب رقم الموبايل';
    if (!RegExp(r'^01[0125][0-9]{8}$').hasMatch(t)) {
      return 'رقم الموبايل لازم يكون 11 رقم ويبدأ بـ 010 أو 011 أو 012 أو 015';
    }
    return null;
  }

  String? _passCheck(String v) {
    if (v.isEmpty) return 'اكتب كلمة المرور';
    if (v.length < 6) return 'كلمة المرور ٦ حروف على الأقل';
    return null;
  }

  bool _validate() {
    final n = _login ? null : (_name.text.trim().isEmpty ? 'اكتب اسمك' : null);
    final p = _phoneCheck(_phone.text);
    final s = _passCheck(_pass.text);
    final t = (!_login && !_agreeTerms) ? 'لازم توافق على شروط الاستخدام الأول' : null;
    setState(() {
      _nameErr = n;
      _phoneErr = p;
      _passErr = s;
      _termsErr = t;
    });
    return n == null && p == null && s == null && t == null;
  }

  Future<void> _submit() async {
    if (!_validate()) return;
    setState(() { _busy = true; _error = null; _errorDetail = null; });
    try {
      if (_login) {
        await api.signIn(_phone.text.trim(), _pass.text);
      } else {
        await api.signUp(_name.text, _phone.text.trim(), _pass.text);
        if (!mounted) return;
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlaceScreen()));
      }
      // الحقول بتتفضّى قبل الانتقال: على الويب الشاشة بتفضل في شجرة الوصول
      // بعد الدخول، وكان قارئ الشاشة يقدر يقرا كلمة المرور كنص.
      _wipeFields();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const RootGate()));
    } catch (e) {
      setState(() {
        _error = friendlyError(e);
        _errorDetail = e.toString();
        _offline = isOfflineError(e);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// مسح كل الحقول من الـcontrollers ومن الشجرة.
  void _wipeFields() {
    _name.clear();
    _phone.clear();
    _pass.clear();
    setState(() => _showPass = false);
  }

  /// الدخول بحساب جوجل: شيت اختيار الحساب جوه التطبيق (Credential Manager) + signInWithIdToken.
  Future<void> _google() async {
    setState(() { _busy = true; _error = null; _errorDetail = null; });
    try {
      final ok = await api.signInWithGoogle();
      if (!ok) {
        // المستخدم قفل الشيت بنفسه — مفيش رسالة خطأ.
        if (mounted) setState(() => _busy = false);
        return;
      }
      if (!api.isSignedIn) {
        throw ApiException('جوجل رجّع توكن بس الجلسة ما اتفتحتش على السيرفر.');
      }
      _wipeFields();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const RootGate()));
    } catch (e) {
      setState(() {
        _error = friendlyError(e);
        _errorDetail = e.toString();
        _offline = isOfflineError(e);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// لو مفيش نت: نشغّل النسخة التجريبية بنفس الشكل من غير سيرفر
  Future<void> _useMock() async {
    setState(() { _busy = true; _error = null; _errorDetail = null; });
    try {
      api = MockApi();
      final phone = _phone.text.trim().isEmpty ? '01000000000' : _phone.text.trim();
      await api.signIn(phone, '123456');
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const RootGate()));
    } catch (e) {
      setState(() { _error = friendlyError(e); _errorDetail = e.toString(); });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _tab(bool login) {
    setState(() {
      _login = login;
      _error = null;
      _errorDetail = null;
      _nameErr = null;
      _phoneErr = null;
      _passErr = null;
      _termsErr = null;
      _pass.clear();
      _phone.clear();
      _name.clear();
      _showPass = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        color: AppColors.navy,
                        borderRadius: BorderRadius.circular(19),
                        boxShadow: const [
                          BoxShadow(color: Color(0x221B2440), blurRadius: 12, offset: Offset(0, 5))
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Text('شغ',
                          style: TextStyle(color: AppColors.orange, fontSize: 23, fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text('شغل البلد',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: AppColors.navy)),
                  const SizedBox(height: 4),
                  const Text(
                      AppMode.tagline,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.navy,
                          fontSize: 15.5,
                          height: 1.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE7EAF0),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                            child: _TabButton(
                                label: 'دخول', active: _login, onTap: _busy ? null : () => _tab(true))),
                        Expanded(
                            child: _TabButton(
                                label: 'حساب جديد', active: !_login, onTap: _busy ? null : () => _tab(false))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE6E9EF)),
                      boxShadow: const [
                        BoxShadow(color: Color(0x0F1B2440), blurRadius: 14, offset: Offset(0, 6))
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!_login) ...[
                          const _Label('الاسم'),
                          TextField(
                            controller: _name,
                            textInputAction: TextInputAction.next,
                            decoration: _dec('اسمك زي ما تحب نناديك', error: _nameErr),
                          ),
                          const SizedBox(height: 12),
                        ],
                        const _Label('رقم الموبايل'),
                        TextField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          textDirection: TextDirection.ltr,
                          textInputAction: TextInputAction.next,
                          decoration: _dec('01XXXXXXXXX', error: _phoneErr),
                        ),
                        const SizedBox(height: 12),
                        const _Label('كلمة المرور'),
                        // على الويب شجرة الوصول كانت بتكشف قيمة الباسورد كنص
                        // (`value="..."`). الحقل بيتشال من الشجرة فالقيمة مش بتتسرّب،
                        // والـSemantics الخارجي بيدي للقارئ اسم الحقل وإنه مخفي.
                        Semantics(
                          label: 'كلمة المرور',
                          textField: true,
                          obscured: true,
                          child: ExcludeSemantics(
                            child: TextField(
                              controller: _pass,
                              obscureText: !_showPass,
                              autocorrect: false,
                              enableSuggestions: false,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) {
                                if (!_busy) _submit();
                              },
                              decoration: _dec('••••••••', error: _passErr).copyWith(
                                suffixIcon: IconButton(
                                  onPressed: () => setState(() => _showPass = !_showPass),
                                  icon: Icon(
                                      _showPass
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      size: 20,
                                      color: AppColors.gray),
                                  tooltip: _showPass ? 'إخفاء كلمة المرور' : 'إظهار كلمة المرور',
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (!_login) ...[
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Checkbox(
                                value: _agreeTerms,
                                onChanged: _busy
                                    ? null
                                    : (v) => setState(() {
                                          _agreeTerms = v ?? false;
                                          _termsErr = null;
                                        }),
                                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Wrap(
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      const Text('أوافق على ',
                                          style: TextStyle(fontSize: 12.5, color: AppColors.gray)),
                                      InkWell(
                                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                                            builder: (_) => const TermsScreen())),
                                        child: const Text('شروط الاستخدام والخصوصية',
                                            style: TextStyle(
                                                fontSize: 12.5,
                                                color: AppColors.navy,
                                                fontWeight: FontWeight.w700,
                                                decoration: TextDecoration.underline)),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_termsErr != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(_termsErr!,
                                  style: const TextStyle(color: Color(0xFFB3261E), fontSize: 11.5)),
                            ),
                        ],
                      ],
                    ),
                  ),
                  if (_login)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 8, end: 8),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: _busy
                            ? null
                            : () async {
                                await Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => const ForgotPasswordScreen()));
                                // 80: رجوع من الاستعادة = شاشة نضيفة، مش رسالة قديمة.
                                if (!mounted) return;
                                setState(() {
                                  _error = null;
                                  _errorDetail = null;
                                  _nameErr = null;
                                  _phoneErr = null;
                                  _passErr = null;
                                  _offline = false;
                                });
                              },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          minimumSize: const Size(0, 36),
                          tapTargetSize: MaterialTapTargetSize.padded,
                        ),
                        child: const Text('نسيت كلمة المرور؟',
                            style: TextStyle(
                                color: AppColors.gray, fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ),
                      ),
                    ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    _ErrorBox(message: _error!, detail: _errorDetail),
                  ],
                  if (_offline) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy ? null : _useMock,
                      child: const Text('جرّب النسخة التجريبية'),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(_login ? 'دخول' : 'إنشاء الحساب',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: const [
                        Expanded(child: Divider(color: Color(0xFFDDE2EA))),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text('أو',
                              style: TextStyle(color: AppColors.gray, fontSize: 12.5, fontWeight: FontWeight.w700)),
                        ),
                        Expanded(child: Divider(color: Color(0xFFDDE2EA))),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: _busy ? null : _google,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      side: const BorderSide(color: Color(0xFFD5DBE3)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      backgroundColor: Colors.white,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        _GMark(),
                        SizedBox(width: 10),
                        Text('الدخول بحساب جوجل',
                            style: TextStyle(
                                color: AppColors.navy, fontWeight: FontWeight.w700, fontSize: 14.5)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppConfig.hasBackend
                        ? (AppMode.versionLabel ?? 'شغل البلد')
                        : (AppMode.versionLabel == null
                            ? 'نسخة تجريبية بدون سيرفر'
                            : 'نسخة تجريبية بدون سيرفر — ${AppMode.version}'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.gray, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _dec(String hint, {String? error}) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF9AA5B4), fontSize: 14),
        errorText: error,
        errorStyle: const TextStyle(fontSize: 11.5, height: 1.5),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE1E6EE))),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE1E6EE))),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.navy, width: 1.4)),
      );
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6, right: 2),
        child: Text(text,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
      );
}

class _TabButton extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback? onTap;
  const _TabButton({required this.label, required this.active, this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: active
              ? const [BoxShadow(color: Color(0x141B2440), blurRadius: 8, offset: Offset(0, 2))]
              : null,
        ),
        child: Text(label,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: active ? AppColors.navy : AppColors.gray,
            )),
      ),
    );
  }
}

/// علامة جوجل بألوانها
class _GMark extends StatelessWidget {
  const _GMark();
  @override
  Widget build(BuildContext context) => const Text('G',
      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: Color(0xFF4285F4)));
}

class _ErrorBox extends StatelessWidget {
  final String message;
  final String? detail;
  const _ErrorBox({required this.message, this.detail});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1EC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF3C7B6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: const TextStyle(color: Color(0xFF9B3417), fontSize: 13, height: 1.6)),
          // النص التقني الخام بيتعرض في وضع التطوير بس — المستخدم بيشوف رسالة عربية.
          if (kDebugMode && detail != null && detail!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(detail!,
                textDirection: TextDirection.ltr,
                style: const TextStyle(color: Color(0xFFB4562F), fontSize: 10.5, height: 1.45)),
          ],
        ],
      ),
    );
  }
}
