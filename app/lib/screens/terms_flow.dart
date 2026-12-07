import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../role.dart';
import '../theme.dart';
import 'pages.dart' show TermsScreen;

/// شاشة الشروط التفاعلية: ٣ كروت بتتقلب بالسحب، كل كارت فيه بند واحد،
/// والكارت الأخير فيه «موافق». بتظهر بعد اختيار الدور وقبل التسجيل،
/// وبتتقرا بعد كده من «حسابي» في أي وقت.
class TermsFlowScreen extends StatefulWidget {
  /// client أو provider — البنود بتختلف حسب الدور.
  final String role;

  /// لما المستخدم يوافق على الكارت الأخير.
  final VoidCallback? onAccept;

  /// وضع القراءة فقط (من «حسابي»): مفيش زر موافقة، وفيه رابط للشروط الكاملة.
  final bool readOnly;

  const TermsFlowScreen({
    super.key,
    this.role = RoleState.client,
    this.onAccept,
    this.readOnly = false,
  });

  @override
  State<TermsFlowScreen> createState() => _TermsFlowScreenState();
}

/// حالة الموافقة على الشروط — بتتحفظ على الجهاز ومربوطة بالحساب،
/// فلما يدخل حساب تاني على نفس الموبايل الشروط بتظهر له من الأول.
class TermsState {
  static const _prefix = 'terms_v1';
  static String _userKey = 'guest';
  static bool _client = false;
  static bool _provider = false;

  static bool acceptedFor(String role) =>
      role == RoleState.provider ? _provider : _client;

  // موافقة قديمة اتاخدت قبل الدخول (مفتاح guest). بنحتاجها عشان الترتيب
  // الجديد بينقل الشروط لبعد الدخول بمفتاح الحساب، فمن غير كده أي حساب قديم
  // كان هيشوف الشروط تاني بعد التحديث من غير داعي.
  static bool _guestClient = false;
  static bool _guestProvider = false;

  static bool acceptedForAnywhere(String role) =>
      acceptedFor(role) || (role == RoleState.provider ? _guestProvider : _guestClient);

  /// بتقرا موافقة الضيف من غير ما تلمس مفتاح الحساب الحالي.
  static Future<void> loadGuest() async {
    try {
      final p = await SharedPreferences.getInstance();
      _guestClient = p.getBool('$_prefix.guest.client') ?? false;
      _guestProvider = p.getBool('$_prefix.guest.provider') ?? false;
    } catch (_) {
      _guestClient = false;
      _guestProvider = false;
    }
  }

  static Future<void> load(String userKey) async {
    _userKey = userKey;
    try {
      final p = await SharedPreferences.getInstance();
      _client = p.getBool('$_prefix.$userKey.client') ?? false;
      _provider = p.getBool('$_prefix.$userKey.provider') ?? false;
    } catch (_) {
      _client = false;
      _provider = false;
    }
  }

  static Future<void> markAccepted(String role) async {
    if (role == RoleState.provider) {
      _provider = true;
    } else {
      _client = true;
    }
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('$_prefix.$_userKey.$role', true);
    } catch (_) {}
  }
}

class _Term {
  final IconData icon;
  final String title;
  final String body;
  const _Term(this.icon, this.title, this.body);
}

const List<_Term> _clientTerms = [
  _Term(
    Icons.verified_user_outlined,
    'اطلب من التطبيق عشان حقك محفوظ',
    'لما تطلب من التطبيق، السعر والميعاد بيتسجلوا، ولو حصل خلاف إحنا بنشوف السجل. أي اتفاق خارج التطبيق مش بنقدر نحميك فيه.',
  ),
  _Term(
    Icons.support_agent,
    'شكوى خلال ٤٨ ساعة',
    'لو الشغل مش زي ما اتفقتوا عليه، قدّم شكوى خلال ٤٨ ساعة من التسليم، والإدارة بتراجع الشكوى وبتاخد قرار.',
  ),
  _Term(
    Icons.savings_outlined,
    'تعويض لو المزوّد الغلطان',
    'لو ثبت إن المزوّد هو اللي قصّر، الإدارة بتحدد تعويض ويتسلّم لك كاش أو تحويل — مش رصيد في التطبيق.',
  ),
];

const List<_Term> _providerTerms = [
  _Term(
    Icons.card_giftcard,
    'أول ٣ طلبات مجانًا',
    'أول ٣ طلبات بتقبلها مجانية بالكامل — مفيش أي عمولة عليك فيهم.',
  ),
  _Term(
    Icons.percent,
    '١٠٪ من السعر المتفق عليه',
    'أول ٣ شغلانات بتقبلها مجانية. بعد كده ١٠٪ من السعر اللي اتفقتوا عليه — مفيش حد أقصى للعمولة.',
  ),
  _Term(
    Icons.handshake_outlined,
    'التزام بالسعر والموعد',
    'السعر والميعاد اللي كتبتهم في العرض هما اللي بيتحاسبوا. لو ثبت إنك قصّرت، النسبة بترجع للعميل وبتتخصم منك.',
  ),
];

class _TermsFlowScreenState extends State<TermsFlowScreen> {
  final _pc = PageController();
  int _i = 0;

  List<_Term> get _terms =>
      widget.role == RoleState.provider ? _providerTerms : _clientTerms;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  bool get _isLast => _i == _terms.length - 1;

  @override
  Widget build(BuildContext context) {
    final isProvider = widget.role == RoleState.provider;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.readOnly ? 'شروط الاستخدام' : 'قبل ما نكمّل'),
        leading: widget.readOnly
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text(
                isProvider ? 'شروط مزوّد الخدمة' : 'شروط العميل',
                style: const TextStyle(fontSize: 13, color: AppColors.gray, fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pc,
                itemCount: _terms.length,
                onPageChanged: (v) => setState(() => _i = v),
                itemBuilder: (_, i) {
                  final t = _terms[i];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFFE3E7DC)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(t.icon, size: 56, color: AppColors.navy),
                          const SizedBox(height: 20),
                          Text(
                            t.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            t.body,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 14, height: 1.9, color: Color(0xFF444A54)),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            // نقاط التقدّم
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_terms.length, (i) {
                final on = i == _i;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: on ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: on ? AppColors.navy : const Color(0xFFD6DBD0),
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                children: [
                  if (widget.readOnly)
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const TermsScreen()),
                      ),
                      icon: const Icon(Icons.description_outlined),
                      label: const Text('الشروط الكاملة وسياسة الخصوصية'),
                    )
                  else if (_isLast)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () async {
                          await TermsState.markAccepted(widget.role);
                          widget.onAccept?.call();
                        },
                        style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                        child: const Text('موافق', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      ),
                    )
                  else ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => _pc.nextPage(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOut,
                        ),
                        style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                        child: const Text('التالي', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          child: const Text('رجوع'),
                        ),
                        TextButton(
                          onPressed: () => _pc.animateToPage(
                            _terms.length - 1,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          ),
                          child: const Text('تخطّي'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
