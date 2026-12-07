import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import '../data/api.dart';
import '../data/payments.dart';
import '../push.dart';
import 'chat.dart';
import '../theme.dart';
import '../ui/states.dart';

/// صورة مختارة من المعرض: بنقرا بايتاتها مرة واحدة عشان المعاينة والرفع.
class PickedPhoto {
  final XFile file;
  final Uint8List bytes;
  PickedPhoto(this.file, this.bytes);

  String get ext {
    final n = file.name;
    final i = n.lastIndexOf('.');
    return i < 0 ? 'jpg' : n.substring(i + 1).toLowerCase();
  }

  /// نوع الملف الصح — مش image/jpeg على كل حاجة.
  String get mime {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'heic':
        return 'image/heic';
      case 'heif':
        return 'image/heif';
      case 'gif':
        return 'image/gif';
      default:
        return 'image/jpeg';
    }
  }
}

class CreateOrderScreen extends StatefulWidget {
  /// لو null يبقى الطلب «عروض سعر» لكل مزوّدين الخدمة (مفيش مزوّد مسجل دلوقتي).
  final String? providerId;
  final String providerName;
  final String serviceId;
  final String serviceName;
  final String? categoryId;
  const CreateOrderScreen({
    super.key,
    this.providerId,
    required this.providerName,
    required this.serviceId,
    required this.serviceName,
    this.categoryId,
  });
  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  /// حدود المرفقات في التطبيق كله: ٥ ملفات للطلب، و١٠ ميجا للملف.
  /// نفس أرقام شاشة الإبلاغ بالحرف — رقم واحد في كل مكان.
  static const maxFiles = 5;
  static const maxFileBytes = 10 * 1024 * 1024;
  final _desc = TextEditingController();
  final _addr = TextEditingController();
  final _est = TextEditingController();
  final Map<String, TextEditingController> _answers = {};
  final List<PickedPhoto> _photos = [];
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
      // 1280px وq75: كفاية للعرض وبتحافظ على نت المستخدم.
      final picked = await _picker.pickMultiImage(imageQuality: 75, maxWidth: 1280);
      if (picked.isEmpty) return;
      final loaded = <PickedPhoto>[];
      final rejected = <String>[];
      for (final p in picked) {
        if (_photos.length + loaded.length >= maxFiles) {
          rejected.add('${p.name} (زيادة عن ٥ ملفات)');
          continue;
        }
        final bytes = await p.readAsBytes();
        if (bytes.length > maxFileBytes) {
          rejected.add('${p.name} (أكبر من ١٠ ميجا)');
          continue;
        }
        loaded.add(PickedPhoto(p, bytes));
      }
      if (!mounted) return;
      setState(() {
        _photos.addAll(loaded);
        _error = rejected.isEmpty ? null : 'مقدرناش نضيف: ${rejected.join('، ')} — المسموح صور لحد ٥ ملفات، و١٠ ميجا للملف.';
        _info = true;
      });
    } catch (e) {
      setState(() { _error = 'مش قادرين نفتح الصور. جرّب تاني.'; _info = true; });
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
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اكتب تفاصيل الشغل الأول.')));
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      final o = await api.createOrder(
        serviceId: widget.serviceId,
        description: _desc.text.trim(),
        address: _addr.text.trim().isEmpty ? null : _addr.text.trim(),
        estimate: num.tryParse(_est.text.trim()),
        targets: widget.providerId == null ? const <String>[] : [widget.providerId!],
        mode: widget.providerId == null ? 'quotes' : 'direct',
        scheduledAt: _when,
      );
      final orderId = o['id'] as String;

      // الصور: نرفعها بعد إنشاء الطلب ونسجلها. أي فشل بيظهر للمستخدم —
      // ممنوع يفتكر إن صورة اترفعت وهي مش موجودة.
      final failed = <PickedPhoto>[];
      for (final f in _photos) {
        try {
          final path = await api.uploadOrderPhoto(orderId, f.ext, f.bytes);
          await api.addOrderMedia(orderId, path, mime: f.mime, bytes: f.bytes.length);
        } catch (_) {
          failed.add(f);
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
      if (failed.isNotEmpty) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('الطلب اتبعت — بس فيه صور مش اترفعت'),
            content: Text('${failed.length} من ${_photos.length} صورة مش اترفعت. تقدر تحاول ترفعها تاني من صفحة الطلب.'),
            actions: [
              TextButton(
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  for (final f in List<PickedPhoto>.from(failed)) {
                    try {
                      final path = await api.uploadOrderPhoto(orderId, f.ext, f.bytes);
                      await api.addOrderMedia(orderId, path, mime: f.mime, bytes: f.bytes.length);
                      failed.remove(f);
                    } catch (_) {}
                  }
                },
                child: const Text('حاول ترفعها تاني'),
              ),
              FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('كمّل')),
            ],
          ),
        );
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: orderId, orderCode: o['code'] as String?)),
      );
    } catch (e) {
      final msg = friendlyError(e);
      setState(() { _error = msg; _info = isBusinessError(e); });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('اطلب خدمة')),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE3E7DC))),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('ابعت الطلب'),
              ),
            ),
            const SizedBox(height: 8),
            const Text('الدفع بيتم مباشرة للمزوّد — التطبيق بيصدر إيصال رقمي بعد الإتمام',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.gray, fontSize: 11)),
          ]),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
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
          const Text('صور — لحد ٥ ملفات، و١٠ ميجا للملف',
              style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ..._photos.asMap().entries.map((e) => Container(
                  width: 74, height: 74,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE3E7DC))),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(children: [
                    Positioned.fill(
                      child: Image.memory(e.value.bytes, fit: BoxFit.cover, gaplessPlayback: true),
                    ),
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
            if (_photos.length < maxFiles)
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
          const Text('ميزانيتك التقريبية (اختياري)', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(
              controller: _est,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: 'مثال: 200 — لو مش عارف سيبها فاضية')),
          const SizedBox(height: 6),
          const Text('مش إلزامية ومش بتوقف الطلب — المزوّد هو اللي بيقدّم سعره.',
              style: TextStyle(color: AppColors.gray, fontSize: 11)),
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
  List<Map<String, dynamic>> _media = const [];
  List<Map<String, dynamic>> _payments = const [];
  Map<String, String> _photoUrls = const {};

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
    // صور الطلب — لو فشلت القراءة منكسرش الشاشة.
    try {
      final m = await api.orderMedia(widget.orderId);
      if (mounted) setState(() => _media = m);
      // الصور في حاوية خاصة: بنطلب رابط موقّع لكل صورة قبل ما نعرضها.
      final urls = <String, String>{};
      for (final item in m) {
        final p = '${item['path'] ?? item['storage_path'] ?? ''}';
        if (p.isEmpty) continue;
        final u = await api.orderPhotoUrl(p);
        if (u.isNotEmpty) urls[p] = u;
      }
      if (mounted) setState(() => _photoUrls = urls);
    } catch (_) {}
    // مدفوعات الطلب — لو القراءة فشلت الشاشة بتفضل زي ما هي.
    try {
      final ps = await api.myPayments();
      if (mounted) {
        setState(() => _payments =
            ps.where((p) => '${p['order_id']}' == widget.orderId).toList());
      }
    } catch (_) {}
  }

  /// شبكة صور الطلب. الضغط بيفتح الصورة بالحجم الكامل.
  Widget _photosSection() {
    if (_media.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        const Text('صور الطلب', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _media.map((m) {
            final path = '${m['path'] ?? m['storage_path'] ?? ''}';
            final url = path.isEmpty ? '' : (_photoUrls[path] ?? '');
            return InkWell(
              onTap: url.isEmpty
                  ? null
                  : () => showDialog<void>(
                        context: context,
                        builder: (_) => Dialog(
                          child: InteractiveViewer(child: Image.network(url, fit: BoxFit.contain)),
                        ),
                      ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 88,
                  height: 88,
                  child: url.isEmpty
                      ? const ColoredBox(color: Color(0xFFEFF1EA))
                      : Image.network(
                          url,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const ColoredBox(
                            color: Color(0xFFEFF1EA),
                            child: Icon(Icons.broken_image_outlined, color: AppColors.gray),
                          ),
                        ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Map<String, dynamic> get _order {
    final d = _d ?? <String, dynamic>{};
    return (d['order'] as Map?)?.cast<String, dynamic>() ?? d;
  }

  List<Map<String, dynamic>> get _quotes =>
      ((_d?['quotes'] as List?) ?? []).map((e) => (e as Map).cast<String, dynamic>()).toList();

  Map<String, dynamic>? get _receipt => (_d?['receipt'] as Map?)?.cast<String, dynamic>();
  Map<String, dynamic>? get _review => (_d?['review'] as Map?)?.cast<String, dynamic>();
  Map<String, dynamic>? get _dispute => (_d?['dispute'] as Map?)?.cast<String, dynamic>();
  Map<String, dynamic>? get _provider => (_d?['provider'] as Map?)?.cast<String, dynamic>();

  /// آخر دفعة إلكترونية على الطلب (لو فيه).
  Map<String, dynamic>? get _payment => _payments.isEmpty ? null : _payments.first;

  bool get _isPaid => _payment != null && '${_payment!['status']}' == 'paid';

  String _payStatusAr(String s) {
    switch (s) {
      case 'paid':
        return 'مدفوع';
      case 'pending':
        return 'مستني تأكيد';
      case 'created':
        return 'مستني الدفع';
      case 'failed':
        return 'الدفع مامشيش';
      case 'refunded':
        return 'اترد';
      default:
        return 'تحت المتابعة';
    }
  }
  String get _serviceName => '${_d?['service'] ?? ''}';
  String get _categoryName => '${_d?['category'] ?? ''}';

  /// العقد بيظهر بعد ما السعر يتثبت، وبيقفل بعد الإلغاء.
  bool get _showContract =>
      _provider != null &&
      _order['agreed_price'] != null &&
      const ['agreed', 'on_way', 'arrived', 'started', 'provider_done', 'completed']
          .contains(_order['status']);

  List<Map<String, dynamic>> get _events =>
      ((_d?['events'] as List?) ?? []).map((e) => (e as Map).cast<String, dynamic>()).toList();

  /// سجل حياة الطلب من `svc_order_detail.history` — مصفوفة تصاعدية.
  /// الباك اند ممكن يبعت المفتاح ده متأخر، فغيابه مش خطأ: القسم بيتشال والشاشة شغالة.
  List<Map<String, dynamic>> get _history {
    final raw = _d?['history'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        // status_violation تشخيص داخلي — مش بيتعرض للمستخدم.
        .where((e) => (e['flag'] ?? '').toString() != 'status_violation')
        .toList();
  }

  String _historyLine(Map<String, dynamic> e) {
    final from = _statusName(e['from_status']);
    final to = _statusName(e['to_status']);
    final reason = (e['cancel_reason'] ?? '').toString().trim();
    switch ((e['event_type'] ?? '').toString()) {
      case 'created':
        return 'اتعمل';
      case 'status_changed':
      case 'status_snapshot':
        if (to == 'ملغي' || (e['to_status'] ?? '') == 'cancelled') {
          return reason.isEmpty ? 'اتلغى' : 'اتلغى — $reason';
        }
        if (from.isEmpty && to.isEmpty) return 'اتعمل';
        if (from.isEmpty) return 'الحالة بقت $to';
        if (to.isEmpty) return 'الحالة اتغيّرت من $from';
        return 'الحالة اتغيّرت من $from لـ$to';
      case 'money_state':
        return 'اتسجل مبلغ';
      default:
        return 'تحديث على الطلب';
    }
  }

  String _statusName(Object? raw) {
    switch ((raw ?? '').toString()) {
      case 'sent': return 'مستني عروض';
      case 'quoted': return 'وصلت عروض';
      case 'agreed': return 'اتفقنا';
      case 'on_way': return 'في الطريق';
      case 'started': return 'الشغل بدأ';
      case 'provider_done': return 'مستني تأكيدك';
      case 'completed': return 'خلص';
      case 'cancelled': return 'ملغي';
      case 'disputed': return 'عليه شكوى';
      default: return '';
    }
  }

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

  String _methodLabel(dynamic m) {
    switch ('${m ?? 'cash'}') {
      case 'instapay': return 'إنستاباي';
      case 'vodafone_cash': return 'فودافون كاش';
      case 'wallet': return 'محفظة';
      case 'bank': return 'تحويل بنكي';
      default: return 'كاش';
    }
  }

  Future<void> _disputeDialog({String initial = ''}) async {
    final reason = TextEditingController(text: initial);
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

  String _fmtDate(dynamic v) {
    final s = v?.toString();
    if (s == null || s.isEmpty) return '';
    final dt = DateTime.tryParse(s)?.toLocal();
    if (dt == null) return s;
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final ampm = dt.hour >= 12 ? 'م' : 'ص';
    return '${dt.day}/${dt.month}/${dt.year} — $h:${dt.minute.toString().padLeft(2, '0')} $ampm';
  }

  /// مراحل الطلب بتيجي من svc_quote_events: kind + actor + price + body.
  String _eventLabel(Map<String, dynamic> ev) {
    final kind = ev['kind']?.toString();
    final actor = ev['actor']?.toString();
    switch (kind) {
      case 'offer':
        return actor == 'provider' ? 'عرض سعر من المزوّد' : 'الطلب اتبعت';
      case 'counter':
        return actor == 'provider' ? 'عرض معدّل من المزوّد' : 'عرض سعر منك';
      case 'accept':
        return 'اتفقنا وتثبت السعر';
      case 'reject':
        return 'العرض اترفض';
      case 'cancel':
        return 'الطلب اتلغى';
      default:
        return 'تحديث على الطلب';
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
      case 'quoted': return 'وصلت عروض';
      case 'agreed': return 'اتفقنا';
      case 'on_way': return 'في الطريق';
      case 'started': return 'الشغل بدأ';
      case 'provider_done': return 'مستني تأكيدك';
      case 'completed': return 'خلص';
      case 'cancelled': return 'ملغي';
      case 'disputed': return 'عليه شكوى';
      default: return 'تحت المتابعة';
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
                Text([_categoryName, _serviceName].where((v) => v.isNotEmpty).join(' · '),
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
                if ('${o['description'] ?? ''}'.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('${o['description']}',
                        style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ),
                if (o['agreed_price'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('السعر المتفق عليه: ${o['agreed_price']} ج.م',
                        style: const TextStyle(color: AppColors.orange, fontWeight: FontWeight.w800)),
                  ),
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
            _photosSection(),
            if (_showContract) ...[
              const SizedBox(height: 14),
              _contractCard(),
            ],
            _paymentCard(),
            const SizedBox(height: 16),
            // المحادثة بتتفتح بعد ما الطلب يتعيّن لمزوّد — مفيش تواصل قبل القبول.
            if (_provider != null)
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
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F6EF),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'المحادثة بتتفتح بعد ما تختار مزوّد ويتثبت السعر — عشان الكلام يبقى على شغلانة حقيقية.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.gray, fontSize: 12, height: 1.6),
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
                          Text(_eventLabel(ev),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          if (ev['price'] != null)
                            Text('${ev['price']} ج.م',
                                style: const TextStyle(
                                    color: AppColors.orange, fontWeight: FontWeight.w700, fontSize: 12)),
                          if ('${ev['body'] ?? ''}'.isNotEmpty)
                            Text('${ev['body']}', style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                          Text(_fmtDate(ev['created_at']),
                              style: const TextStyle(color: AppColors.gray, fontSize: 11)),
                        ]),
                      ),
                    ),
                  ],
                );
              }),
            ],
            if (_history.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text('سجل الطلب', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 10),
              ..._history.map((h) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Icon(Icons.circle, size: 7, color: AppColors.navy),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(_historyLine(h),
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                            Text(_fmtDate(h['created_at']),
                                style: const TextStyle(color: AppColors.gray, fontSize: 11)),
                          ]),
                        ),
                      ],
                    ),
                  )),
            ],
            const SizedBox(height: 16),
            const Text('العروض', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            if (_quotes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                    // طلب ملغي أو عليه شكوى مش «مستني عروض» — الرسالة لازم تطابق الحالة.
                    (_order['status'] == 'cancelled')
                        ? 'الطلب ملغي — مفيش عروض جديدة هتيجي.'
                        : (_order['status'] == 'disputed')
                            ? 'الطلب عليه شكوى — الإدارة بتراجعه.'
                            : 'لسه مفيش عروض — المزوّد بيرد في مدة أقصاها ١٥ دقيقة',
                    style: const TextStyle(color: AppColors.gray, fontSize: 12)),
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
                        Text('${q['price']} ج.م', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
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
            if (status == 'provider_done') ...[
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.orange.withValues(alpha: 0.4))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('المزّود سجّل إنه خلّص',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 6),
                  Text('المبلغ اللي حصّله: ${_order['collected_amount'] ?? _order['final_price'] ?? _order['agreed_price']} ج.م',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('طريقة الدفع: ${_methodLabel(_order['collection_method'])}',
                      style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                  const SizedBox(height: 6),
                  const Text('راجع المبلغ. لو صح أكد، ولو مش صح اعترض والإدارة هتراجع.',
                      style: TextStyle(color: AppColors.gray, fontSize: 12, height: 1.6)),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy ? null : () => _run(() => api.confirmCompletion(widget.orderId)),
                        child: const Text('المبلغ صح — أكد الإتمام'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _disputeDialog(
                              initial:
                                  'المبلغ المحصّل المسجّل ${_order['collected_amount'] ?? _order['final_price']} ج.م مش صح. '),
                      child: const Text('اعتراض'),
                    ),
                  ]),
                ]),
              ),
            ],
            if (status == 'agreed')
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
                  onPressed: _busy ? null : () => _disputeDialog(),
                  child: const Text('شكوى'),
                ),
              if (status == 'completed' && _review == null)
                FilledButton(
                  onPressed: _busy ? null : _reviewDialog,
                  child: const Text('قيّم المزوّد'),
                ),
            ]),
            if (_review != null) ...[
              const SizedBox(height: 18),
              const Text('تقييمك', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    for (var i = 1; i <= 5; i++)
                      Icon(
                          i <= ((_review!['stars'] as num?)?.toInt() ?? 0) ? Icons.star : Icons.star_border,
                          size: 18,
                          color: AppColors.orange),
                    const SizedBox(width: 8),
                    Text('${_review!['stars'] ?? ''}/5',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                  ]),
                  if ('${_review!['comment'] ?? ''}'.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('${_review!['comment']}', style: const TextStyle(height: 1.7)),
                    ),
                  if ('${_review!['reply'] ?? ''}'.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('رد المزوّد: ${_review!['reply']}',
                          style: const TextStyle(color: AppColors.gray, fontSize: 12, height: 1.7)),
                    ),
                ]),
              ),
            ],
            if (_dispute != null) ...[
              const SizedBox(height: 18),
              const Text('الشكوى', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_disputeStatus(_dispute!['status']?.toString()),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  const SizedBox(height: 6),
                  Text('${_dispute!['reason'] ?? ''}', style: const TextStyle(height: 1.7)),
                  if ('${_dispute!['decision'] ?? ''}'.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('قرار الإدارة: ${_dispute!['decision']}',
                          style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                    ),
                ]),
              ),
            ],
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
                  Text('المبلغ: ${_receipt!['amount']} ج.م'),
                  Text(
                      _commissionLine(),
                      style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                  Text(_isPaid ? 'اتدفع أونلاين — العملية اتأكدت من بوابة الدفع' : 'الدفع كاش للمزوّد على طول.',
                      style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                ]),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }


  /// سطر العمولة في الإيصال: الإعفاء بيتكتب إعفاء صريح، مش نسبة ٠٪.
  String _commissionLine() {
    final r = _receipt ?? const <String, dynamic>{};
    final amount = (r['commission_amount'] as num?) ?? 0;
    final rate = (r['commission_rate'] as num?) ?? 0;
    final waived = r['commission_waived'] == true || (amount == 0 && rate == 0);
    if (waived) {
      final reason = (r['commission_waived_reason'] ?? '').toString().trim();
      return reason.isEmpty
          ? 'العمولة معفاة — أول ٣ شغلانات مجانًا (مش عليك)'
          : 'العمولة معفاة — $reason (مش عليك)';
    }
    return 'عمولة التطبيق على المزوّد: ${(rate * 100).toStringAsFixed(0)}% = $amount ج.م (مش عليك)';
  }

  String _disputeStatus(String? s) {
    switch (s) {
      case 'open': return 'شكوى مفتوحة — بانتظار مراجعة الإدارة';
      case 'resolved': return 'الشكوى اتحلت';
      case 'rejected': return 'الشكوى اترفضت';
      default: return 'شكوى';
    }
  }

  /// عقد الشغل: كل اللي اتفق عليه الطرفين في مكان واحد جوه الطلب.
  /// الدفع الإلكتروني: بيظهر بعد تثبيت السعر، وبيقول الحالة بصراحة.
  Widget _paymentCard() {
    final o = _order;
    final pay = _payment;
    final canPay = !_isPaid &&
        o['agreed_price'] != null &&
        const ['agreed', 'on_way', 'arrived', 'started', 'provider_done']
            .contains('${o['status']}');
    if (pay == null && !canPay) return const SizedBox.shrink();
    // بوابة الدفع الإلكتروني مقفولة في V1: مفيش كارت دفع ولا زرار «ادفع أونلاين»
    // في وش المستخدم. لو فيه دفعة قديمة مسجلة، بنعرضها للعلم بس.
    if (!kOnlinePaymentEnabled && pay == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDDE3D2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.credit_card_outlined, size: 18, color: AppColors.navy),
          const SizedBox(width: 6),
          const Text('الدفع', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const Spacer(),
          if (pay != null)
            Text(_payStatusAr('${pay['status']}'),
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: _isPaid ? const Color(0xFF2E7D32) : AppColors.gray)),
        ]),
        const SizedBox(height: 8),
        if (pay != null) ...[
          Text('المبلغ: ${pay['amount'] ?? ''} ج.م', style: const TextStyle(fontWeight: FontWeight.w700)),
          if ('${pay['provider_txn'] ?? ''}'.isNotEmpty)
            Text('رقم العملية: ${pay['provider_txn']}',
                style: const TextStyle(color: AppColors.gray, fontSize: 12)),
          if (pay['paid_at'] != null)
            Text('اتدفعت: ${_fmtDate(pay['paid_at'])}',
                style: const TextStyle(color: AppColors.gray, fontSize: 12)),
        ] else
          const Text('لسه متدفعش — الدفع بيتم مباشرة للمزوّد، والتطبيق بيصدر إيصال رقمي بعد الإتمام.',
              style: TextStyle(color: AppColors.gray, fontSize: 12, height: 1.6)),
        if (canPay && kOnlinePaymentEnabled) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      await payOrder(context, widget.orderId);
                      await _load();
                    },
              icon: const Icon(Icons.payments_outlined, size: 18),
              label: const Text('ادفع أونلاين'),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _contractCard() {
    final pr = _provider!;
    final price = _order['agreed_price'];
    final phone = '${pr['phone'] ?? ''}';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDDE3D2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.handshake_outlined, color: AppColors.navy, size: 20),
          const SizedBox(width: 8),
          const Text('عقد الشغل', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(20)),
            child: const Text('موثق في التطبيق',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.navy)),
          ),
        ]),
        const SizedBox(height: 12),
        _contractRow('رقم الطلب', '${_order['code'] ?? ''}'),
        _contractRow('المزوّد', '${pr['name'] ?? ''}${phone.isEmpty ? '' : ' · $phone'}'),
        _contractRow('الخدمة', [_categoryName, _serviceName].where((v) => v.isNotEmpty).join(' · ')),
        _contractRow('السعر المتفق عليه', '$price ج.م'),
        if (_order['scheduled_at'] != null) _contractRow('الميعاد', _fmtDate(_order['scheduled_at'])),
        const Divider(height: 20),
        const Text('شروط الاتفاق', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        const SizedBox(height: 6),
        _term('الدفع كاش للمزوّد بعد ما الشغل يخلص — التطبيق مابيمسكش فلوس.'),
        _term('عمولة التطبيق على المزوّد بس، وبتتخصم من مستحقاته، مش منك.'),
        _term('الإلغاء مجاني قبل بدء الشغل. بعد بدء الشغل، الإلغاء بيتحول لشكوى للإدارة.'),
        _term('أكد الإتمام بعد ما تشوف الشغل بعينك — التأكيد معناه إن الشغل خلص زي ما اتفقتوا.'),
        _term('أي مشكلة: افتح شكوى من نفس الصفحة، والإدارة بتراجعها.'),
      ]),
    );
  }

  Widget _contractRow(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(color: AppColors.gray, fontSize: 12)),
          ),
          Expanded(
            child: Text(value.isEmpty ? '—' : value,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ]),
      );

  Widget _term(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('•  ', style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w800)),
          Expanded(
            child: Text(text, style: const TextStyle(color: AppColors.gray, fontSize: 11.5, height: 1.7)),
          ),
        ]),
      );

  Future<void> _counterDialog(String quoteId, num current) async {
    final c = TextEditingController(text: current.toString());
    final v = await showDialog<num>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('عرضك للسعر'),
        content: TextField(controller: c, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'أقل مبلغ 150 ج.م')),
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
  String? _error;

  @override
  void initState() {
    // طلب إذن الإشعارات هنا (سياق مفهوم) — مش عند أول فتح للتطبيق.
    WidgetsBinding.instance.addPostFrameCallback((_) => maybeAskPushPermission());
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final v = await api.myOrders();
      if (!mounted) return;
      setState(() { _items = v; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _loading = false; });
    }
  }

  String _statusAr(String? s) {
    switch (s) {
      case 'sent': return 'مستني عروض';
      case 'quoted': return 'وصل عروض';
      case 'agreed': return 'اتفقنا';
      case 'on_way': return 'في الطريق';
      case 'started': return 'الشغل بدأ';
      case 'provider_done': return 'مستني تأكيدك';
      case 'completed': return 'خلص';
      case 'cancelled': return 'ملغي';
      default: return s ?? '';
    }
  }

  Color _statusColor(String? s) {
    if (s == 'completed') return const Color(0xFF2E7D32);
    if (s == 'cancelled') return AppColors.gray;
    if (s == 'sent' || s == 'quoted') return AppColors.navy;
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
      appBar: AppBar(title: const Text('طلباتي')),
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
                            Icon(Icons.receipt_long_outlined, size: 44, color: AppColors.gray),
                            SizedBox(height: 12),
                            Text('لسه مفيش طلبات. اختار خدمة من الرئيسية وابعت طلبك، والمزوّدين هيبعتوا لك سعرهم.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.gray, height: 1.7)),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final o = _items[i];
                            final status = o['status'] as String?;
                            final price = o['final_price'] ?? o['agreed_price'];
                            return InkWell(
                              onTap: () async {
                                await Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => OrderDetailScreen(
                                      orderId: o['id'] as String, orderCode: o['code'] as String?),
                                ));
                                _load();
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration:
                                    BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Row(children: [
                                    Text('${o['code'] ?? ''}',
                                        style: const TextStyle(fontWeight: FontWeight.w800)),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                          color: AppColors.paper, borderRadius: BorderRadius.circular(20)),
                                      child: Text(_statusAr(status),
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: _statusColor(status))),
                                    ),
                                  ]),
                                  const SizedBox(height: 6),
                                  Text(
                                      [
                                        '${o['category_name'] ?? ''}',
                                        '${o['service_name'] ?? ''}',
                                      ].where((v) => v.isNotEmpty).join(' · '),
                                      style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                                  if ('${o['description'] ?? ''}'.isNotEmpty)
                                    Text('${o['description']}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                                  const SizedBox(height: 8),
                                  Row(children: [
                                    if (price != null)
                                      Text('$price ج.م',
                                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                                    const Spacer(),
                                    Text(_date(o['created_at']),
                                        style: const TextStyle(color: AppColors.gray, fontSize: 11)),
                                  ]),
                                ]),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
