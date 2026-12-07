import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../data/api.dart';
import '../theme.dart';
import '../ui/states.dart';

/// أكواد أسباب البلاغ المعتمدة في الباك اند (054).
const reportReasons = <String, String>{
  'fake': 'حساب أو محتوى مزيف',
  'abuse': 'إساءة أو تحرش',
  'spam': 'سبام وإعلانات متكررة',
  'wrong_info': 'معلومات غلط',
  'no_show': 'ماجاش في الميعاد',
  'price': 'السعر مختلف عن المتفق',
  'other': 'حاجة تانية',
};

String reportReasonAr(String? code) => reportReasons[code] ?? (code ?? '');

String reportStatusAr(String? s) {
  switch (s) {
    case 'open':
      return 'مفتوح — بانتظار المراجعة';
    case 'in_review':
    case 'reviewing':
      return 'تحت المراجعة';
    case 'escalated':
      return 'اتصعّد للإدارة';
    case 'resolved':
      return 'اتحل';
    case 'rejected':
      return 'مرفوض';
    default:
      return s ?? '';
  }
}

Color reportStatusColor(String? s) {
  if (s == 'resolved') return AppColors.green;
  if (s == 'rejected') return AppColors.gray;
  if (s == 'escalated') return AppColors.navy;
  return AppColors.orange;
}

/// شيت الإبلاغ: سبب + وصف + صور (لحد 5) — ينشئ البلاغ ثم يرفع المرفقات.
Future<bool?> openReportSheet(
  BuildContext context, {
  required String targetType,
  required String targetId,
  required String title,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => ReportSheet(targetType: targetType, targetId: targetId, title: title),
  );
}

class ReportSheet extends StatefulWidget {
  final String targetType;
  final String targetId;
  final String title;
  const ReportSheet({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.title,
  });

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  final _body = TextEditingController();
  /// صور أو PDF — ٥ ملفات للبلاغ، و١٠ ميجا للملف الواحد.
  /// نفس الأرقام بالحرف في شاشة الطلب (orders.dart).
  static const maxFiles = 5;
  static const maxFileBytes = 10 * 1024 * 1024;
  static const allowedExt = ['jpg', 'jpeg', 'png', 'webp', 'pdf'];
  final List<PlatformFile> _photos = [];
  String? _reason;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _addPhotos() async {
    if (_photos.length >= maxFiles) {
      setState(() => _error = 'أقصى عدد ملفات ٥.');
      return;
    }
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowedExt,
      );
      if (picked.isEmpty) return;
      final rejected = <String>[];
      for (final f in picked) {
        final size = await f.length() ?? 0;
        if (_photos.length >= maxFiles) {
          rejected.add('${f.name} (زيادة عن ٥ ملفات)');
          continue;
        }
        final ext = (f.extension ?? f.name.split('.').last).toLowerCase();
        if (!allowedExt.contains(ext)) {
          rejected.add('${f.name} (النوع مش مدعوم)');
          continue;
        }
        if (size > maxFileBytes) {
          rejected.add('${f.name} (أكبر من ١٠ ميجا)');
          continue;
        }
        if (!mounted) return;
        setState(() => _photos.add(f));
      }
      if (!mounted) return;
      setState(() => _error = rejected.isEmpty
          ? null
          : 'مقدرناش نضيف: ${rejected.join('، ')} — المسموح صور أو PDF لحد ١٠ ميجا للملف.');
    } catch (e) {
      setState(() => _error = friendlyError(e));
    }
  }

  Future<void> _submit() async {
    if (_reason == null) {
      setState(() => _error = 'اختار سبب البلاغ الأول.');
      return;
    }
    if (_reason == 'other' && _body.text.trim().isEmpty) {
      setState(() => _error = 'اكتب تفاصيل البلاغ في «حاجة تانية».');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      final reportId = await api.reportContent(
        targetType: widget.targetType,
        targetId: widget.targetId,
        reasonCode: _reason!,
        body: _body.text.trim().isEmpty ? null : _body.text.trim(),
      );
      if (reportId == null) throw ApiException('البلاغ ماتسجلش، جرّب تاني.');

      // المرفقات: أي صورة تفشل ماتضيّعش البلاغ نفسه.
      final paths = <String>[];
      for (final f in _photos) {
        try {
          final bytes = await f.readAsBytes();
          final ext = (f.extension ?? f.name.split('.').last).toLowerCase();
          final mime = ext == 'png'
              ? 'image/png'
              : (ext == 'webp' ? 'image/webp' : (ext == 'pdf' ? 'application/pdf' : 'image/jpeg'));
          paths.add(await api.uploadReportAttachment(reportId, ext.isEmpty ? 'jpg' : ext, bytes, mime: mime));
        } catch (_) {
          // صورة واحدة فشلت — نكمل بالباقي
        }
      }
      var photoNote = '';
      if (paths.isNotEmpty) {
        try {
          await api.reportAttach(reportId, paths);
        } catch (_) {
          photoNote = ' (الصور ماترفعتش، البلاغ نفسه اتسجل)';
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('اتسجل البلاغ$photoNote — تقدر تتابعه من «بلاغاتي».')));
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                    color: const Color(0xFFE3E7EE), borderRadius: BorderRadius.circular(4)),
              ),
            ),
            Text('بلّغ عن ${widget.title}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 4),
            const Text('الإدارة بتراجع كل بلاغ، ورقم البلاغ بيوصلك هنا وفي «بلاغاتي».',
                style: TextStyle(color: AppColors.gray, fontSize: 12, height: 1.6)),
            const SizedBox(height: 14),
            const Text('السبب', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: reportReasons.entries.map((e) {
                final on = _reason == e.key;
                return FilterChip(
                  label: Text(e.value),
                  selected: on,
                  onSelected: (_) => setState(() { _reason = e.key; _error = null; }),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            const Text('تفاصيل (اختياري)', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            TextField(
              controller: _body,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'اكتب اللي حصل بالتفصيل'),
            ),
            const SizedBox(height: 14),
            Row(children: [
              const Expanded(
                  child: Text('صور أو PDF — لحد ٥ ملفات، و١٠ ميجا للملف',
                      style: TextStyle(fontWeight: FontWeight.w800))),
              TextButton.icon(
                onPressed: _busy ? null : _addPhotos,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: Text('إضافة (${_photos.length}/5)'),
              ),
            ]),
            if (_photos.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(_photos.length, (i) {
                  return InputChip(
                    label: Text(_photos[i].name, overflow: TextOverflow.ellipsis),
                    onDeleted: _busy ? null : () => setState(() => _photos.removeAt(i)),
                  );
                }),
              ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Color(0xFF9B3417), fontSize: 13)),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('ابعت البلاغ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «بلاغاتي»: كل بلاغات المستخدم وحالتها وعدد مرفقاتها.
class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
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
      final rows = await api.myReports();
      if (!mounted) return;
      setState(() { _items = rows; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _loading = false; });
    }
  }

  String _date(dynamic v) {
    final dt = DateTime.tryParse(v?.toString() ?? '')?.toLocal();
    if (dt == null) return '';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  String _targetAr(String? t) {
    switch (t) {
      case 'provider':
        return 'مزوّد';
      case 'order':
        return 'طلب';
      case 'job':
        return 'شغلانة';
      case 'review':
        return 'تقييم';
      case 'post':
        return 'منشور';
      case 'comment':
        return 'تعليق';
      case 'user':
        return 'مستخدم';
      case 'message':
        return 'رسالة';
      case 'job_listing':
        return 'إعلان شغل';
      default:
        return t ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('بلاغاتي')),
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
                            Icon(Icons.flag_outlined, size: 44, color: AppColors.gray),
                            SizedBox(height: 12),
                            Text('مفيش بلاغات لسه. لو شفت حساب أو محتوى مخالف، بلّغ عنه وهتلاقي البلاغ هنا.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.gray, height: 1.7)),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                          itemCount: _items.length,
                          itemBuilder: (_, i) {
                            final r = _items[i];
                            final att = (r['attachments'] as num?)?.toInt() ?? 0;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                  color: Colors.white, borderRadius: BorderRadius.circular(16)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Expanded(
                                      child: Text(
                                        '${reportReasonAr(r['reason_code'] as String?)} — ${_targetAr(r['target_type'] as String?)}',
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: reportStatusColor(r['status'] as String?).withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        reportStatusAr(r['status'] as String?),
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: reportStatusColor(r['status'] as String?)),
                                      ),
                                    ),
                                  ]),
                                  if ((r['body'] ?? '').toString().trim().isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text('${r['body']}',
                                        style: const TextStyle(fontSize: 12.5, height: 1.7)),
                                  ],
                                  const SizedBox(height: 8),
                                  Row(children: [
                                    Text(_date(r['created_at']),
                                        style: const TextStyle(fontSize: 11, color: AppColors.gray)),
                                    if (att > 0) ...[
                                      const SizedBox(width: 10),
                                      Icon(Icons.attach_file, size: 13, color: AppColors.gray),
                                      Text('$att',
                                          style:
                                              const TextStyle(fontSize: 11, color: AppColors.gray)),
                                    ],
                                  ]),
                                  if ((r['action_note'] ?? '').toString().trim().isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                          color: AppColors.paper,
                                          borderRadius: BorderRadius.circular(10)),
                                      child: Text('رد الإدارة: ${r['action_note']}',
                                          style: const TextStyle(fontSize: 12, height: 1.7)),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
