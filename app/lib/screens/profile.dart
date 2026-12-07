import 'package:flutter/material.dart';
import '../data/api.dart';
import '../push.dart';
import '../app_mode.dart';
import '../app_version.dart';
import '../role.dart';
import 'provider.dart';
import '../theme.dart';
import 'terms_flow.dart';
import 'auth.dart';
import 'complaints.dart';
import 'reports.dart';
import 'notifications.dart';
import 'pages.dart';
import 'place.dart';

/// شاشة حسابي: بياناتي، الإيصالات، الإشعارات، الشكاوى، الخروج.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic> _me = {};
  String _placeName = '';
  bool _loading = true;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// ترجيع القايمة لأولها — الصفوف اللي فوق كانت بتفضل مقصوصة بعد التزحلق.
  void _toTop() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(0,
        duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
  }

  Future<void> _load() async {
    try {
      final d = await api.me();
      final prof = (d['profile'] as Map?)?.cast<String, dynamic>() ?? d;
      final place = await _resolvePlace(prof);
      if (!mounted) return;
      setState(() {
        _me = prof;
        _placeName = place;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// بنحوّل معرّف المكان المحفوظ لاسم مقروء (قرية — مركز، أو مركز).
  Future<String> _resolvePlace(Map<String, dynamic> prof) async {
    final id = prof['village_id'] ?? prof['area_id'] ?? prof['governorate_id'];
    if (id == null) return '';
    try {
      final govs = await api.places();
      for (final g in govs) {
        final areas = ((g['areas'] as List?) ?? const []);
        for (final a in areas) {
          final am = (a as Map).cast<String, dynamic>();
          final villages = ((am['villages'] as List?) ?? const []);
          for (final v in villages) {
            final vm = (v as Map).cast<String, dynamic>();
            if (vm['id'] == id) return '${vm['name']} — ${am['name']}';
          }
          if (am['id'] == id) return '${am['name']} — ${g['name']}';
        }
        if (g['id'] == id) return '${g['name']}';
      }
    } catch (_) {}
    return '';
  }

  Future<void> _editProfile() async {
    final name = TextEditingController(text: (api.userName ?? _me['full_name'] ?? '').toString());
    final phone = TextEditingController(text: (api.userPhone ?? _me['phone'] ?? '').toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('بياناتي'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم')),
          const SizedBox(height: 8),
          TextField(controller: phone, keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم الموبايل')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await api.updateProfile(
        name: name.text.trim().isEmpty ? null : name.text.trim(),
        phone: phone.text.trim().isEmpty ? null : phone.text.trim(),
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('البيانات اتحفظت')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  /// إيصالاتي: شيت بعنوان ظاهر وحالة فاضية واضحة.
  /// قبل كده لو النداء رجع فاضي، الشيت كان بيتفتح بارتفاع صفر ويبان
  /// كأنه صفحة بيضا فاضية — والخطأ في النداء كان بيتبلع من غير رسالة.
  Future<void> _receipts() async {
    List<Map<String, dynamic>> items;
    try {
      items = await api.myReceipts();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      return;
    }
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final maxH = MediaQuery.of(ctx).size.height * 0.8;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: 240, maxHeight: maxH),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(children: [
                  const Expanded(
                      child: Text('إيصالاتي',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                  IconButton(
                    iconSize: 20,
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close),
                  ),
                ]),
              ),
              const Divider(height: 1),
              if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 28, vertical: 36),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.receipt_long_outlined, size: 40, color: AppColors.gray),
                    SizedBox(height: 12),
                    Text('مفيش إيصالات لسه',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    SizedBox(height: 8),
                    Text('أول ما يخلص طلب وتدفع، الإيصال بيظهر هنا.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.gray, fontSize: 12.5, height: 1.7)),
                  ]),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final r = items[i];
                      final amount = r['amount'];
                      final when = (r['issued_at'] ?? '').toString();
                      final date = when.length >= 10 ? when.substring(0, 10) : '';
                      return ListTile(
                        leading: const Icon(Icons.receipt_outlined, color: AppColors.navy),
                        title: Text('${r['service'] ?? r['order_code'] ?? 'إيصال'}',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text([
                          if ((r['receipt_no'] ?? '').toString().isNotEmpty) '${r['receipt_no']}',
                          if (date.isNotEmpty) date,
                        ].join(' · '), style: const TextStyle(fontSize: 11.5)),
                        trailing: Text('${amount ?? ''} ج.م',
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                      );
                    },
                  ),
                ),
            ]),
          ),
        );
      },
    );
  }

  Future<void> _notifications() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    _load();
  }

  /// الإيميل اختياري: لو حطّه، يقدر يستخدم «نسيت كلمة المرور» بالإيميل.
  Future<void> _editEmail() async {
    final ctrl = TextEditingController(text: api.userEmail ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الإيميل'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('اختياري. لو حطيته، تقدر ترجّع كلمة المرور بنفسك من شاشة الدخول.',
              style: TextStyle(fontSize: 12.5, height: 1.7)),
          const SizedBox(height: 10),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: 'example@mail.com'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (saved != true) return;
    try {
      await api.setAccountEmail(ctrl.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('اتبعثلك رابط تأكيد على الإيميل — أكّده عشان يبقى فعّال.')));
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Widget _tile(IconData icon, String title, {String? sub, VoidCallback? onTap}) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: ListTile(
          leading: Icon(icon, color: AppColors.navy),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: sub == null ? null : Text(sub, style: const TextStyle(fontSize: 11)),
          trailing: const Icon(Icons.chevron_left, color: AppColors.gray),
          onTap: onTap,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final name = (api.userName ?? _me['full_name'] ?? 'مستخدم').toString();
    final phone = (api.userPhone ?? _me['phone'] ?? '').toString();
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          // دوسة على العنوان بترجّع القايمة لأولها — القايمة طويلة والصفوف اللي
          // فوق بتتقص وهي متزحلقة.
          onTap: _toTop,
          behavior: HitTestBehavior.opaque,
          child: const Text('حسابي'),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          controller: _scroll,
          // مساحة تحت عشان الزرار الدايري مايغطيش آخر صف
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(20)),
              child: Row(children: [
                const CircleAvatar(radius: 26, backgroundColor: Colors.white, child: Icon(Icons.person, color: AppColors.navy)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    Text(phone, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ]),
                ),
                TextButton(
                  onPressed: _loading ? null : _editProfile,
                  child: const Text('تعديل', style: TextStyle(color: Colors.white)),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            // حساب المزوّد بس: ملفه المهني (وضع تعديل، مش تسجيل جديد).
            if (RoleState.isProvider)
              _tile(Icons.handyman_outlined, 'ملفي كمزوّد',
                  sub: 'بياناتي ونطاق شغلي',
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ProviderRegisterScreen(onDone: _load, edit: true)));
                    _load();
                  }),
            // العميل بس: منطقته ومفضلته. المزوّد مايشوفش عناصر العميل.
            if (!RoleState.isProvider) ...[
              _tile(Icons.place_outlined, 'مكاني',
                  sub: _placeName.isEmpty ? 'اختار محافظتك ومركزك وقرية' : _placeName,
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlaceScreen()));
                    _load();
                  }),
              _tile(Icons.favorite_border, 'المفضلة', sub: 'مزوّدين حفظتهم', onTap: () {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FavoritesScreen()));
              }),
              // المسار الوحيد إن الحساب يبقى مزوّد: طلب واضح بيراجعه فريق الإدارة.
              _tile(Icons.handyman_outlined, 'ابقى مزوّد',
                  sub: RoleState.hasProviderProfile
                      ? 'طلبك مرفوع — مستني مراجعة الإدارة'
                      : 'قدّم خدمتك واستقبل طلبات من منطقتك',
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ProviderRegisterScreen(
                            onDone: _load, edit: RoleState.hasProviderProfile)));
                    _load();
                  }),
            ],
            _tile(Icons.alternate_email, 'الإيميل',
                sub: (api.userEmail ?? '').isEmpty
                    ? 'ضيف إيميل — بيه تقدر ترجّع كلمة المرور لو نسيتها'
                    : api.userEmail!,
                onTap: _editEmail),
            _tile(Icons.receipt_long, 'إيصالاتي', sub: 'كل الشغلانات اللي تمت', onTap: _receipts),
            _tile(Icons.notifications_none, 'إشعاراتي', onTap: _notifications),
            _tile(Icons.tune, 'الإعدادات', sub: 'الإشعارات واللغة والجلسة', onTap: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
            }),
            _tile(Icons.help_outline, 'المساعدة', onTap: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HelpScreen()));
            }),
            _tile(Icons.privacy_tip_outlined, 'الشروط والخصوصية', sub: 'الشروط اللي وافقت عليها', onTap: () {
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => TermsFlowScreen(role: RoleState.role.value, readOnly: true),
              ));
            }),
            _tile(Icons.report_problem_outlined, 'الشكاوى', onTap: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ComplaintsScreen()));
            }),
            _tile(Icons.flag_outlined, 'بلاغاتي', sub: 'كل بلاغ بعتّه وحالته', onTap: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyReportsScreen()));
            }),
            const SizedBox(height: 12),
            Center(
              child: Text('الإصدار $kAppVersion',
                  style: const TextStyle(fontSize: 11, color: AppColors.gray)),
            ),
            const SizedBox(height: 10),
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
            const SizedBox(height: 12),
            Text(AppConfig.hasBackend
                ? (AppMode.versionLabel ?? 'شغل البلد')
                : (AppMode.versionLabel == null
                    ? 'نسخة تجريبية بدون سيرفر'
                    : 'نسخة ${AppMode.version} — بدون سيرفر'),
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray, fontSize: 11)),
          ],
        ),
        ),
      ),
    );
  }
}
