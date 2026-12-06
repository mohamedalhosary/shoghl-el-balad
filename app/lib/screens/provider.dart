import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';

class ProviderHomeScreen extends StatefulWidget {
  const ProviderHomeScreen({super.key});
  @override
  State<ProviderHomeScreen> createState() => _ProviderHomeScreenState();
}

class _ProviderHomeScreenState extends State<ProviderHomeScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _earnings = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final o = await api.providerOrders();
      final e = await api.providerEarnings();
      if (!mounted) return;
      setState(() { _orders = o; _earnings = e; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('وضع المزوّد'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppColors.navy,
          indicatorColor: AppColors.orange,
          tabs: const [Tab(text: 'الطلبات'), Tab(text: 'عروضي'), Tab(text: 'أرباحي')],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabs,
              children: [
                _ordersList(context),
                _quotesList(context),
                _earningsList(context),
              ],
            ),
    );
  }

  Widget _ordersList(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('طلبات في قسمك', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            ..._orders.map((o) {
              final status = o['status'];
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text('${o['code']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      const Spacer(),
                      Chip(
                        label: Text(_statusAr(status as String?), style: const TextStyle(fontSize: 11)),
                        backgroundColor: AppColors.paper,
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text('${o['service'] ?? ''} · ${o['description'] ?? ''}',
                        style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                    if (o['village'] != null)
                      Text('${o['village']}', style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      if (status == 'sent' || status == 'quoted')
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(120, 40)),
                          onPressed: () => _quoteDialog(o['id'] as String),
                          child: const Text('ابعت عرض سعر'),
                        ),
                      if (status == 'agreed')
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(120, 40)),
                          onPressed: () => _run(() => api.providerStatus(o['id'] as String, 'on_way')),
                          child: const Text('في الطريق'),
                        ),
                      if (status == 'on_way')
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(120, 40)),
                          onPressed: () => _run(() => api.providerStatus(o['id'] as String, 'started')),
                          child: const Text('بدأت الشغل'),
                        ),
                      if (status == 'started')
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(140, 40)),
                          onPressed: () => _doneDialog(o['id'] as String),
                          child: const Text('خلصت — السعر النهائي'),
                        ),
                    ]),
                  ],
                ),
              );
            }),
          ],
        ),
      );

  Widget _quotesList(BuildContext context) {
    final quoted = _orders.where((o) => o['status'] == 'quoted').toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (quoted.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text('مفيش عروض مبعوتة', style: TextStyle(color: AppColors.gray)),
          ),
        ...quoted.map((o) => ListTile(
              tileColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: Text('${o['code']} · ${o['description'] ?? ''}'),
              subtitle: Text('السعر: ${o['price'] ?? o['estimate'] ?? '-'} ج'),
              trailing: const Icon(Icons.chevron_left),
            )),
      ],
    );
  }

  Widget _earningsList(BuildContext context) {
    final total = _earnings.fold<num>(0, (s, e) => s + ((e['amount'] as num?) ?? 0));
    final net = _earnings.fold<num>(0, (s, e) => s + ((e['net'] as num?) ?? 0));
    final commission = _earnings.fold<num>(0, (s, e) => s + (((e['commission_amount'] as num?) ?? 0)));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('صافي أرباحك (توثيق)', style: TextStyle(color: Colors.white70, fontSize: 12)),
            Text('${net.toStringAsFixed(2)} ج',
                style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('إجمالي الشغل: ${total.toStringAsFixed(2)} ج · عمولة التطبيق: ${commission.toStringAsFixed(2)} ج',
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        ),
        const SizedBox(height: 14),
        const Text('الإيصالات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 8),
        ..._earnings.map((e) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${e['receipt_no']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('عمولة ${((((e['commission_rate'] as num?) ?? 0) * 100)).toStringAsFixed(0)}% = ${e['commission_amount']} ج',
                        style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                  ]),
                ),
                Text('${e['amount']} ج', style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
            )),
      ],
    );
  }

  Future<void> _run(Future<void> Function() fn) async {
    try {
      await fn();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('ApiException: ', ''))),
      );
    }
  }

  Future<void> _quoteDialog(String orderId) async {
    final c = TextEditingController();
    final v = await showDialog<num>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('عرض السعر'),
        content: TextField(controller: c, keyboardType: TextInputType.number,
            decoration: const InputDecoration(hintText: 'أقل مبلغ 150 ج')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, num.tryParse(c.text)), child: const Text('ابعت')),
        ],
      ),
    );
    if (v == null) return;
    await _run(() => api.submitQuote(orderId, v));
  }

  Future<void> _doneDialog(String orderId) async {
    final c = TextEditingController();
    final v = await showDialog<num>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('السعر النهائي'),
        content: TextField(controller: c, keyboardType: TextInputType.number,
            decoration: const InputDecoration(hintText: 'المبلغ اللي اتدفع')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, num.tryParse(c.text)), child: const Text('تم')),
        ],
      ),
    );
    if (v == null) return;
    await _run(() => api.providerStatus(orderId, 'provider_done', finalPrice: v));
  }

  String _statusAr(String? s) {
    switch (s) {
      case 'sent': return 'جديد';
      case 'quoted': return 'عرض مبعوت';
      case 'agreed': return 'اتفقنا';
      case 'on_way': return 'في الطريق';
      case 'started': return 'شغال';
      case 'provider_done': return 'مستني تأكيد';
      case 'completed': return 'خلص';
      default: return s ?? '';
    }
  }
}
