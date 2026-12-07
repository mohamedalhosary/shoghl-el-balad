import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';

/// محادثة الطلب: العميل والمزوّد بيتكلموا على نفس الطلب.
class ChatSheet extends StatefulWidget {
  final String orderId;
  final String title;
  const ChatSheet({super.key, required this.orderId, this.title = 'المحادثة'});

  @override
  State<ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<ChatSheet> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _msgs = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await api.orderDetail(widget.orderId);
      if (!mounted) return;
      setState(() {
        final uid = api.userId;
        _msgs = ((d['messages'] as List?) ?? const []).map((e) {
          final m = (e as Map).cast<String, dynamic>();
          m['mine'] = m['mine'] == true ||
              (uid != null && m['sender_id'] != null && m['sender_id'].toString() == uid);
          return m;
        }).toList();
        _loading = false;
      });
      _toBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _loading = false; });
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await api.sendMessage(widget.orderId, text);
      _input.clear();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _time(dynamic v) {
    final s = v?.toString();
    final dt = s == null ? null : DateTime.tryParse(s)?.toLocal();
    if (dt == null) return '';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // ارتفاع الشيت لازم ياخد باله من الكيبورد ومن شريط التنقل السفلي،
    // وإلا صف الإدخال بيتقطع تحته.
    final bottomInset = media.viewInsets.bottom + media.viewPadding.bottom;
    final maxH = (media.size.height - media.padding.top - 40).clamp(320.0, media.size.height);
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: (media.size.height * 0.72).clamp(320.0, maxH),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Row(children: [
              const Icon(Icons.chat_bubble_outline, color: AppColors.navy, size: 20),
              const SizedBox(width: 8),
              Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const Spacer(),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ]),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text(_error!, style: const TextStyle(color: AppColors.gray)))
                    : _msgs.isEmpty
                        ? const Center(
                            child: Text('لسه مفيش كلام بينكم. ابدأ واتفقوا على الميعاد والتفاصيل. الكلام هنا محفوظ، ولو حصل خلاف بنرجع له.',
                                style: TextStyle(color: AppColors.gray, fontSize: 13)))
                        : ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.all(12),
                            itemCount: _msgs.length,
                            itemBuilder: (_, i) {
                              final m = _msgs[i];
                              final mine = m['mine'] == true;
                              return Align(
                                alignment: mine ? Alignment.centerLeft : Alignment.centerRight,
                                child: Container(
                                  margin: const EdgeInsets.symmetric(vertical: 4),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                  constraints: const BoxConstraints(maxWidth: 280),
                                  decoration: BoxDecoration(
                                    color: mine ? AppColors.navy : Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('${m['body'] ?? ''}',
                                          style: TextStyle(
                                              color: mine ? Colors.white : AppColors.ink,
                                              fontSize: 14,
                                              height: 1.5)),
                                      const SizedBox(height: 2),
                                      Text(_time(m['created_at']),
                                          style: TextStyle(
                                              color: mine ? Colors.white60 : AppColors.gray,
                                              fontSize: 10)),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      minLines: 1,
                      maxLines: 4,
                      style: const TextStyle(fontSize: 14),
                      decoration: const InputDecoration(
                        hintText: 'اكتب رسالتك هنا',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(22)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 46,
                    height: 46,
                    child: IconButton.filled(
                      tooltip: 'إرسال',
                      onPressed: _sending ? null : _send,
                      icon: _sending
                          ? const SizedBox(
                              width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
