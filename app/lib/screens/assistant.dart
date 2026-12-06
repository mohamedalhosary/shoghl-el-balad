import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:flutter/material.dart';
import '../data/api.dart';
import '../main.dart' show ensureFirebase;
import '../theme.dart';

/// بيفتح المساعد في bottom sheet بحركة طالعة من تحت.
Future<void> openAssistant(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const AssistantSheet(),
  );
}

/// مساعد شغل البلد — Gemini عبر Firebase AI Logic (الباقة المجانية بس).
class AssistantSheet extends StatefulWidget {
  const AssistantSheet({super.key});
  @override
  State<AssistantSheet> createState() => _AssistantSheetState();
}

class _Msg {
  final String text;
  final bool mine;
  _Msg(this.text, this.mine);
}

class _AssistantSheetState extends State<AssistantSheet> {
  static const _dailyLimit = 20;
  static int _used = 0;
  static DateTime _day = DateTime.now();
  static const _suggestions = [
    'أسعار السباكة',
    'أفضل مزوّد في قريتي',
    'إزاي أطلب صنايعي؟',
    'إزاي أتأكد من السعر؟',
  ];

  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [
    _Msg('أهلاً. اسألني عن أسعار الشغل في منطقتك، أو إزاي تختار صنايعي، أو إزاي تستخدم التطبيق.', false),
  ];
  final List<Content> _history = [];
  bool _busy = false;
  String _catalog = '';

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  /// أسماء الأقسام الحقيقية من الكتالوج، عشان المساعد يرشّح منها بس.
  Future<void> _loadCatalog() async {
    try {
      final cats = await api.catalogTree();
      final names = <String>[];
      for (final c in cats) {
        if (c['status'] != 'active') continue;
        final n = '${c['name_ar'] ?? c['name'] ?? ''}'.trim();
        if (n.isEmpty) continue;
        final subs = ((c['subs'] as List?) ?? const [])
            .map((s) => '${(s as Map)['name'] ?? s['name_ar'] ?? ''}'.trim())
            .where((x) => x.isNotEmpty)
            .toList();
        names.add(subs.isEmpty ? n : '$n (${subs.join('، ')})');
      }
      _catalog = names.join(' | ');
    } catch (_) {}
  }

  int get _remaining {
    final now = DateTime.now();
    if (now.day != _day.day) {
      _day = now;
      _used = 0;
    }
    return _dailyLimit - _used;
  }

  String get _system =>
      'انت مساعد تطبيق «شغل البلد» لخدمات فاقوس والقرى في الشرقية بمصر. '
      'رد بالعامية المصرية، باختصار ووضوح، وابعد عن السياسة والدين. '
      'رشّح خدمات من الأقسام دي بس ولا تخترع خدمات أو أسماء مزوّدين أو أسعار: [$_catalog]. '
      'لو سألوك عن سعر قول إنه بيتوقف على الشغل والمعاينة، ورشّح يطلبوا عرض سعر من التطبيق. '
      'لو سؤال المستخدم مش واضح، اسأل سؤال توضيحي واحد بس، واكتب له الصيغة المرتبة للسؤال '
      'واطلب منه يقول «تمام» قبل ما ترد. '
      'متطلبش بيانات شخصية زي أرقام كروت أو هوية.';

  String _explain(Object e) {
    final raw = e.toString();
    final s = raw.toLowerCase();
    if (s.contains('quota') || s.contains('resource_exhausted') || s.contains('429')) {
      return 'المساعد مشغول جدًا دلوقتي. جرب بعد شوية.';
    }
    if (s.contains('socketexception') || s.contains('failed host lookup') || s.contains('timeoutexception')) {
      return 'مفيش اتصال بالنت. اتأكد من الاتصال وجرب تاني.';
    }
    return 'المساعد مش متاح دلوقتي. جرب بعد شوية.';
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _busy) return;
    if (_remaining <= 0) {
      _add('خلص حد المساعد النهاردة. جرب تاني بكرة إن شاء الله.', false);
      return;
    }
    _input.clear();
    setState(() {
      _msgs.add(_Msg(text, true));
      _busy = true;
      _used++;
    });
    _jump();
    try {
      if (kIsWeb) throw Exception('web-unsupported');
      await ensureFirebase().timeout(const Duration(seconds: 15));
      final model = FirebaseAI.googleAI().generativeModel(
        model: 'gemini-2.5-flash',
        systemInstruction: Content.text(_system),
      );
      final chat = model.startChat(history: List.of(_history));
      final res = await chat.sendMessage(Content.text(text)).timeout(const Duration(seconds: 30));
      final answer = res.text?.trim();
      if (answer == null || answer.isEmpty) {
        _add('معلش، مجاش رد. جرب تاني.', false);
      } else {
        _history
          ..add(Content.text(text))
          ..add(Content.model([TextPart(answer)]));
        _add(answer, false);
      }
    } catch (e, st) {
      debugPrint('ASSISTANT_ERROR ${e.runtimeType}: $e\n$st');
      if (e.toString().contains('web-unsupported')) {
        _add('المساعد شغال على تطبيق الأندرويد بس دلوقتي.', false);
      } else {
        // لو الطلب فشل مش بنخصمه من الحد
        if (_used > 0) _used--;
        _add(_explain(e), false);
        // نص الخطأ الحقيقي ظاهر دايمًا تحت الرسالة بخط صغير لحد ما نثبّت المساعد
        _add('تفاصيل فنية: ${e.runtimeType}: $e', false, tech: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
      _jump();
    }
  }

  void _add(String text, bool mine, {bool tech = false}) {
    if (!mounted) return;
    setState(() => _msgs.add(_Msg(tech ? '\u200E$text' : text, mine)));
    _jump();
  }

  void _jump() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent + 80,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final kb = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: kb),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.82,
        decoration: const BoxDecoration(
          color: AppColors.paper,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              decoration: const BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: AppColors.orange, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text('مساعد شغل البلد',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                  Text('متبقي $_remaining', style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                itemCount: _msgs.length,
                itemBuilder: (_, i) {
                  final m = _msgs[i];
                  final tech = m.text.startsWith('\u200Eتفاصيل');
                  return Align(
                    alignment: m.mine ? Alignment.centerLeft : Alignment.centerRight,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
                      decoration: BoxDecoration(
                        color: m.mine ? AppColors.navy : (tech ? const Color(0xFFFFF1EC) : Colors.white),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: SelectableText(m.text,
                          style: TextStyle(
                              color: m.mine ? Colors.white : (tech ? const Color(0xFF9B3417) : AppColors.ink),
                              height: 1.6,
                              fontSize: tech ? 10.5 : 14)),
                    ),
                  );
                },
              ),
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
            if (_msgs.length <= 2)
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final s in _suggestions)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ActionChip(
                          label: Text(s, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                          onPressed: _busy ? null : () => _send(s),
                        ),
                      ),
                  ],
                ),
              ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _input,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: const InputDecoration(
                              hintText: 'اكتب سؤالك…',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          onPressed: _busy ? null : () => _send(),
                          style: IconButton.styleFrom(backgroundColor: AppColors.orange),
                          icon: const Icon(Icons.send),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text('الردود استرشادية وممكن تغلط. السعر النهائي بيتفق عليه مع المزوّد.',
                        style: TextStyle(fontSize: 11, color: AppColors.gray)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
