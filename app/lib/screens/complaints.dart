import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';
import '../ui/states.dart';

/// الشكاوى والنزاعات: كل شكوى فتحتها وحالتها.
class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({super.key});

  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await api.myDisputes();
      if (!mounted) return;
      setState(() { _items = rows; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _loading = false; });
    }
  }

  String _statusAr(String? s) {
    switch (s) {
      case 'open':
        return 'مفتوحة — بانتظار المراجعة';
      case 'resolved':
        return 'اتحلت';
      case 'rejected':
        return 'مرفوضة';
      default:
        return (s == null || s.isEmpty) ? '—' : 'قيد المتابعة';
    }
  }

  Color _statusColor(String? s) {
    if (s == 'resolved') return const Color(0xFF2E7D32);
    if (s == 'rejected') return AppColors.gray;
    return AppColors.orange;
  }

  String _date(dynamic v) {
    final dt = DateTime.tryParse(v?.toString() ?? '')?.toLocal();
    if (dt == null) return '';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('شكاوى ونزاعات')),
      body: _loading
          ? const SkeletonList(count: 4)
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _items.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: const [
                            SizedBox(height: 60),
                            Icon(Icons.verified_outlined, size: 44, color: AppColors.gray),
                            SizedBox(height: 12),
                            Text('مفيش شكاوى. لو حصلت مشكلة في أي شغلانة، افتح شكوى من صفحة الطلب.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.gray, height: 1.7)),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _items.length,
                          itemBuilder: (_, i) {
                            final d = _items[i];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                              child: InkWell(
                                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => DisputeDetailScreen(dispute: d))),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  const Icon(Icons.report_problem_outlined, size: 18, color: AppColors.orange),
                                  const SizedBox(width: 6),
                                  Text(_date(d['created_at']),
                                      style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                                  const Spacer(),
                                  Text(_statusAr(d['status'] as String?),
                                      style: TextStyle(
                                          color: _statusColor(d['status'] as String?),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700)),
                                ]),
                                const SizedBox(height: 8),
                                Text('${d['reason'] ?? ''}', style: const TextStyle(height: 1.7)),
                                if (d['decision'] != null) ...[
                                  const SizedBox(height: 6),
                                  Text('قرار الإدارة: ${d['decision']}',
                                      style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                                ],
                                const SizedBox(height: 6),
                                const Text('اضغط للتفاصيل ›',
                                    style: TextStyle(color: AppColors.orange, fontSize: 11)),
                              ]),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}


/// تفاصيل الشكوى: السبب والحالة والقرار وسجل زمني.
class DisputeDetailScreen extends StatelessWidget {
  final Map<String, dynamic> dispute;
  const DisputeDetailScreen({super.key, required this.dispute});

  String _dt(dynamic v) {
    final dt = DateTime.tryParse(v?.toString() ?? '')?.toLocal();
    if (dt == null) return '';
    return '${dt.day}/${dt.month}/${dt.year} — ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String _statusAr(String? s) {
    switch (s) {
      case 'open':
        return 'مفتوحة — بانتظار المراجعة';
      case 'resolved':
        return 'اتحلت';
      case 'rejected':
        return 'مرفوضة';
      default:
        return s ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = dispute;
    final timeline = <(String, String, String)>[
      ('فتح الشكوى', _dt(d['created_at']), d['reason']?.toString() ?? ''),
      if (d['decided_at'] != null)
        ('قرار الإدارة', _dt(d['decided_at']), d['decision']?.toString() ?? 'اتخذت الإدارة قرارها'),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('تفاصيل الشكوى')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_statusAr(d['status'] as String?),
                  style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('رقم الطلب: ${d['order_id']?.toString().substring(0, 8) ?? ''}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
              if (d['resolution_amount'] != null)
                Text('مبلغ التسوية: ${d['resolution_amount']} ج',
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 16),
          const Text('السجل الزمني', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 8),
          ...timeline.map((t) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.$1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  Text(t.$2, style: const TextStyle(color: AppColors.gray, fontSize: 11)),
                  if (t.$3.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(t.$3, style: const TextStyle(height: 1.7, fontSize: 12)),
                    ),
                ]),
              )),
          const SizedBox(height: 10),
          const Text('السجل محفوظ ومش بيتحذف. لو عندك إضافة، ابعتها من محادثة الطلب.',
              style: TextStyle(color: AppColors.gray, fontSize: 12, height: 1.7)),
        ],
      ),
    );
  }
}
