import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_mode.dart';
import '../app_version.dart';
import '../data/api.dart';
import '../push.dart';
import '../theme.dart';
import 'auth.dart';
import 'providers.dart';

/// شاشة تعريفية بتظهر أول ما التطبيق يتفتح قبل الدخول.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _c = PageController();
  int _i = 0;

  static const _slides = [
    (Icons.handyman_outlined, 'اطلب صنايعي من بلدك', 'سباك، كهربائي، تكييف، نقل، أو عمالة يومية — اطلب الخدمة وحدد مكانك وميعادك.'),
    (Icons.price_check, 'عروض أسعار تقارنها', 'المزوّدين القريبين منك بيبعتوا أسعارهم، وانت بتختار العرض اللي يناسبك.'),
    (Icons.verified_user_outlined, 'اتفاق موثّق وتقييم', 'السعر والميعاد بيتثبتوا في الطلب، وبعد الشغل بتقيّم المزوّد.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Align(
            // في واجهة عربية (RTL) «centerEnd» بيقع على الشمال — زر التخطي لازم يمين.
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(onPressed: widget.onDone, child: const Text('تخطي')),
          ),
          Expanded(
            child: PageView.builder(
              controller: _c,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _i = i),
              itemBuilder: (_, i) {
                final s = _slides[i];
                return Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                            color: AppColors.navy.withValues(alpha: 0.08), shape: BoxShape.circle),
                        child: Icon(s.$1, size: 64, color: AppColors.navy),
                      ),
                      const SizedBox(height: 26),
                      Text(s.$2,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 12),
                      Text(s.$3,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.gray, height: 1.8)),
                    ],
                  ),
                );
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _slides.length; i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == _i ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == _i ? AppColors.orange : const Color(0xFFDDE3D2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  if (_i == _slides.length - 1) {
                    widget.onDone();
                  } else {
                    _c.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
                  }
                },
                child: Text(_i == _slides.length - 1 ? 'ابدأ' : 'التالي'),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// المفضلة: مزوّدين محفوظين عند العميل.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final v = await api.myFavorites();
      if (!mounted) return;
      setState(() {
        _items = v;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('المفضلة')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ListView(children: [
                    const SizedBox(height: 80),
                    Center(child: Text(_error!, style: const TextStyle(color: AppColors.gray))),
                  ])
                : _items.isEmpty
                    ? ListView(children: const [
                        SizedBox(height: 80),
                        Center(child: Icon(Icons.favorite_border, size: 46, color: AppColors.gray)),
                        SizedBox(height: 10),
                        Center(child: Text('لسه مضفتش مزوّدين للمفضلة', style: TextStyle(color: AppColors.gray))),
                      ])
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) {
                          final p = _items[i];
                          return Container(
                            decoration: BoxDecoration(
                                color: Colors.white, borderRadius: BorderRadius.circular(16)),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppColors.navy,
                                child: Text('${p['display_name'] ?? '?'}'.characters.first,
                                    style: const TextStyle(color: Colors.white)),
                              ),
                              title: Text('${p['display_name'] ?? ''}',
                                  style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                  '${p['category_name'] ?? ''} · ${p['village_name'] ?? ''} · ${p['rating_avg'] ?? 0} ★',
                                  style: const TextStyle(fontSize: 11)),
                              trailing: IconButton(
                                icon: const Icon(Icons.favorite, color: Colors.redAccent, size: 20),
                                onPressed: () async {
                                  try {
                                    await api.favoriteToggle('${p['id']}');
                                    _load();
                                  } catch (e) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(SnackBar(content: Text(friendlyError(e))));
                                  }
                                },
                              ),
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => ProviderProfileScreen(providerId: '${p['id']}'))),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}

/// المساعدة: أسئلة شائعة وطرق التواصل.
/// بيانات التواصل بتيجي من svc_public_settings، ولو فاضية الشاشة بتشتغل عادي
/// من غير أزرار اتصال/واتساب ولا حقول فاضية (جولة 063: support_phone اتفضّى).
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  Map<String, dynamic> _settings = const {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await api.publicSettings();
      if (!mounted) return;
      setState(() {
        _settings = s;
        _loaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loaded = true);
    }
  }

  String get _email => (_settings['contact_email'] ?? '').toString().trim();
  String get _address => (_settings['contact_address'] ?? '').toString().trim();

  Future<void> _open(String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!ok) throw Exception('no-handler');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('مش قادرين نفتح الرابط على الجهاز ده')));
    }
  }

  static const _faq = [
    ('إزاي أطلب خدمة؟', 'من الرئيسية اختار التصنيف (سباكة وكهرباء، تكييف وأجهزة، نقل وسواقين، عمالة يومية)، اكتب تفاصيل الشغل ومكانك، وابعت الطلب. المزوّدين القريبين منك هيبعتوا أسعارهم.'),
    ('إزاي أختار عرض؟', 'افتح الطلب وشوف العروض، قارن السعر والتقييم، واضغط «اختاره». عرض واحد بس بيتقبل، وباقي العروض بتتقفل.'),
    ('السعر النهائي اختلف عن المتفق؟', 'المزوّد بيسجّل المبلغ اللي حصّله فعلًا، وانت بتأكد أو بتعترض. لو اعترضت الشكوى بتروح للإدارة بالمبلغ المسجّل.'),
    ('العمولة بتتحسب إزاي؟', 'العمولة بتتحسب على المبلغ المحصّل المؤكد بس، مش على السعر المتفق لو أعلى.'),
    ('إزاي أبقى مزوّد خدمة؟', 'من «حسابي» اختار «أنا مزوّد خدمة»، كمّل بياناتك وخدماتك ومناطقك، وبعد المراجعة تقدر تستقبل طلبات.'),
    ('نسيت كلمة المرور؟', 'كلّمنا من وسائل التواصل اللي فوق، أو ابعت شكوى من حسابك، وهنساعدك ترجّع حسابك. بنتأكد من رقمك الأول قبل أي تغيير.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('المساعدة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('محتاج مساعدة؟', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                  _email.isEmpty && _address.isEmpty
                      ? 'ابعت شكوى من الطلب نفسه لو المشكلة في شغلانة، وهنرد عليك في أقرب وقت.'
                      : 'ابعت شكوى من الطلب نفسه لو المشكلة في شغلانة، أو كلّمنا من هنا.',
                  style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.7)),
              if (_email.isNotEmpty || _address.isNotEmpty) const SizedBox(height: 10),
              if (_email.isNotEmpty)
                FilledButton.icon(
                  onPressed: () => _open('mailto:$_email'),
                  icon: const Icon(Icons.mail_outline, size: 16),
                  label: const Text('راسلنا بالإيميل'),
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.navy),
                ),
              if (_email.isNotEmpty && _address.isNotEmpty) const SizedBox(height: 8),
              if (_address.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => _open(
                      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(_address)}'),
                  icon: const Icon(Icons.place_outlined, size: 16),
                  label: Text(_address,
                      style: const TextStyle(color: Colors.white, fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                ),
              if (!_loaded)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: SizedBox(height: 12, width: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54)),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          ..._faq.map((f) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: ExpansionTile(
                  shape: const Border(),
                  title: Text(f.$1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  children: [
                    Text(f.$2, style: const TextStyle(color: AppColors.gray, height: 1.8, fontSize: 12)),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}

/// الشروط والخصوصية.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  static const _terms = '''
١. شغل البلد وسيط بين العميل ومزوّد الخدمة، والعقد بيتم بينهم مباشرة.
٢. العميل مسؤول عن دقة بيانات الطلب (الخدمة، المكان، الميعاد، الوصف).
٣. مزوّد الخدمة مسؤول عن جودة الشغل وعن تسجيل المبلغ المحصّل بشكل صحيح.
٤. السعر والميعاد بيتثبتوا بعد قبول العرض، وأي تغيير بيحتاج موافقة الطرفين.
٥. العمولة بتتحسب على المبلغ المحصّل المؤكد فقط، وتُسجّل على مزوّد الخدمة.
٦. الإلغاء قبل قبول العرض مجاني. بعد القبول بيتسجل سبب الإلغاء ويتراجع من الإدارة.
٧. الشكاوى بتتراجع من الإدارة، والسجل بيتحفظ ومش بيتحذف.
٨. استخدام التطبيق في غير الغرض أو بمعلومات مضللة بيوقف الحساب.''';

  static const _privacy = '''
• بنجمع: الاسم، رقم الموبايل، مكانك (محافظة/مركز/قرية)، وتفاصيل الطلبات.
• بنستخدم البيانات لتوصيل طلبك لمزوّدين قريبين وإدارة الشغلانة والعمولة.
• وللأمان (منع الحسابات المزيفة ومراجعة التوثيق والنزاعات) وللتحسين (إصلاح الأخطاء وقياس الأداء).
• رقمك مش بيتعرض للمزوّد في شاشات التطبيق — الاتفاق والدفع بينكم مباشرة، وتبادل الأرقام بيحصل بينكم بموافقتك.
• والعنوان التفصيلي مش بيتبان للمزوّد قبل كده — بيشوف المنطقة بس، والعنوان الكامل بيوصله بعد ما تقبل عرضه.
• مش بنبيع بياناتك لأي طرف تالت.
• تقدر تطلب حذف حسابك، وبيتحفظ سجل الطلبات المالية حسب المتطلبات القانونية.
• الرسايل والإشعارات بتتحفظ لمراجعة الشكاوى.''';

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الشروط والخصوصية'),
          bottom: const TabBar(tabs: [Tab(text: 'الشروط'), Tab(text: 'الخصوصية')]),
        ),
        body: TabBarView(children: [
          _text(_terms, url: _termsUrl, label: 'اقرأ الشروط الكاملة'),
          _text(_privacy, url: _privacyUrl, label: 'اقرأ السياسة الكاملة'),
        ]),
      ),
    );
  }

  /// الصفحات القانونية الكاملة على الويب — الملخص هنا مش بديل عنها.
  static const _termsUrl = 'https://shoghl-legal.surge.sh/terms/';
  static const _privacyUrl = 'https://shoghl-legal.surge.sh/privacy/';

  Widget _text(String s, {required String url, required String label}) => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(s, style: const TextStyle(height: 2, fontSize: 13)),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: Text(label),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          ),
        ],
      );
}

/// الإعدادات: الإشعارات، اللغة، الجلسة، النسخة.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Map<String, dynamic> _prefs = {};
  Map<String, String> _push = {};
  bool _saving = false;

  static const _labels = {
    'orders': 'تحديثات الطلبات',
    'offers': 'العروض الجديدة',
    'messages': 'الرسايل',
    'community': 'أخبار البلد والتنبيهات',
    'marketing': 'عروض وخصومات',
  };

  @override
  void initState() {
    super.initState();
    _load();
    if (kDebugMode) _loadPush();
  }

  /// حالة الإشعارات على الجهاز: الإذن، أول ١٠ حروف من التوكن، آخر خطأ، النسخة.
  Future<void> _loadPush() async {
    final st = await pushDiagnostics();
    if (!mounted) return;
    setState(() => _push = st);
  }

  Future<void> _retryPush() async {
    setState(() => _push = {..._push, 'token': 'بيحاول…'});
    // ensurePushReady بتعيش في main.dart؛ هنا بنستخدم اللي في push.dart عشان
    // ما نعملش import دائري بين main والشاشات.
    await ensureNotificationChannel();
    await maybeAskPushPermission();
    await _loadPush();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تمت إعادة المحاولة')),
    );
  }

  Widget _pushRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.gray)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                value,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );

  /// الخطأ كامل من غير قطع + زرار نسخ، عشان يتقري ويتشخص من غير سكرين شوت.
  Widget _errorBox(String text) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
              child: Text('الخطأ كامل',
                  style: TextStyle(
                      fontSize: 12, color: Color(0xFF9B3417), fontWeight: FontWeight.w800)),
            ),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (!mounted) return;
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('اتنسخ')));
              },
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('انسخ الخطأ', style: TextStyle(fontSize: 12)),
            ),
          ]),
          const SizedBox(height: 2),
          SelectableText(text,
              style: const TextStyle(fontSize: 12, height: 1.6, fontFamily: 'monospace')),
        ]),
      );

  Future<void> _load() async {
    try {
      final p = await api.notificationPrefs();
      if (!mounted) return;
      setState(() => _prefs = p);
    } catch (_) {}
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final clean = <String, dynamic>{};
      _prefs.forEach((k, v) {
        if (v is bool) clean[k] = v;
      });
      await api.setNotificationPrefs(clean);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتحفظ')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // بنعرض مفاتيح إشعارات حقيقية بس (bool). أي عمود داتابيز راجع من السيرفر
    // زي updated_at كان بيظهر للمستخدم كأنه إعداد — ده كان عيب.
    final boolKeys = _prefs.entries.where((e) => e.value is bool).map((e) => e.key).toList();
    final keys = boolKeys.isEmpty ? _labels.keys.toList() : boolKeys;
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('الإشعارات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              for (final k in keys)
                SwitchListTile(
                  title: Text(_labels[k] ?? k, style: const TextStyle(fontSize: 13)),
                  value: _prefs[k] != false,
                  onChanged: (v) => setState(() => _prefs[k] = v),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'جاري الحفظ…' : 'حفظ الإشعارات'),
          ),
          // بلوك تشخيص الإشعارات: نسخ التجربة بس. مش بيتبني في نسخة الإنتاج.
          if (kDebugMode) ...[
          const SizedBox(height: 22),
          const Text('حالة الإشعارات على الجهاز', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              _pushRow('الإذن', _push['permission'] ?? '…'),
              _pushRow('التوكن', _push['token'] ?? '…'),
              _pushRow('النسخة', _push['version'] ?? kAppVersion),
              if ((_push['error'] ?? '').isNotEmpty) _errorBox(_push['error']!),
              ListTile(
                dense: true,
                leading: const Icon(Icons.refresh, color: AppColors.orange),
                title: const Text('إعادة المحاولة',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                onTap: _retryPush,
              ),
            ]),
          ),
          ],
          const SizedBox(height: 22),
          const Text('اللغة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: const ListTile(
              title: Text('العربية (مصر)', style: TextStyle(fontSize: 13)),
              subtitle: Text('اللغة الوحيدة المتاحة في النسخة الحالية', style: TextStyle(fontSize: 11)),
              trailing: Icon(Icons.check, color: AppColors.orange),
            ),
          ),
          const SizedBox(height: 22),
          const Text('عن التطبيق', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              ListTile(
                title: const Text('النسخة', style: TextStyle(fontSize: 13)),
                trailing: Text(AppMode.versionLabel ?? '—', style: const TextStyle(color: AppColors.gray)),
              ),
              const Divider(height: 1),
              ListTile(
                title: const Text('الوضع', style: TextStyle(fontSize: 13)),
                trailing: Text(AppConfig.hasBackend ? 'متصل بالسيرفر' : 'بدون سيرفر',
                    style: const TextStyle(color: AppColors.gray)),
              ),
            ]),
          ),
          const SizedBox(height: 22),
          const Text('حسابي', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              leading: const Icon(Icons.delete_outline, color: Color(0xFF9B3417)),
              title: const Text('حذف حسابي',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF9B3417))),
              subtitle: const Text('طلب حذف الحساب وبياناتك — وتقدر تلغيه في أي وقت',
                  style: TextStyle(fontSize: 11)),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const DeleteAccountScreen())),
            ),
          ),
          const SizedBox(height: 22),
          OutlinedButton.icon(
            onPressed: () async {
              await signOutWithPushCleanup();
              if (!context.mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const AuthScreen()), (_) => false);
            },
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('تسجيل خروج'),
          ),
        ],
      ),
    );
  }
}


/// حذف الحساب: بنسجّل طلب للمراجعة، والتنفيذ مش فوري — وفيه إلغاء في أي وقت.
/// الشاشة بتقول للمستخدم بالظبط اللي بيحصل، ومبتخفيش إن فيه مراجعة.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _reason = TextEditingController();
  bool _busy = false;
  bool _requested = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تأكيد طلب الحذف'),
        content: const Text(
            'هنوقف حسابك عن الشغل وهنمسح بياناتك الشخصية بعد المراجعة. '
            'مش هتقدر تدخل بالحساب ده تاني، وأي شغل مفتوح هيتقفل. '
            'لو غيّرت رأيك قبل التنفيذ تقدر تلغي الطلب من هنا.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رجوع')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF9B3417)),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('أيوه، اطلب الحذف')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() { _busy = true; _error = null; });
    try {
      await api.accountDeleteRequest(_reason.text.trim());
      if (!mounted) return;
      setState(() { _requested = true; _busy = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _busy = false; });
    }
  }

  Future<void> _cancel() async {
    setState(() { _busy = true; _error = null; });
    try {
      await api.accountDeleteCancel();
      if (!mounted) return;
      setState(() { _requested = false; _busy = false; });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('اتلغى طلب الحذف — حسابك زي ما هو')));
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _busy = false; });
    }
  }

  Widget _bullet(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('•  ', style: TextStyle(color: AppColors.gray)),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 13, height: 1.7))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حذف حسابي')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: const Color(0xFFFFF4F0),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF0C8B8))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('قبل ما تطلب الحذف',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 8),
              _bullet('الطلب بيتسجل عندنا وبيتراجع قبل التنفيذ — مش بيمسح حاجة في نفس اللحظة.'),
              _bullet('بياناتك الشخصية بتتمسح، وحسابك بيتقفل ومش هتقدر تدخل بيه تاني.'),
              _bullet('الشغلانات اللي لسه مفتوحة بتتقفل، ولو فيه فلوس مستحقة بتتسوى الأول.'),
              _bullet('لو غيّرت رأيك، اضغط «إلغاء الطلب» وهيرجع حسابك زي ما هو.'),
            ]),
          ),
          const SizedBox(height: 18),
          if (!_requested) ...[
            const Text('السبب (اختياري)', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            TextField(
              controller: _reason,
              maxLines: 3,
              decoration: const InputDecoration(
                  hintText: 'لو تحب قولنا إيه اللي خلاك تطلب الحذف — بيساعدنا نصلّح'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Color(0xFF9B3417), fontSize: 13)),
            ],
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF9B3417),
                  minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : _confirm,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('اطلب حذف حسابي'),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
                Text('طلبك اتسجل',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF1F7A45))),
                SizedBox(height: 6),
                Text('هنراجع الطلب ونبلّغك. لو غيّرت رأيك اضغط «إلغاء الطلب» تحت وهيرجع حسابك زي ما هو.',
                    style: TextStyle(fontSize: 13, height: 1.7)),
              ]),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Color(0xFF9B3417), fontSize: 13)),
            ],
            const SizedBox(height: 18),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: _busy ? null : _cancel,
              child: Text(_busy ? 'بنلغي الطلب…' : 'إلغاء الطلب'),
            ),
          ],
        ],
      ),
    );
  }
}
