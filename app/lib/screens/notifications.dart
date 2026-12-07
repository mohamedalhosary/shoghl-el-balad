import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';
import '../ui/states.dart';
import 'orders.dart';

/// الإشعارات: قايمة واحدة للعميل والمزوّد، مع تعليم كمقروء وفتح الطلب المرتبط.
class NotificationsScreen extends StatefulWidget {
  /// العميل يقدر يفتح الطلب من الإشعار؛ المزوّد بيفتحه من «طلباتي».
  final bool openOrders;
  const NotificationsScreen({super.key, this.openOrders = true});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rows = await api.notifications();
      if (!mounted) return;
      setState(() { _items = rows; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _loading = false; });
    }
  }

  int get _unread => _items.where((n) => n['read_at'] == null).length;

  Future<void> _readAll() async {
    try {
      await api.markNotificationsRead();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  String _when(dynamic v) {
    final dt = DateTime.tryParse(v?.toString() ?? '')?.toLocal();
    if (dt == null) return '';
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final ampm = dt.hour >= 12 ? 'م' : 'ص';
    return '${dt.day}/${dt.month} — $h:${dt.minute.toString().padLeft(2, '0')} $ampm';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_unread > 0 ? 'الإشعارات ($_unread)' : 'الإشعارات'),
        actions: [
          if (_unread > 0)
            TextButton(
              onPressed: _readAll,
              child: const Text('علّم الكل كمقروء'),
            ),
        ],
      ),
      body: _loading
          ? const SkeletonList(count: 5)
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _items.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: const [
                            SizedBox(height: 60),
                            Icon(Icons.notifications_none, size: 44, color: AppColors.gray),
                            SizedBox(height: 12),
                            Text('لسه مفيش إشعارات. أول ما يوصل عرض على طلبك، أو رسالة، أو تحديث، هتلاقيه هنا.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.gray, height: 1.7)),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final n = _items[i];
                            final unread = n['read_at'] == null;
                            final orderId = n['order_id']?.toString();
                            return InkWell(
                              onTap: () async {
                                try {
                                  if (unread) await api.markNotificationsRead(id: n['id'] as String);
                                } catch (_) {}
                                if (!mounted) return;
                                if (widget.openOrders && orderId != null && orderId.isNotEmpty) {
                                  await Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => OrderDetailScreen(orderId: orderId),
                                  ));
                                }
                                _load();
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: unread ? const Color(0xFFFFF6EE) : Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: unread ? const Color(0xFFF3D9C6) : const Color(0xFFEDEFE7)),
                                ),
                                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Icon(
                                      unread ? Icons.notifications_active : Icons.notifications_none,
                                      size: 18,
                                      color: unread ? AppColors.orange : AppColors.gray),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text('${n['title'] ?? ''}',
                                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                      if ('${n['body'] ?? ''}'.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 3),
                                          child: Text('${n['body']}',
                                              style: const TextStyle(
                                                  color: AppColors.gray, fontSize: 12, height: 1.6)),
                                        ),
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(_when(n['created_at']),
                                            style: const TextStyle(color: AppColors.gray, fontSize: 10.5)),
                                      ),
                                    ]),
                                  ),
                                ]),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
