import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../data/api.dart';
import 'chat.dart';
import 'notifications.dart';
import 'auth.dart';
import '../app_mode.dart';
import '../role.dart';
import '../theme.dart';
import '../ui/states.dart';

/// وضع المزوّد الكامل: استلام الطلبات، عروض الأسعار، الشغلانات، المستحقات، والملف المهني
class ProviderHomeScreen extends StatefulWidget {
  const ProviderHomeScreen({super.key});
  @override
  State<ProviderHomeScreen> createState() => _ProviderHomeScreenState();
}

class _ProviderHomeScreenState extends State<ProviderHomeScreen> {
  int _tab = 0;
  bool _loading = true;
  String? _error;
  String? _providerId;

  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _jobs = [];
  List<Map<String, dynamic>> _commissions = [];
  List<Map<String, dynamic>> _payouts = [];
  List<Map<String, dynamic>> _portfolio = [];
  List<Map<String, dynamic>> _hours = [];
  bool _profilePending = false;
  bool _available = true;
  num _travelFee = 0;
  String _headline = '';
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final pid = await api.myProviderId();
      if (pid == null) {
        if (!mounted) return;
        setState(() { _providerId = null; _loading = false; });
        return;
      }
      Map<String, dynamic> detail = const {};
      var pending = false;
      try {
        // من 061 الدالة بترجّع صف المزوّد لصاحبه مهما كانت حالة التوثيق، فمفيش داعي لـfallback.
        detail = await api.providerDetail(pid);
      } catch (_) {
        // لو الدالة فشلت فعلًا (شبكة/صلاحية) الشاشة بتكمل بالبيانات الأساسية.
        pending = true;
      }
      final results = await Future.wait([
        api.providerOrders(),
        api.myJobs(),
        api.myCommissions(),
        api.myPayouts(),
      ]);
      var unread = _unread;
      try {
        final me = await api.me();
        unread = ((me['unread_notifications'] as num?) ?? 0).toInt();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _unread = unread;
        _providerId = pid;
        _profilePending = pending;
        _orders = results[0];
        _jobs = results[1];
        _commissions = results[2];
        _payouts = results[3];
        _portfolio = ((detail['portfolio'] as List?) ?? const [])
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
        _hours = ((detail['hours'] as List?) ?? const [])
            .map((e) => (e as Map).cast<String, dynamic>())
            .toList();
        if (_hours.isEmpty) {
          _hours = List<Map<String, dynamic>>.generate(7, (i) {
            final off = i == 5 || i == 6;
            return {
              'weekday': i,
              'from': '09:00:00',
              'to': '21:00:00',
              'is_off': off,
            };
          });
        }
        _available = detail['available'] == true;
        _travelFee = (detail['travel_fee'] as num?) ?? 0;
        _headline = (detail['headline'] ?? '').toString();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: SkeletonList(count: 5));
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(AppMode.title)),
        body: ErrorView(message: _error!, onRetry: _load),
      );
    }
    if (_providerId == null) return ProviderRegisterScreen(onDone: _load);

    final tabs = <Widget>[
      _dashTab(),
      _ordersTab(),
      _jobsTab(),
      _earningsTab(),
      _profileTab(),
    ];
    const titles = ['الرئيسية', 'الطلبات المتاحة', 'شغلاناتي', 'أرباحي', 'حسابي'];
    return Scaffold(
      appBar: AppBar(
        title: Text(_tab == 0 ? AppMode.title : titles[_tab]),
        actions: [
          IconButton(
            tooltip: 'الإشعارات',
            onPressed: () async {
              await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const NotificationsScreen(openOrders: false)));
              _load();
            },
            icon: Stack(clipBehavior: Clip.none, children: [
              const Icon(Icons.notifications_none),
              if (_unread > 0)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration:
                        BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(20)),
                    child: Text('$_unread',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                  ),
                ),
            ]),
          ),
        ],
      ),
      body: tabs[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        backgroundColor: Colors.white,
        indicatorColor: AppColors.paper,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.inbox_outlined), selectedIcon: Icon(Icons.inbox), label: 'الطلبات المتاحة'),
          NavigationDestination(icon: Icon(Icons.work_outline), selectedIcon: Icon(Icons.work), label: 'شغلاناتي'),
          NavigationDestination(icon: Icon(Icons.payments_outlined), selectedIcon: Icon(Icons.payments), label: 'أرباحي'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'حسابي'),
        ],
      ),
    );
  }

  // ---------------- الرئيسية ----------------
  Widget _dashTab() {
    final open = _orders.where((o) => !['completed', 'cancelled'].contains(o['status'])).toList();
    final active = _jobs.where((j) => !['completed', 'cancelled'].contains(j['status'])).toList();
    final total = _commissions.fold<num>(0, (s, c) => s + ((c['amount'] as num?) ?? 0));
    final commission = _commissions.fold<num>(0, (s, c) => s + ((c['commission_amount'] as num?) ?? 0));
    final collected = _commissions
        .where((c) => (c['status'] ?? '') == 'collected')
        .fold<num>(0, (s, c) => s + ((c['commission_amount'] as num?) ?? 0));
    final net = total - commission;
    final pending = commission - collected;
    final name = (api.userName ?? '').trim();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name.isEmpty ? 'أهلاً بيك' : 'أهلاً $name',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
              const SizedBox(height: 4),
              Text(_available ? 'متاح لاستلام طلبات جديدة' : 'مش متاح دلوقتي — الطلبات مش هتوصلك',
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 8),
              Row(children: [
                Switch(
                  value: _available,
                  activeThumbColor: AppColors.orange,
                  onChanged: (v) async {
                    setState(() => _available = v);
                    await _run(() => api.providerSetAvailability(available: v));
                  },
                ),
                const SizedBox(width: 4),
                Text(_available ? 'متاح' : 'مشغول',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ]),
          ),
          if (_profilePending) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(14)),
              child: const Text(
                  'ملفك اتسجل وباقي موافقة الإدارة. أول ما يتوافق عليه هيظهر للناس في البحث وتقدر تستقبل طلبات.',
                  style: TextStyle(fontSize: 12.5, height: 1.7)),
            ),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _statCard('طلبات متاحة', '${open.length}', Icons.inbox_outlined, () => setState(() => _tab = 1))),
            const SizedBox(width: 10),
            Expanded(child: _statCard('شغلانات جارية', '${active.length}', Icons.work_outline, () => setState(() => _tab = 2))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
                child: _statCard('صافي مستحقاتك', '${net.toStringAsFixed(0)} ج', Icons.payments_outlined,
                    () => setState(() => _tab = 3))),
            const SizedBox(width: 10),
            Expanded(
                child: _statCard('متبقي عمولة', '${pending.toStringAsFixed(0)} ج', Icons.percent,
                    () => setState(() => _tab = 3))),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            const Text('أحدث الطلبات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const Spacer(),
            if (open.isNotEmpty)
              TextButton(onPressed: () => setState(() => _tab = 1), child: const Text('الكل')),
          ]),
          if (open.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('مفيش طلبات جديدة دلوقتي — أول ما حد يطلب في نطاقك هتلاقيه هنا.',
                  style: TextStyle(color: AppColors.gray, fontSize: 13, height: 1.7)),
            )
          else
            ...open.take(3).map((o) => InkWell(
                  onTap: () => setState(() => _tab = 1),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text('${o['code']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                        const Spacer(),
                        _statusChip(o['status'] as String?),
                      ]),
                      const SizedBox(height: 4),
                      Text('${o['service']} · ${o['description'] ?? ''}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                      if (o['scheduled_at'] != null)
                        Text('الميعاد: ${_date(o['scheduled_at'])}',
                            style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                    ]),
                  ),
                )),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 18, color: AppColors.orange),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            Text(label, style: const TextStyle(color: AppColors.gray, fontSize: 11.5)),
          ]),
        ),
      );

  // ---------------- الطلبات ----------------
  Widget _ordersTab() {
    final open = _orders.where((o) => !['completed', 'cancelled'].contains(o['status'])).toList();
    if (open.isEmpty) {
      return EmptyState(
        icon: Icons.inbox_outlined,
        title: 'مفيش طلبات جديدة دلوقتي',
        subtitle: 'أول ما حد يطلب خدمة في نطاقك هتلاقي الطلب هنا وتبعتله سعرك.',
        actionLabel: 'حدّث',
        onAction: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: open.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          final o = open[i];
          final status = o['status'] as String?;
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text('${o['code']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const Spacer(),
                  _statusChip(status),
                ]),
                const SizedBox(height: 6),
                Text('${o['service']} · ${o['description'] ?? ''}',
                    style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                if (o['address_text'] != null)
                  Text('${o['address_text']}', style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                if (o['scheduled_at'] != null)
                  Text('الميعاد: ${_date(o['scheduled_at'])}',
                      style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                if (o['agreed'] != null)
                  Text('السعر المتفق عليه: ${o['agreed']} ج',
                      style: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w800)),
                if (o['my_quote_status'] != null && status != 'agreed')
                  Text('عرضك: ${_quoteStatusAr(o['my_quote_status'] as String?)}',
                      style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (status == 'sent' || status == 'quoted')
                    FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(130, 42)),
                      onPressed: () => _quoteDialog(o['id'] as String),
                      child: Text(status == 'quoted' ? 'عدّل سعري' : 'ابعت عرض سعر'),
                    ),
                  if (status == 'agreed')
                    FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(120, 42)),
                      onPressed: () => _run(() => api.providerStatus(o['id'] as String, 'on_way')),
                      child: const Text('أنا في الطريق'),
                    ),
                  if (status == 'on_way')
                    FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(120, 42)),
                      onPressed: () => _run(() => api.providerStatus(o['id'] as String, 'started')),
                      child: const Text('بدأت الشغل'),
                    ),
                  if (status == 'started')
                    FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(160, 42)),
                      onPressed: () => _doneDialog(o['id'] as String, agreed: (o['agreed_price'] as num?)),
                      child: const Text('خلصت الشغل'),
                    ),
                  if (o['my_quote_id'] != null &&
                      ['sent', 'countered'].contains(o['my_quote_status']) &&
                      (status == 'sent' || status == 'quoted'))
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(120, 42)),
                      onPressed: () => _withdrawDialog('${o['my_quote_id']}'),
                      child: const Text('سحب عرضي'),
                    ),
                ]),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------------- الشغلانات ----------------
  Widget _jobsTab() {
    if (_jobs.isEmpty) {
      return EmptyState(
        icon: Icons.work_outline,
        title: 'لسه مفيش شغلانات',
        subtitle: 'الشغلانة بتتفتح لما العميل يقبل عرضك.',
        actionLabel: 'حدّث',
        onAction: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _jobs.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          final j = _jobs[i];
          final finalPrice = j['final_price'] ?? j['agreed_price'] ?? j['final'];
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('${j['code'] ?? j['order_code'] ?? 'شغلانة'}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                const Spacer(),
                _statusChip(j['status'] as String?),
              ]),
              const SizedBox(height: 6),
              Text('${j['service_name'] ?? j['service'] ?? ''} · ${j['resident_name'] ?? j['resident'] ?? ''}',
                  style: const TextStyle(color: AppColors.gray, fontSize: 12)),
              if (finalPrice != null)
                Text('القيمة: $finalPrice ج',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              if (finalPrice != null) _commissionLine(j, finalPrice),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                OutlinedButton(
                  onPressed: () => _jobDetail(j),
                  child: const Text('التفاصيل'),
                ),
                OutlinedButton(
                  onPressed: () {
                    final oid = (j['order_id'] ?? '') as String;
                    if (oid.isEmpty) return;
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => ChatSheet(orderId: oid, title: 'محادثة ${j['resident_name'] ?? 'العميل'}'),
                    );
                  },
                  child: const Text('المحادثة'),
                ),
                if ((j['status'] ?? '') == 'completed')
                  OutlinedButton(
                    onPressed: () => _collectionDialog(j),
                    child: const Text('سجّل تحصيل العمولة'),
                  ),
              ]),
            ]),
          );
        },
      ),
    );
  }

  // ---------------- الأرباح ----------------
  Widget _earningsTab() {
    final total = _commissions.fold<num>(0, (s, c) => s + ((c['amount'] as num?) ?? 0));
    final commission = _commissions.fold<num>(0, (s, c) => s + ((c['commission_amount'] as num?) ?? 0));
    final collected = _commissions
        .where((c) => (c['status'] ?? '') == 'collected')
        .fold<num>(0, (s, c) => s + ((c['commission_amount'] as num?) ?? 0));
    final pending = commission - collected;
    final net = total - commission;
    final paidOut = _payouts
        .where((p) => (p['status'] ?? '') == 'paid')
        .fold<num>(0, (s, p) => s + ((p['net'] ?? p['amount'] ?? 0) as num));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('صافي مستحقاتك', style: TextStyle(color: Colors.white70, fontSize: 12)),
              Text('${net.toStringAsFixed(2)} ج',
                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Row(children: [
                _miniStat('إجمالي الشغل', '${total.toStringAsFixed(0)} ج'),
                const SizedBox(width: 18),
                _miniStat('عمولة التطبيق', '${commission.toStringAsFixed(0)} ج'),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _miniStat('اتحصّل', '${collected.toStringAsFixed(0)} ج'),
                const SizedBox(width: 18),
                _miniStat('متبقي عمولة', '${pending.toStringAsFixed(0)} ج'),
                const SizedBox(width: 18),
                _miniStat('اتسوّى', '${paidOut.toStringAsFixed(0)} ج'),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          const Text('العمولات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 8),
          if (_commissions.isEmpty)
            const Text('مفيش عمولات مسجلة لسه', style: TextStyle(color: AppColors.gray, fontSize: 13))
          else
            ..._commissions.map((c) => InkWell(
                  onTap: () => _commissionSheet(c),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${c['order_code'] ?? c['job_code'] ?? 'عمولة'}',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('قيمة الشغل ${c['amount']} ج · عمولة ${c['commission_amount']} ج',
                            style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                      ]),
                    ),
                    _collectionChip(c['status'] as String?),
                  ]),
                ))),
          const SizedBox(height: 16),
          const Text('التسويات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 8),
          if (_payouts.isEmpty)
            const Text('مفيش تسويات لسه', style: TextStyle(color: AppColors.gray, fontSize: 13))
          else
            ..._payouts.map((p) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Expanded(
                      child: Text('${p['net'] ?? p['amount'] ?? ''} ج',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    Text('${p['status'] ?? ''}',
                        style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                  ]),
                )),
        ],
      ),
    );
  }

  // ---------------- الملف المهني ----------------
  Widget _profileTab() {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_profilePending)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(14)),
              child: const Text(
                  'ملفك اتسجل وباقي موافقة الإدارة. أول ما يتوافق عليه هيظهر للناس في البحث وتقدر تستقبل طلبات.',
                  style: TextStyle(fontSize: 13, height: 1.7)),
            ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('حالة التوافر', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_available ? 'متاح لاستلام طلبات' : 'مش متاح دلوقتي'),
                value: _available,
                activeColor: AppColors.orange,
                onChanged: (v) async {
                  setState(() => _available = v);
                  await _run(() => api.providerSetAvailability(available: v));
                },
              ),
              Text('رسوم الانتقال: ${_travelFee.toStringAsFixed(0)} ج',
                  style: const TextStyle(color: AppColors.gray, fontSize: 12)),
              TextButton(
                onPressed: _travelFeeDialog,
                child: const Text('عدّل رسوم الانتقال'),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('أوقات العمل', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (_hours.isEmpty)
                const Text('مفيش أوقات مسجلة — اضغط حفظ بعد ما تحدد.', style: TextStyle(color: AppColors.gray, fontSize: 12))
              else
                ..._hours.map(_hourRow),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: _saveHours,
                child: const Text('حفظ الأوقات'),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('معرض أعمالي', style: TextStyle(fontWeight: FontWeight.w800)),
                const Spacer(),
                TextButton.icon(
                  onPressed: _addPortfolio,
                  icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                  label: const Text('أضف صورة'),
                ),
              ]),
              if (_portfolio.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('لسه مفيش صور — ضيف صور لشغلك القديم عشان العملاء يثقوا فيك.',
                      style: TextStyle(color: AppColors.gray, fontSize: 12)),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _portfolio.map((p) {
                    final url = _publicUrl((p['file_path'] ?? '') as String);
                    return Stack(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: url.isEmpty
                            ? Container(width: 92, height: 92, color: AppColors.paper,
                                child: const Icon(Icons.image_outlined, color: AppColors.gray))
                            : Image.network(url, width: 92, height: 92, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                    width: 92, height: 92, color: AppColors.paper,
                                    child: const Icon(Icons.broken_image_outlined, color: AppColors.gray))),
                      ),
                      Positioned(
                        top: 0, left: 0,
                        child: IconButton(
                          iconSize: 16,
                          onPressed: () => _run(() => api.providerPortfolioRemove(p['id'] as String)),
                          icon: const Icon(Icons.close),
                        ),
                      ),
                    ]);
                  }).toList(),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('نطاق العمل', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(_headline.isEmpty ? 'محددش وصف مهني' : _headline,
                  style: const TextStyle(color: AppColors.gray, fontSize: 13)),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ProviderRegisterScreen(onDone: _load, edit: true))),
                child: const Text('تعديل بياناتي ونطاقي'),
              ),
            ]),
          ),
          const SizedBox(height: 14),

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
          const SizedBox(height: 10),
          Text(AppConfig.hasBackend
                ? (AppMode.versionLabel ?? 'شغل البلد')
                : (AppMode.versionLabel == null
                    ? 'نسخة تجريبية بدون سيرفر'
                    : 'نسخة ${AppMode.version} — بدون سيرفر'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.gray, fontSize: 11)),
        ],
      ),
    );
  }

  // ---------------- helpers ----------------
  String _publicUrl(String path) {
    if (path.isEmpty) return '';
    if (path.startsWith('http')) return path;
    final base = AppConfig.supabaseUrl;
    if (base.isEmpty) return '';
    return '$base/storage/v1/object/public/svc-local-media/$path';
  }

  Widget _hourRow(Map<String, dynamic> h) {
    final weekday = (h['weekday'] as num?)?.toInt() ?? 0;
    final isOff = h['is_off'] == true;
    final from = (h['from_time'] ?? h['from'] ?? '09:00:00').toString().substring(0, 5);
    final to = (h['to_time'] ?? h['to'] ?? '21:00:00').toString().substring(0, 5);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 54, child: Text(_dayName(weekday), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
        Expanded(
          child: Text(isOff ? 'مقفول' : '$from — $to',
              style: TextStyle(color: isOff ? AppColors.orange : AppColors.gray, fontSize: 12)),
        ),
        Switch(
          value: !isOff,
          activeColor: AppColors.orange,
          onChanged: (v) => setState(() => h['is_off'] = !v),
        ),
      ]),
    );
  }

  String _dayName(int w) {
    const names = ['الأحد', 'الاتنين', 'التلات', 'الأربع', 'الخميس', 'الجمعة', 'السبت'];
    return (w >= 0 && w < names.length) ? names[w] : 'يوم';
  }

  Future<void> _saveHours() async {
    final payload = _hours.map((h) {
      final from = (h['from_time'] ?? h['from'] ?? '09:00:00').toString();
      final to = (h['to_time'] ?? h['to'] ?? '21:00:00').toString();
      return {
        'weekday': h['weekday'],
        'from': from.length >= 5 ? from : '09:00:00',
        'to': to.length >= 5 ? to : '21:00:00',
        'is_off': h['is_off'] == true,
      };
    }).toList();
    await _run(() => api.providerSetAvailability(hours: payload));
  }

  Future<void> _travelFeeDialog() async {
    final c = TextEditingController(text: _travelFee.toStringAsFixed(0));
    final v = await showDialog<num>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('رسوم الانتقال'),
        content: TextField(controller: c, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'بالجنيه')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, num.tryParse(c.text)), child: const Text('حفظ')),
        ],
      ),
    );
    if (v == null) return;
    setState(() => _travelFee = v);
    await _run(() => api.providerSetAvailability(travelFee: v));
  }

  Future<void> _addPortfolio() async {
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70, maxWidth: 1600);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final ext = picked.name.split('.').last.toLowerCase();
      final path = await api.uploadPublicPhoto(ext.isEmpty ? 'jpg' : ext, bytes);
      await api.providerPortfolioAdd(path);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> _jobDetail(Map<String, dynamic> j) async {
    final id = (j['id'] ?? '') as String;
    if (id.isEmpty) return;
    try {
      final d = await api.jobDetail(id);
      if (!mounted) return;
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(shrinkWrap: true, children: [
            Text('${j['code'] ?? 'شغلانة'}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 4),
            Text('${j['service_name'] ?? ''}${(j['resident_name'] ?? '') == '' ? '' : ' · ${j['resident_name']}'}',
                style: const TextStyle(color: AppColors.gray, fontSize: 12)),
            const SizedBox(height: 10),
            if ((j['final_price'] ?? j['agreed_price']) != null)
              _commissionLine(j, (j['final_price'] ?? j['agreed_price']) as num, big: true),
            const SizedBox(height: 10),
            const Text('مراحل الشغلانة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 4),
            ...((d['events'] as List?) ?? const []).map((e) {
              final ev = (e as Map).cast<String, dynamic>();
              return ListTile(
                dense: true,
                title: Text(_statusAr(ev['status'] as String?)),
                subtitle: Text('${ev['note'] ?? ''}'),
                trailing: Text(_date(ev['created_at']), style: const TextStyle(fontSize: 11, color: AppColors.gray)),
              );
            }),
          ]),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> _collectionDialog(Map<String, dynamic> j) async {
    final amount = TextEditingController();
    final ref = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('تسجيل تحصيل العمولة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: amount, keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: 'المبلغ المحصّل')),
          const SizedBox(height: 8),
          TextField(controller: ref, decoration: const InputDecoration(hintText: 'مرجع التحويل (اختياري)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('إرسال للمراجعة')),
        ],
      ),
    );
    if (ok != true) return;
    final v = num.tryParse(amount.text.trim());
    if (v == null) return;
    await _run(() => api.collectionSubmit(
          (j['id'] ?? '') as String,
          v,
          'cash',
          reference: ref.text.trim().isEmpty ? null : ref.text.trim(),
        ));
  }

  Future<void> _quoteDialog(String orderId) async {
    final c = TextEditingController();
    final note = TextEditingController();
    final v = await showDialog<num>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('عرض السعر'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: c, keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: 'أقل مبلغ 150 ج')),
          const SizedBox(height: 8),
          TextField(controller: note, decoration: const InputDecoration(hintText: 'ملاحظة (اختياري)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, num.tryParse(c.text)), child: const Text('ابعت')),
        ],
      ),
    );
    if (v == null) return;
    await _run(() => api.submitQuote(orderId, v, note: note.text.trim().isEmpty ? null : note.text.trim()));
  }

  String _quoteStatusAr(String? s) {
    switch (s) {
      case 'sent': return 'مستني رد العميل';
      case 'countered': return 'العميل رد بسعر تاني';
      case 'accepted': return 'اتقبل';
      case 'rejected': return 'مترفض';
      case 'withdrawn': return 'مسحوب';
      case 'expired': return 'انتهت مدته';
      default: return (s == null || s.isEmpty) ? '—' : 'قيد المتابعة';
    }
  }

  Future<void> _withdrawDialog(String quoteId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('سحب العرض'),
        content: const Text('لو سحبت عرضك مش هتقدر ترجّعه، والعميل مش هيشوفه تاني. تحب تكمل؟',
            style: TextStyle(height: 1.7)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('اسحب العرض')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => api.withdrawQuote(quoteId));
  }

  Future<void> _doneDialog(String orderId, {num? agreed}) async {
    final fin = TextEditingController(text: agreed != null ? agreed.toStringAsFixed(0) : '');
    final coll = TextEditingController();
    var method = 'cash';
    const methods = {
      'cash': 'كاش',
      'instapay': 'إنستاباي',
      'vodafone_cash': 'فودافون كاش',
      'bank': 'تحويل بنكي',
    };
    final res = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('خلّصت الشغلانة'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: fin,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'السعر النهائي (ج)')),
              const SizedBox(height: 10),
              TextField(
                  controller: coll,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'المبلغ اللي حصّلته فعلًا (ج)',
                      helperText: 'العمولة ١٠٪ من السعر المتفق عليه — والمبلغ ده بنسجّله للمراجعة')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(labelText: 'طريقة الدفع'),
                items: [
                  for (final e in methods.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setSt(() => method = v ?? 'cash'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, {
                      'final': num.tryParse(fin.text.trim()),
                      'collected': num.tryParse(coll.text.trim()),
                      'method': method,
                    }),
                child: const Text('تم')),
          ],
        ),
      ),
    );
    final v = res?['final'] as num?;
    if (v == null || v <= 0) return;
    final c = res?['collected'] as num?;
    await _run(() => api.providerStatus(orderId, 'provider_done',
        finalPrice: v, collected: (c != null && c > 0) ? c : v, method: res?['method'] as String?));
  }

  Future<void> _run(Future<void> Function() fn) async {
    try {
      await fn();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  String _date(dynamic v) {
    final s = v?.toString();
    if (s == null || s.isEmpty) return '';
    final d = DateTime.tryParse(s)?.toLocal();
    if (d == null) return s;
    return '${d.day}/${d.month} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  void _commissionSheet(Map<String, dynamic> c) {
    final amount = (c['amount'] as num?) ?? 0;
    final commission = (c['commission_amount'] as num?) ?? 0;
    final rate = (c['rate'] as num?) ?? 0;
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('تفاصيل العمولة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          const SizedBox(height: 14),
          _row('المبلغ المحصّل المؤكد', '${amount.toStringAsFixed(2)} ج'),
          _row('نسبة العمولة', '${(rate * 100).toStringAsFixed(0)}%'),
          _row('قيمة العمولة', '${commission.toStringAsFixed(2)} ج'),
          _row('صافي اللي بتستلمه', '${(amount - commission).toStringAsFixed(2)} ج'),
          _row('الحالة', _statusLabel(c['status'] as String?)),
          if (c['due_at'] != null) _row('مستحقة في', _date(c['due_at'])),
          const SizedBox(height: 10),
          const Text('العمولة بتتحسب على المبلغ اللي حصّلته فعلًا واتأكد من العميل، مش على السعر المتفق عليه.',
              style: TextStyle(color: AppColors.gray, fontSize: 12, height: 1.7)),
        ]),
      ),
    );
  }

  String _statusLabel(String? s) {
    switch (s) {
      case 'pending': return 'مستحقة';
      case 'collected': return 'اتحصّلت';
      case 'waived': return 'معفية';
      default: return s ?? '';
    }
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: const TextStyle(color: AppColors.gray, fontSize: 12)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
      );

  Widget _miniStat(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      );

  /// سطر العمولة اللي بيظهر تحت قيمة الشغلانة: النسبة والمبلغ والصافي.
  Widget _commissionLine(Map<String, dynamic> j, num price, {bool big = false}) {
    final comm = (j['commission_amount'] as num?) ?? 0;
    final net = price - comm;
    final pct = price > 0 ? (comm / price * 100) : 0;
    final collected = (j['commission_status'] ?? '') == 'collected';
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'عمولة التطبيق ${pct.toStringAsFixed(0)}% = ${comm.toStringAsFixed(2)} ج'
        ' — هتستلم ${net.toStringAsFixed(2)} ج'
        '${collected ? ' (العمولة اتحصّلت)' : ''}',
        style: TextStyle(
          color: AppColors.gray,
          fontSize: big ? 12.5 : 11.5,
          height: 1.6,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _statusChip(String? s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(20)),
        child: Text(_statusAr(s), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
      );

  Widget _collectionChip(String? s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: s == 'collected' ? const Color(0xFFE7F3EC) : AppColors.paper,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          s == 'collected' ? 'اتحصّلت' : (s == 'pending' ? 'بانتظار المراجعة' : 'قيد المتابعة'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: s == 'collected' ? AppColors.green : AppColors.gray,
          ),
        ),
      );

  String _statusAr(String? s) {
    switch (s) {
      case 'sent': return 'جديد';
      case 'quoted': return 'عرض مبعوت';
      case 'agreed': return 'اتفقنا';
      case 'on_way': return 'في الطريق';
      case 'started': return 'شغال';
      case 'provider_done': return 'مستني تأكيد العميل';
      case 'completed': return 'خلص';
      case 'cancelled': return 'ملغي';
      case 'disputed': return 'عليه نزاع';
      default: return (s == null || s.isEmpty) ? '—' : 'قيد المتابعة';
    }
  }
}

/// تسجيل ملف مزوّد جديد أو تعديل النطاق والتخصصات
class ProviderRegisterScreen extends StatefulWidget {
  final VoidCallback onDone;
  final bool edit;
  const ProviderRegisterScreen({required this.onDone, this.edit = false});
  @override
  State<ProviderRegisterScreen> createState() => ProviderRegisterScreenState();
}

class ProviderRegisterScreenState extends State<ProviderRegisterScreen> {
  final _headline = TextEditingController();
  final _bio = TextEditingController();
  final _years = TextEditingController(text: '0');
  final _fee = TextEditingController(text: '0');
  final Set<String> _services = {};
  final Set<String> _villages = {};
  String? _categoryId;
  List<Map<String, dynamic>> _cats = [];
  List<Map<String, dynamic>> _places = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final cats = await api.catalogFull();
      final places = await api.places();
      if (!mounted) return;
      setState(() {
        _cats = cats.where((c) => (c['status'] ?? 'active') == 'active').toList();
        _places = places;
        // نبدأ بقسم فيه خدمات فعلًا — القسم الأب بيظهر فاضي ويلخبط المزوّد.
        final withServices = _cats.where((c) => (((c['services'] as List?) ?? const [])).isNotEmpty);
        _categoryId ??= withServices.isNotEmpty
            ? withServices.first['id'] as String?
            : (_cats.isNotEmpty ? _cats.first['id'] as String? : null);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: SkeletonList(count: 4));
    final cat = _cats.firstWhere((c) => c['id'] == _categoryId, orElse: () => _cats.isNotEmpty ? _cats.first : <String, dynamic>{});
    final services = ((cat['services'] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
    final villages = <Map<String, dynamic>>[];
    for (final g in _places) {
      for (final a in ((g['areas'] as List?) ?? const [])) {
        for (final v in (((a as Map)['villages'] as List?) ?? const [])) {
          final m = (v as Map).cast<String, dynamic>();
          if (m['id'] != null) villages.add(m);
        }
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.edit ? 'تعديل ملفي المهني' : 'سجّل كمزوّد خدمة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!widget.edit)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(14)),
              child: const Text('سجّل بياناتك مرة واحدة، وبعدها تستقبل طلبات من قريتك وتقدم عروض أسعار.',
                  style: TextStyle(fontSize: 13, height: 1.7)),
            ),
          const SizedBox(height: 14),
          const Text('القسم', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            value: _categoryId,
            items: _cats
                .map((c) => DropdownMenuItem<String>(
                      value: c['id'] as String,
                      child: Text('${c['name']}'),
                    ))
                .toList(),
            onChanged: (v) => setState(() { _categoryId = v; _services.clear(); }),
            decoration: const InputDecoration(hintText: 'اختار القسم'),
          ),
          const SizedBox(height: 14),
          const Text('وصف مهني قصير', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          TextField(controller: _headline, decoration: const InputDecoration(hintText: 'مثال: سباكة وتركيب سخانات')),
          const SizedBox(height: 14),
          const Text('نبذة', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          TextField(controller: _bio, maxLines: 3, decoration: const InputDecoration(hintText: 'شغلك، خبرتك، الضمان اللي بتقدمه')),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('سنين الخبرة', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                TextField(controller: _years, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: '0')),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('رسوم الانتقال', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                TextField(controller: _fee, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: '0')),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          const Text('الخدمات اللي بتقدمها', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          if (services.isEmpty)
            const Text('القسم ده لسه مفيهوش خدمات', style: TextStyle(color: AppColors.gray, fontSize: 12))
          else
            Wrap(spacing: 8, runSpacing: 8, children: services.map((s) {
              final id = s['id'] as String;
              final on = _services.contains(id);
              return FilterChip(
                label: Text('${s['name']}'),
                selected: on,
                onSelected: (v) => setState(() => v ? _services.add(id) : _services.remove(id)),
              );
            }).toList()),
          const SizedBox(height: 16),
          const Text('القرى اللي بتشتغل فيها', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          if (villages.isEmpty)
            const Text('مفيش قرى متاحة', style: TextStyle(color: AppColors.gray, fontSize: 12))
          else
            Wrap(spacing: 8, runSpacing: 8, children: villages.take(40).map((v) {
              final id = v['id'] as String;
              final on = _villages.contains(id);
              return FilterChip(
                label: Text('${v['name_ar'] ?? v['name'] ?? ''}'),
                selected: on,
                onSelected: (b) => setState(() => b ? _villages.add(id) : _villages.remove(id)),
              );
            }).toList()),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Color(0xFF9B3417), fontSize: 13)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(widget.edit ? 'حفظ التعديلات' : 'سجّل'),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (_categoryId == null || _headline.text.trim().isEmpty) {
      setState(() => _error = 'اختار القسم واكتب وصف مهني.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      await api.registerProvider(
        categoryId: _categoryId!,
        headline: _headline.text.trim(),
        years: int.tryParse(_years.text.trim()) ?? 0,
        bio: _bio.text.trim().isEmpty ? null : _bio.text.trim(),
        serviceIds: _services.toList(),
        villageIds: _villages.toList(),
        travelFee: num.tryParse(_fee.text.trim()) ?? 0,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('تم التسجيل. ملفك مستني موافقة الإدارة قبل ما يظهر للناس.')));
      widget.onDone();
      Navigator.of(context).pop();
    } catch (e) {
      setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
