import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../data/api.dart';
import 'chat.dart';
import '../theme.dart';

class CreateOrderScreen extends StatefulWidget {
  final String providerId;
  final String providerName;
  final String serviceId;
  final String serviceName;
  final String? categoryId;
  const CreateOrderScreen({
    super.key,
    required this.providerId,
    required this.providerName,
    required this.serviceId,
    required this.serviceName,
    this.categoryId,
  });
  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  final _desc = TextEditingController();
  final _addr = TextEditingController();
  final _est = TextEditingController();
  final Map<String, TextEditingController> _answers = {};
  final List<XFile> _photos = [];
  final _picker = ImagePicker();
  List<Map<String, dynamic>> _fields = [];
  DateTime? _when;
  bool _busy = false;
  String? _error;
  bool _info = false;

  @override
  void initState() {
    super.initState();
    _loadFields();
  }

  /// أسئلة الخدمة الديناميكية من الكتالوج الكامل
  Future<void> _loadFields() async {
    try {
      final cats = await api.catalogFull();
      final fields = <Map<String, dynamic>>[];
      for (final c in cats) {
        final svcs = (c['services'] as List?) ?? const [];
        final hasService = svcs.any((s) => (s as Map)['id'] == widget.serviceId);
        if (!hasService && (widget.categoryId == null || c['id'] != widget.categoryId)) continue;
        final cf = (c['fields'] as List?) ?? const [];
        for (final f in cf) {
          final m = (f as Map).cast<String, dynamic>();
          if ((m['is_active'] ?? true) == false) continue;
          final sid = m['service_id'];
          if (sid != null && sid != widget.serviceId) continue;
          fields.add(m);
        }
      }
      fields.sort((a, b) => ((a['sort'] ?? 0) as num).compareTo((b['sort'] ?? 0) as num));
      if (!mounted) return;
      setState(() {
        _fields = fields;
        for (final f in fields) {
          _answers.putIfAbsent((f['code'] ?? '') as String, () => TextEditingController());
        }
      });
    } catch (_) {
      // الأسئلة اختيارية — لو فشلت القراءة نكمل بالوصف بس
    }
  }

  Future<void> _pickPhotos() async {
    try {
      final picked = await _picker.pickMultiImage(imageQuality: 70, maxWidth: 1600);
      if (picked.isEmpty) return;
      setState(() {
        for (final p in picked) {
          if (_photos.length >= 6) break;
          _photos.add(p);
        }
      });
    } catch (e) {
      setState(() { _error = 'مش قادر أفتح الصور. جرّب تاني.'; _info = true; });
    }
  }

  Future<void> _pickWhen() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
      helpText: 'يوم الخدمة',
      cancelText: 'إلغاء',
      confirmText: 'تمام',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 10, minute: 0));
    if (time == null) return;
    setState(() => _when = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _submit() async {
    if (_desc.text.trim().isEmpty) {
      setState(() { _error = 'اكتب تفاصيل الشغل الأول.'; _info = true; });
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      final o = await api.createOrder(
        serviceId: widget.serviceId,
        description: _desc.text.trim(),
        address: _addr.text.trim().isEmpty ? null : _addr.text.trim(),
        estimate: num.tryParse(_est.text.trim()),
        targets: [widget.providerId],
        mode: 'direct',
        scheduledAt: _when,
      );
      final orderId = o['id'] as String;

      // الصور: نرفعها بعد إنشاء الطلب ونسجلها
      for (final f in _photos) {
        try {
          final bytes = await f.readAsBytes();
          final ext = (f.name.split('.').last).toLowerCase();
          final path = await api.uploadOrderPhoto(orderId, ext.isEmpty ? 'jpg' : ext, bytes);
          await api.addOrderMedia(orderId, path, mime: 'image/jpeg', bytes: bytes.length);
        } catch (_) {
          // صورة فشلت مش توقف الطلب
        }
      }

      // إجابات الأسئلة الديناميكية
      final answers = <String, dynamic>{};
      for (final f in _fields) {
        final code = (f['code'] ?? '') as String;
        final v = _answers[code]?.text.trim() ?? '';
        if (v.isNotEmpty) answers[code] = (f['field_type'] == 'number') ? num.tryParse(v) ?? v : v;
      }
      if (answers.isNotEmpty) {
        try {
          await api.setOrderAnswers(orderId, answers);
        } catch (_) {}
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: orderId, orderCode: o['code'] as String?)),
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
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.providerName, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(widget.serviceName, style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                ]),
              ),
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
          const Text('الميعاد', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          InkWell(
            onTap: _pickWhen,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE3E7DC))),
              child: Row(children: [
                const Icon(Icons.event_outlined, color: AppColors.navy, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(_when == null ? 'في أقرب وقت' : _fmtWhen(_when!))),
                if (_when != null)
                  TextButton(onPressed: () => setState(() => _when = null), child: const Text('امسح')),
              ]),
            ),
          ),
          if (_fields.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text('تفاصيل الخدمة', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            ..._fields.map(_fieldInput),
          ],
          const SizedBox(height: 14),
          const Text('صور (اختياري — لحد 6)', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ..._photos.asMap().entries.map((e) => Container(
                  width: 74, height: 74,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE3E7DC))),
                  child: Stack(children: [
                    Center(child: Text('صورة ${e.key + 1}', style: const TextStyle(fontSize: 11, color: AppColors.gray))),
                    Positioned(
                      top: 0, left: 0,
                      child: IconButton(
                        iconSize: 16,
                        onPressed: () => setState(() => _photos.removeAt(e.key)),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ]),
                )),
            if (_photos.length < 6)
              InkWell(
                onTap: _pickPhotos,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 74, height: 74,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE3E7DC))),
                  child: const Icon(Icons.add_a_photo_outlined, color: AppColors.navy),
                ),
              ),
          ]),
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

  String _fmtWhen(DateTime d) {
    final h = d.hour > 12 ? d.hour - 12 : (d.hour == 0 ? 12 : d.hour);
    final ampm = d.hour >= 12 ? 'م' : 'ص';
    return '${d.day}/${d.month}/${d.year} — $h:${d.minute.toString().padLeft(2, '0')} $ampm';
  }

  Widget _fieldInput(Map<String, dynamic> f) {
    final code = (f['code'] ?? '') as String;
    final label = (f['label_ar'] ?? code) as String;
    final required = (f['is_required'] ?? false) == true;
    final type = (f['field_type'] ?? 'text') as String;
    final ctrl = _answers[code] ??= TextEditingController();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label${required ? ' *' : ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 6),
          if (type == 'number')
            TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'رقم'))
          else if (type == 'select' || type == 'choice')
            TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'اكتب الاختيار'))
          else
            TextField(controller: ctrl, decoration: InputDecoration(hintText: label)),
          if (f['help_ar'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${f['help_ar']}', style: const TextStyle(color: AppColors.gray, fontSize: 11)),
            ),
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

  List<Map<String, dynamic>> get _events =>
      ((_d?['events'] as List?) ?? []).map((e) => (e as Map).cast<String, dynamic>()).toList();

  Future<void> _acceptDialog(Map<String, dynamic> q) async {
    final price = (q['price'] as num?) ?? 0;
    final name = '${q['provider_name'] ?? q['provider'] ?? 'المزوّد'}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('تأكيد اختيار المزوّد'),
        content: Text('هتوافق على $name بسعر $price ج. بعد الموافقة بيتفتح اتفاق شغلانة موثق، ومش هتقدر تغيّر المزوّد.',
            style: const TextStyle(height: 1.7)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('أكيد')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => api.acceptQuote(q['id'] as String));
  }

  Future<void> _cancelDialog() async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إلغاء الطلب'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('اكتب سبب الإلغاء (اختياري).', style: TextStyle(color: AppColors.gray, fontSize: 12)),
          const SizedBox(height: 8),
          TextField(controller: reason, decoration: const InputDecoration(hintText: 'السبب')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('رجوع')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('إلغاء الطلب')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => api.cancelOrder(widget.orderId,
        reason: reason.text.trim().isEmpty ? null : reason.text.trim()));
  }

  Future<void> _disputeDialog() async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('فتح شكوى'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('قول إيه اللي حصل بالتفصيل. الإدارة بتراجع الشكوى وترد عليك.',
              style: TextStyle(color: AppColors.gray, fontSize: 12, height: 1.6)),
          const SizedBox(height: 8),
          TextField(controller: reason, maxLines: 4, decoration: const InputDecoration(hintText: 'تفاصيل الشكوى')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('ابعت الشكوى')),
        ],
      ),
    );
    if (ok != true) return;
    final text = reason.text.trim();
    if (text.length < 5) return;
    await _run(() => api.openDispute(widget.orderId, text));
  }

  Future<void> _reviewDialog() async {
    var stars = 5;
    final comment = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('تقييم المزوّد'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed: () => setD(() => stars = i),
                  icon: Icon(i <= stars ? Icons.star : Icons.star_border,
                      color: i <= stars ? AppColors.orange : AppColors.gray),
                ),
            ]),
            TextField(controller: comment, maxLines: 3,
                decoration: const InputDecoration(hintText: 'تعليق (اختياري)')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('بعدين')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ابعت التقييم')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await _run(() => api.submitReview(widget.orderId, stars,
        comment: comment.text.trim().isEmpty ? null : comment.text.trim()));
  }

  bool get _isAgreed {
    final st = _order['status'];
    return st == 'agreed' || st == 'provider_done' || st == 'completed';
  }

  String? get _acceptedProvider {
    for (final q in _quotes) {
      final st = (q['status'] ?? '').toString();
      if (st == 'accepted' || st == 'agreed') {
        return '${q['provider_name'] ?? q['provider'] ?? ''}';
      }
    }
    return null;
  }

  Widget _agreementRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 108,
              child: Text(label, style: const TextStyle(color: AppColors.gray, fontSize: 12))),
          Expanded(
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, height: 1.6))),
        ]),
      );

  String _fmtDate(dynamic v) {
    final s = v?.toString();
    if (s == null || s.isEmpty) return '';
    final dt = DateTime.tryParse(s)?.toLocal();
    if (dt == null) return s;
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final ampm = dt.hour >= 12 ? 'م' : 'ص';
    return '${dt.day}/${dt.month}/${dt.year} — $h:${dt.minute.toString().padLeft(2, '0')} $ampm';
  }

  String _eventLabel(String? status) {
    switch (status) {
      case 'sent': return 'الطلب اتبعت';
      case 'quoted': return 'وصل عرض سعر';
      case 'agreed': return 'اتفقنا على السعر';
      case 'on_way': return 'المزوّد في الطريق';
      case 'started': return 'الشغل بدأ';
      case 'provider_done': return 'المزوّد خلّص';
      case 'completed': return 'تم الإتمام';
      case 'cancelled': return 'اتلغى';
      default: return status ?? '';
    }
  }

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
            if (_isAgreed)
              Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.orange.withOpacity(0.35))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.handshake_outlined, size: 18, color: AppColors.orange),
                    const SizedBox(width: 6),
                    const Text('عقد الشغل', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    const Spacer(),
                    Text('موثّق', style: TextStyle(color: AppColors.orange, fontSize: 11, fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 10),
                  _agreementRow('المزوّد', '${_order['provider_name'] ?? _acceptedProvider ?? '—'}'),
                  _agreementRow('الخدمة', '${_order['service'] ?? ''}'),
                  _agreementRow('السعر المتفق عليه', '${_order['agreed_price'] ?? _order['agreed'] ?? '—'} ج'),
                  _agreementRow('العمولة', '${((_order['agreed_price'] ?? _order['agreed'] ?? 0) as num) * 0.10 ~/ 1} ج (١٠٪ من قيمة الشغلانة، بلا سقف)'),
                  _agreementRow('الدفع', 'مباشر للمزوّد — التطبيق بيوثّق بس'),
                  if (_order['scheduled_at'] != null) _agreementRow('الميعاد', _fmtDate(_order['scheduled_at'])),
                  const SizedBox(height: 8),
                  const Text('أي تغيير في السعر أو الموعد بيتسجل في مراحل الشغل تحت، والطرفين بيشوفوه.',
                      style: TextStyle(color: AppColors.gray, fontSize: 11, height: 1.6)),
                ]),
              ),
            if (o['scheduled_at'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(children: [
                  const Icon(Icons.event_outlined, size: 16, color: AppColors.gray),
                  const SizedBox(width: 6),
                  Text('الميعاد: ${_fmtDate(o['scheduled_at'])}',
                      style: const TextStyle(color: AppColors.gray, fontSize: 12, fontWeight: FontWeight.w700)),
                ]),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => ChatSheet(
                      orderId: widget.orderId,
                      title: 'محادثة الطلب ${widget.orderCode ?? o['code'] ?? ''}'),
                ),
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('المحادثة والتفاوض'),
              ),
            ),
            if (_events.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text('مراحل الشغل', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 10),
              ..._events.asMap().entries.map((e) {
                final ev = e.value;
                final last = e.key == _events.length - 1;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(children: [
                      Container(
                        width: 12, height: 12,
                        decoration: BoxDecoration(
                          color: last ? AppColors.orange : AppColors.navy,
                          shape: BoxShape.circle,
                        ),
                      ),
                      if (!last) Container(width: 2, height: 34, color: const Color(0xFFDDE3D2)),
                    ]),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_eventLabel(ev['status'] as String?),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          if (ev['note'] != null)
                            Text('${ev['note']}', style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                          Text(_fmtDate(ev['created_at']),
                              style: const TextStyle(color: AppColors.gray, fontSize: 11)),
                        ]),
                      ),
                    ),
                  ],
                );
              }),
            ],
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
                          onPressed: _busy ? null : () => _acceptDialog(q),
                          child: const Text('اختاره'),
                        ),
                      ]),
                  ]),
                )),
            if (status == 'agreed' || status == 'provider_done')
              FilledButton(
                onPressed: _busy ? null : () => _run(() => api.confirmCompletion(widget.orderId)),
                child: const Text('أكد إتمام الخدمة'),
              ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (status == 'sent' || status == 'quoted' || status == 'agreed')
                OutlinedButton(
                  onPressed: _busy ? null : _cancelDialog,
                  child: const Text('إلغاء الطلب'),
                ),
              if (status == 'agreed' || status == 'provider_done' || status == 'completed')
                OutlinedButton(
                  onPressed: _busy ? null : _disputeDialog,
                  child: const Text('شكوى'),
                ),
              if (status == 'completed' && _order['review'] == null)
                FilledButton(
                  onPressed: _busy ? null : _reviewDialog,
                  child: const Text('قيّم المزوّد'),
                ),
            ]),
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
