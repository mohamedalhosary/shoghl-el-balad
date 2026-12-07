import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';
import 'services.dart' show CategoryScreen;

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

/// مساعد شغل البلد — بيجاوب من بيانات التطبيق نفسها (الكتالوج والمزوّدين)،
/// من غير أي خدمة AI خارجية: مجاني بالكامل ومفيش تكلفة على المستخدم.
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
  bool _busy = false;
  /// كتالوج مبسّط: اسم القسم + الـslug + أسماء الخدمات/الأقسام الفرعية.
  List<Map<String, dynamic>> _cats = const [];
  /// آخر قسم اتطابق — عشان نعرض زرار يوديه عليه.
  String? _lastSlug;
  String? _lastTitle;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  /// أسماء الأقسام والخدمات الحقيقية من الكتالوج — المساعد بيرشّح منها بس.
  Future<void> _loadCatalog() async {
    try {
      final cats = await api.catalogTree();
      final out = <Map<String, dynamic>>[];
      for (final c in cats) {
        if (c['status'] != 'active') continue;
        final name = '${c['name_ar'] ?? c['name'] ?? ''}'.trim();
        final slug = '${c['slug'] ?? ''}'.trim();
        if (name.isEmpty || slug.isEmpty) continue;
        final subs = ((c['subs'] as List?) ?? const [])
            .map((x) => '${(x as Map)['name'] ?? x['name_ar'] ?? ''}'.trim())
            .where((x) => x.isNotEmpty)
            .toList();
        out.add({'name': name, 'slug': slug, 'subs': subs});
      }
      if (mounted) setState(() => _cats = out);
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
      final res = await _answer(text);
      _add(res.$1, false);
      if (res.$2 != null && mounted) {
        setState(() {
          _lastSlug = res.$2;
          _lastTitle = res.$3;
        });
      }
    } catch (e, st) {
      debugPrint('ASSISTANT_ERROR ${e.runtimeType}: $e\n$st');
      _add('مش قادرين نجيب البيانات دلوقتي. اتأكد من النت وجرّب تاني.', false);
    } finally {
      if (mounted) setState(() => _busy = false);
      _jump();
    }
  }

  /// تطبيع عربي بسيط: شيل التشكيل ووحّد الحروف.
  static String _norm(String t) {
    var x = t.toLowerCase();
    x = x.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
    x = x.replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه');
    x = x.replaceAll(RegExp('[ؤئ]'), 'ي');
    x = x.replaceAll(RegExp(r'[^\u0600-\u06FFa-z0-9 ]'), ' ');
    return x.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// كلمات عامة مالهاش قيمة في المطابقة.
  static const _stop = {
    'عايز', 'عاوز', 'محتاج', 'ساعدني', 'ساعدنى', 'ممكن', 'لو', 'سمحت', 'من', 'في', 'علي',
    'عن', 'ايه', 'كام', 'بكام', 'سعر', 'اسعار', 'افضل', 'احسن', 'كويس', 'مزود',
    'صنايعي', 'صنايعى', 'اقرب', 'قريتي', 'منطقتي', 'انا', 'هو', 'هي', 'ال', 'واحد', 'اروح',
    'فين', 'مين', 'ازاي', 'اعمل', 'اطلب', 'الشغل', 'شغل', 'خدمه', 'خدمات', 'دلوقتي', 'بحث',
  };

  /// synonyms بتوصل كلام الناس لأسماء الأقسام في الكتالوج.
  static const _synonyms = {
    'كهرباي': 'كهرباء', 'كهربائي': 'كهرباء', 'كهربا': 'كهرباء', 'سباك': 'سباكه',
    'نجار': 'نجاره', 'نقاش': 'نقاشه', 'تكييف': 'تكييف', 'تبريد': 'تكييف',
    'عفش': 'نقل', 'اثاث': 'نقل', 'سواق': 'نقل', 'يوميه': 'عماله',
    'حدايق': 'زراعه', 'زرع': 'زراعه',
  };

  List<String> _tokens(String q) => _norm(q)
      .split(' ')
      .map((w) => _synonyms[w] ?? w)
      .where((w) => w.length > 1 && !_stop.contains(w))
      .toList();

  /// بيرجّع (نص الرد، slug القسم، اسم القسم).
  Future<(String, String?, String?)> _answer(String q) async {
    final toks = _tokens(q);
    if (_cats.isEmpty) await _loadCatalog();

    Map<String, dynamic>? best;
    var bestScore = 0;
    for (final c in _cats) {
      var score = 0;
      for (final t in toks) {
        final name = _norm('${c['name']}');
        if (name.contains(t)) score += 3;
        for (final sub in (c['subs'] as List)) {
          if (_norm('$sub').contains(t)) score += 2;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = c;
      }
    }

    if (best == null) {
      final names = _cats.map((c) => c['name']).take(8).join('، ');
      final nq = _norm(q);
      if (nq.contains('ازاي') || nq.contains('اطلب')) {
        return (
          'عشان تطلب: اختار القسم من الرئيسية، اكتب تفاصيل الشغل ومكانك، وابعت الطلب. '
              'المزوّدين القريبين هيبعتوا عروضهم، وتختار العرض اللي يناسبك، والسعر بالاتفاق مع المزوّد.',
          null,
          null
        );
      }
      return (
        'مش لاقي القسم ده في التطبيق. الأقسام المتاحة: $names. '
            'جرّب تكتب اسم الخدمة زي «سباكة» أو «كهرباء».',
        null,
        null
      );
    }

    final name = '${best['name']}';
    final slug = '${best['slug']}';
    List<Map<String, dynamic>> providers = const [];
    try {
      providers = await api.searchProviders(categorySlug: slug);
    } catch (_) {}
    if (providers.isEmpty) {
      return (
        'قسم «$name» موجود، بس مفيش مزوّد متاح فيه دلوقتي. '
            'ابعت طلبك وهنوصّله لأقرب مزوّد، أو جرّب قسم قريب.',
        slug,
        name
      );
    }
    final sorted = [...providers]..sort((a, b) {
        final ra = (a['rating'] as num?)?.toDouble() ?? 0;
        final rb = (b['rating'] as num?)?.toDouble() ?? 0;
        return rb.compareTo(ra);
      });
    final lines = <String>[];
    final top = sorted.take(3).toList();
    for (var i = 0; i < top.length; i++) {
      final p = top[i];
      final rating = (p['rating'] as num?)?.toDouble() ?? 0;
      final reviews = p['reviews'] ?? 0;
      final done = p['completed'] ?? 0;
      lines.add('${i + 1}) ${p['name']} — تقييم $rating ($reviews تقييم) · $done شغلانة خلصت');
    }
    return (
      'لقيت ${providers.length} مزوّد في قسم «$name». أحسنهم:\n${lines.join('\n')}\n'
          'السعر بالاتفاق مع المزوّد: افتح صفحته واضغط «اطلب دلوقتي» وهو يبعتلك عرضه.',
      slug,
      name
    );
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
            if (_lastSlug != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ActionChip(
                    avatar: const Icon(Icons.arrow_forward, size: 16),
                    label: Text('افتح قسم «${_lastTitle ?? ''}»'),
                    onPressed: () {
                      final nav = Navigator.of(context);
                      final slug = _lastSlug!;
                      final title = _lastTitle;
                      nav.pop();
                      nav.push(MaterialPageRoute(
                          builder: (_) => CategoryScreen(slug: slug, title: title ?? '')));
                    },
                  ),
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
