import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  Map<String, dynamic>? _overview;
  List<Map<String, dynamic>> _pending = [];
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _cats = [];
  Map<String, dynamic>? _settings;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final ov = await api.adminOverview();
      final pend = await api.adminProviders();
      final orders = await api.adminOrders();
      final cats = await api.adminCategories();
      final st = await api.adminSettings();
      if (!mounted) return;
      setState(() {
        _overview = ov; _pending = pend; _orders = orders; _cats = cats; _settings = st; _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('ApiException: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('لوحة الإدارة')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text('نظرة عامة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    _stat('مزوّدين مستنيين', '${_overview?['providers_pending'] ?? 0}'),
                    _stat('مزوّدين معتمدين', '${_overview?['providers_approved'] ?? 0}'),
                    _stat('طلبات مفتوحة', '${_overview?['orders_open'] ?? 0}'),
                    _stat('إيصالات', '${_overview?['receipts_issued'] ?? 0}'),
                    _stat('عمولة الشهر', '${_overview?['commission_month'] ?? 0} ج'),
                    _stat('مستخدمين', '${_overview?['users_total'] ?? 0}'),
                  ]),
                  const SizedBox(height: 20),
                  const Text('طلبات اعتماد المزوّدين', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 8),
                  if (_pending.isEmpty) const Text('مفيش طلبات اعتماد', style: TextStyle(color: AppColors.gray)),
                  ..._pending.map((p) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('${p['service'] ?? ''} · ${p['village'] ?? ''}',
                                  style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                            ]),
                          ),
                          TextButton(
                            onPressed: () => _review(p['id'] as String, 'rejected'),
                            child: const Text('رفض', style: TextStyle(color: Colors.red)),
                          ),
                          const SizedBox(width: 4),
                          FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
                            onPressed: () => _review(p['id'] as String, 'approved'),
                            child: const Text('اعتماد'),
                          ),
                        ]),
                      )),
                  const SizedBox(height: 20),
                  const Text('آخر الطلبات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 8),
                  ..._orders.take(10).map((o) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                        child: Row(children: [
                          Text('${o['code'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(width: 8),
                          Expanded(child: Text('${o['service'] ?? ''}', style: const TextStyle(color: AppColors.gray, fontSize: 12))),
                          Text('${o['agreed_price'] ?? o['agreed'] ?? '-'} ج', style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(width: 8),
                          Chip(label: Text('${o['status']}', style: const TextStyle(fontSize: 10)), backgroundColor: AppColors.paper),
                        ]),
                      )),
                  const SizedBox(height: 20),
                  const Text('الإعدادات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                    child: Column(children: [
                      _settingRow('نسبة العمولة الحالية', '${(((_settings?['commission_rate'] as num?) ?? 0) * 100).toStringAsFixed(0)}%'),
                      _settingRow('النسبة بعد 3 شهور', '${(((_settings?['commission_rate_after'] as num?) ?? 0) * 100).toStringAsFixed(0)}%'),
                      _settingRow('أقل مبلغ للطلب', '${_settings?['min_order_amount'] ?? 150} ج'),
                      _settingRow('الداتا التجريبية', (_settings?['hide_test_data'] == true) ? 'مخفية' : 'ظاهرة'),
                      const SizedBox(height: 10),
                      FilledButton.tonal(
                        onPressed: () async {
                          await api.adminSettingsSet({'hide_test_data': !(_settings?['hide_test_data'] == true)});
                          await _load();
                        },
                        child: const Text('اقفل / افتح الداتا التجريبية'),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  const Text('الأقسام', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 8),
                  ..._cats.map((c) {
                    final active = c['status'] == 'active';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                      child: Row(children: [
                        Expanded(child: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                        Switch(
                          value: active,
                          activeColor: AppColors.orange,
                          onChanged: (v) async {
                            await api.adminCategorySave(c['id'] as String, v ? 'active' : 'coming_soon');
                            await _load();
                          },
                        ),
                      ]),
                    );
                  }),
                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }

  Future<void> _review(String id, String status) async {
    try {
      await api.adminProviderReview(id, status);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('ApiException: ', ''))),
      );
    }
  }

  Widget _stat(String label, String value) => Container(
        width: 150,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          Text(label, style: const TextStyle(color: AppColors.gray, fontSize: 11)),
        ]),
      );

  Widget _settingRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k, style: const TextStyle(color: AppColors.gray, fontSize: 13)),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      );
}
