import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../theme.dart';

/// مساعد شغل البلد — Gemini عبر Firebase AI Logic (الباقة المجانية بس).
/// الحد: [_dailyLimit] رسالة في اليوم لكل مستخدم على الجهاز، ولما يخلص بنقول له صريح.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});
  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _Msg {
  final String text;
  final bool mine;
  _Msg(this.text, this.mine);
}

class _AssistantScreenState extends State<AssistantScreen> {
  static const _dailyLimit = 20;
  static int _used = 0;
  static DateTime _day = DateTime.now();

  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [
    _Msg('أهلاً. اسألني عن أسعار الشغل في منطقتك، أو إزاي تختار صنايعي، أو إزاي تستخدم التطبيق.', false),
  ];
  bool _busy = false;

  int get _remaining {
    final now = DateTime.now();
    if (now.day != _day.day) {
      _day = now;
      _used = 0;
    }
    return _dailyLimit - _used;
  }

  Future<void> _send() async {
    final text = _input.text.trim();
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
      if (kIsWeb) {
        throw Exception('web-unsupported');
      }
      final model = FirebaseAI.googleAI().generativeModel(
        model: 'gemini-2.5-flash',
        systemInstruction: Content.text(
          'انت مساعد تطبيق «شغل البلد» لمستوى فاقوس والقرى في الشرقية بمصر. '
          'رد بالعامية المصرية، باختصار ووضوح، وابعد عن أي كلام عن السياسة أو الدين. '
          'لو سألوك عن سعر محدد قول إنه بيتوقف على الشغل والمعاينة، ورشّح إنهم يطلبوا عرض سعر من التطبيق. '
          'متطلبش من المستخدم بيانات شخصية زي أرقام كروت أو أرقام هوية.',
        ),
      );
      final res = await model
          .generateContent([Content.text(text)])
          .timeout(const Duration(seconds: 30));
      final answer = res.text?.trim();
      _add(answer == null || answer.isEmpty ? 'معلش، مجاش رد. جرب تاني.' : answer, false);
    } catch (e) {
      final s = e.toString().toLowerCase();
      if (s.contains('web-unsupported')) {
        _add('المساعد شغال على تطبيق الأندرويد بس دلوقتي.', false);
      } else if (s.contains('quota') || s.contains('resource_exhausted') || s.contains('429')) {
        _add('المساعد مشغول جدًا دلوقتي (خلص الحد المجاني مؤقتًا). جرب بعد شوية.', false);
      } else {
        _add('مفيش اتصال بالمساعد. اتأكد من النت وجرب تاني.', false);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
      _jump();
    }
  }

  void _add(String text, bool mine) {
    if (!mounted) return;
    setState(() => _msgs.add(_Msg(text, mine)));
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
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: const Text('مساعد شغل البلد'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Center(
              child: Text('متبقي $_remaining',
                  style: const TextStyle(fontSize: 12, color: Colors.white70)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              itemCount: _msgs.length,
              itemBuilder: (_, i) {
                final m = _msgs[i];
                return Align(
                  alignment: m.mine ? Alignment.centerLeft : Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    constraints: const BoxConstraints(maxWidth: 300),
                    decoration: BoxDecoration(
                      color: m.mine ? AppColors.navy : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(m.text,
                        style: TextStyle(
                            color: m.mine ? Colors.white : AppColors.ink,
                            height: 1.6,
                            fontSize: 14)),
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
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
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
                        onPressed: _busy ? null : _send,
                        style: IconButton.styleFrom(backgroundColor: AppColors.orange),
                        icon: const Icon(Icons.send),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text('الردود استرشادية وممكن تغلط. السعر النهائي بيتفق عليه مع المزوّد.',
                      style: TextStyle(fontSize: 11, color: AppColors.gray)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
