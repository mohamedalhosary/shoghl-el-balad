import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';

class CreateOrderScreen extends StatefulWidget {
  final String providerId;
  final String providerName;
  final String serviceId;
  final String serviceName;
  const CreateOrderScreen({
    super.key,
    required this.providerId,
    required this.providerName,
    required this.serviceId,
    required this.serviceName,
  });
  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  final _desc = TextEditingController();
  final _addr = TextEditingController();
  final _est = TextEditingController();
  bool _busy = false;
  String? _error;
  bool _info = false;

  Future<void> _submit() async {
    setState(() { _busy = true; _error = null; });
    try {
      final o = await api.createOrder(
        serviceId: widget.serviceId,
        description: _desc.text,
        address: _addr.text,
        estimate: num.tryParse(_est.text),
        targets: [widget.providerId],
        mode: 'direct',
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: o['id'] as String, orderCode: o['code'] as String?)),
      );
    } catch (e) {
      final msg = friendlyError(e);
      setState(() { _error = msg; _info = isBusinessMessage(msg); });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('اطلب خدمة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              const Icon(Icons.engineering, color: AppColors.navy),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.providerName, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(widget.serviceName, style: const TextStyle(color: AppColors.gray, fontSize: 12)),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          const Text('وصف الشغل', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(controller: _desc, maxLines: 4, decoration: const InputDecoration(hintText: 'اكتب المشكلة أو الشغل اللي محتاجه')),
          const SizedBox(height: 14),
          const Text('العنوان', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(controller: _addr, decoration: const InputDecoration(hintText: 'الشارع / علامة مميزة')),
          const SizedBox(height: 14),
          const Text('المبلغ المتوقع (اختياري)', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(controller: _est, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'الحد الأدنى 150 ج')),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _info ? const Color(0xFFFFF7E6) : const Color(0xFFFFF1EC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _info ? const Color(0xFFF0DCA8) : const Color(0xFFF3C7B6)),
              ),
              child: Text(
                _error!,
                style: TextStyle(
                  color: _info ? const Color(0xFF7A5B12) : const Color(0xFF9B3417),
                  fontSize: 13,
                  height: 1.7,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('ابعت الطلب'),
          ),
          const SizedBox(height: 10),
          const Text('الدفع بيتم مباشرة للمزوّد — التطبيق بيصدر إيصال رقمي بعد الإتمام',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.gray, fontSize: 12)),
        ],
      ),
    );
  }
}

class OrderDetailScreen extends StatefulWidget {
  final String orderId;
  final String? orderCode;
  const OrderDetailScreen({super.key, required this.orderId, this.orderCode});
  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Map<String, dynamic>? _d;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await api.orderDetail(widget.orderId);
      if (mounted) setState(() => _d = d);
    } catch (_) {}
  }

  Map<String, dynamic> get _order {
    final d = _d ?? <String, dynamic>{};
    return (d['order'] as Map?)?.cast<String, dynamic>() ?? d;
  }

  List<Map<String, dynamic>> get _quotes =>
      ((_d?['quotes'] as List?) ?? []).map((e) => (e as Map).cast<String, dynamic>()).toList();

  Map<String, dynamic>? get _receipt => (_order['receipt'] as Map?)?.cast<String, dynamic>();

  Future<void> _run(Future<void> Function() fn) async {
    setState(() => _busy = true);
    try {
      await fn();
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _statusAr {
    switch (_order['status']) {
      case 'sent': return 'مستني عروض';
      case 'quoted': return 'وصل عروض';
      case 'agreed': return 'اتفقنا على السعر';
      case 'on_way': return 'المزوّد في الطريق';
      case 'started': return 'الشغل بدأ';
      case 'provider_done': return 'المزوّد خلّص';
      case 'completed': return 'تم الإتمام';
      case 'cancelled': return 'ملغي';
      default: return '${_order['status']}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    final status = o['status'];
    return Scaffold(
      appBar: AppBar(title: Text('طلب ${widget.orderCode ?? o['code'] ?? ''}')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(20)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_statusAr, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                const SizedBox(height: 6),
                Text('${o['service'] ?? ''} · ${o['description'] ?? ''}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
                if (o['agreed'] != null || o['agreed_price'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('السعر المتفق عليه: ${o['agreed'] ?? o['agreed_price']} ج',
                        style: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w800)),
                  ),
              ]),
            ),
            const SizedBox(height: 16),
            const Text('العروض', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            if (_quotes.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('لسه مفيش عروض — المزوّد بيرد في مدة أقصاها 15 دقيقة',
                    style: TextStyle(color: AppColors.gray, fontSize: 12)),
              ),
            ..._quotes.map((q) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${q['provider_name'] ?? q['provider'] ?? 'مزوّد'}',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${q['note'] ?? ''}', style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                        Text('${q['price']} ج', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      ]),
                    ),
                    if (status == 'sent' || status == 'quoted')
                      Row(children: [
                        OutlinedButton(
                          onPressed: _busy ? null : () => _counterDialog(q['id'] as String, (q['price'] as num?) ?? 0),
                          child: const Text('فاوض'),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(78, 40)),
                          onPressed: _busy
                              ? null
                              : () => _run(() => api.respondCounter(q['id'] as String, 'accept', price: (q['price'] as num?) ?? 0)),
                          child: const Text('اتفق'),
                        ),
                      ]),
                  ]),
                )),
            if (status == 'agreed' || status == 'provider_done')
              FilledButton(
                onPressed: _busy ? null : () => _run(() => api.confirmCompletion(widget.orderId)),
                child: const Text('أكد إتمام الخدمة'),
              ),
            if (_receipt != null) ...[
              const SizedBox(height: 18),
              const Text('الإيصال', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('رقم الإيصال: ${_receipt!['receipt_no']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('المبلغ: ${_receipt!['amount']} ج'),
                  Text('العمولة: ${((_receipt!['commission_rate'] as num) * 100).toStringAsFixed(0)}% = ${_receipt!['commission_amount'] ?? _receipt!['commission']} ج',
                      style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                  const Text('الدفع تم مباشرة للمزوّد', style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                ]),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Future<void> _counterDialog(String quoteId, num current) async {
    final c = TextEditingController(text: current.toString());
    final v = await showDialog<num>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('عرضك للسعر'),
        content: TextField(controller: c, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'أقل مبلغ 150 ج')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, num.tryParse(c.text)), child: const Text('ابعت')),
        ],
      ),
    );
    if (v == null) return;
    await _run(() => api.counterOffer(quoteId, v));
  }
}

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});
  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    api.myOrders().then((v) {
      if (mounted) setState(() { _items = v; _loading = false; });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('طلباتي')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('لسه مفيش طلبات', style: TextStyle(color: AppColors.gray)))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final o = _items[i];
                    return InkWell(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => OrderDetailScreen(orderId: o['id'] as String, orderCode: o['code'] as String?),
                      )),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${o['code'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                              Text('${o['service'] ?? ''} · ${o['description'] ?? ''}',
                                  maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                            ]),
                          ),
                          Chip(label: Text('${o['status']}', style: const TextStyle(fontSize: 11)), backgroundColor: AppColors.paper),
                        ]),
                      ),
                    );
                  },
                ),
    );
  }
}
