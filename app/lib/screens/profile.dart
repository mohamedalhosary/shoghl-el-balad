import 'package:flutter/material.dart';
import '../data/api.dart';
import '../app_mode.dart';
import '../role.dart';
import 'provider.dart';
import '../theme.dart';
import 'auth.dart';
import 'complaints.dart';
import 'notifications.dart';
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

  @override
  void initState() {
    super.initState();
    _load();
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ البيانات')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> _receipts() async {
    final items = await api.myReceipts();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => ListView(
        padding: const EdgeInsets.all(16),
        children: items.isEmpty
            ? [const Padding(padding: EdgeInsets.all(20), child: Text('مفيش إيصالات لسه', style: TextStyle(color: AppColors.gray)))]
            : items.map((r) => ListTile(
                  title: Text('${r['receipt_no'] ?? ''}'),
                  subtitle: Text('${r['amount'] ?? ''} ج · ${r['order_code'] ?? ''}'),
                )).toList(),
      ),
    );
  }

  Future<void> _notifications() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    _load();
  }

  Future<void> _prefs() async {
    Map<String, dynamic> prefs = {};
    try {
      prefs = await api.notificationPrefs();
    } catch (_) {}
    if (!mounted) return;
    final labels = {
      'orders': 'تحديثات الطلبات',
      'offers': 'العروض الجديدة',
      'messages': 'الرسايل',
      'community': 'أخبار البلد والتنبيهات',
      'marketing': 'عروض وخصومات',
    };
    final keys = prefs.keys.isEmpty ? labels.keys.toList() : prefs.keys.toList();
    await showModalBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('إعدادات الإشعارات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            ...keys.map((k) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(labels[k] ?? k),
                  value: prefs[k] != false,
                  onChanged: (v) => setD(() => prefs[k] = v),
                )),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () async {
                try {
                  final clean = <String, dynamic>{};
                  prefs.forEach((k, v) {
                    if (v is bool) clean[k] = v;
                  });
                  await api.setNotificationPrefs(clean);
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(friendlyError(e))));
                  }
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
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
      appBar: AppBar(title: const Text('حسابي')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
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
            if (RoleState.hasProviderProfile)
              _tile(Icons.swap_horiz, 'تحويل لوضع المزوّد',
                  sub: 'استقبل طلبات وابعت أسعارك من نفس الحساب',
                  onTap: () => RoleState.switchTo(RoleState.provider))
            else
              _tile(Icons.handyman_outlined, 'أنا مزوّد خدمة',
                  sub: 'افتح ملف مزوّد وابدأ تستقبل طلبات',
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ProviderRegisterScreen(onDone: () {})));
                    _load();
                  }),
            _tile(Icons.place_outlined, 'مكاني',
                sub: _placeName.isEmpty ? 'اختار محافظتك ومركزك وقرية' : _placeName,
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlaceScreen()));
                  _load();
                }),
            _tile(Icons.receipt_long, 'إيصالاتي', sub: 'كل الشغلانات اللي تمت', onTap: _receipts),
            _tile(Icons.notifications_none, 'إشعاراتي', onTap: _notifications),
            _tile(Icons.tune, 'إعدادات الإشعارات', onTap: _prefs),
            _tile(Icons.report_problem_outlined, 'شكاوى ونزاعات', onTap: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ComplaintsScreen()));
            }),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                await api.signOut();
                if (!context.mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const AuthScreen()), (_) => false);
              },
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('تسجيل خروج'),
            ),
            const SizedBox(height: 12),
            Text(AppConfig.hasBackend ? 'نسخة ${AppMode.version}' : 'نسخة ${AppMode.version} — بدون سيرفر',
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
