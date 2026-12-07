import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';
import '../ui/states.dart';

/// القسم المحلي: أخبار البلد والقرى، فرص اليومية، الإعلانات والفعاليات
class LocalFeedScreen extends StatefulWidget {
  const LocalFeedScreen({super.key});
  @override
  State<LocalFeedScreen> createState() => _LocalFeedScreenState();
}

class _LocalFeedScreenState extends State<LocalFeedScreen> {
  String? _kind;
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  static const _kinds = [
    {'code': null, 'label': 'الكل'},
    {'code': 'news', 'label': 'أخبار'},
    {'code': 'job', 'label': 'فرص يومية'},
    {'code': 'ad', 'label': 'إعلانات'},
    {'code': 'event', 'label': 'فعاليات'},
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final items = await api.localFeed(kind: _kind);
      if (!mounted) return;
      setState(() { _items = items; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _loading = false; });
    }
  }

  String _when(dynamic v) {
    final s = v?.toString();
    if (s == null || s.isEmpty) return '';
    final d = DateTime.tryParse(s)?.toLocal();
    if (d == null) return s;
    return '${d.day}/${d.month}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('البلد')),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _kinds.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final k = _kinds[i];
                final selected = _kind == k['code'];
                return ChoiceChip(
                  label: Text(k['label'] as String),
                  selected: selected,
                  onSelected: (_) {
                    setState(() => _kind = k['code'] as String?);
                    _load();
                  },
                  backgroundColor: Colors.white,
                  selectedColor: AppColors.navy,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: _loading
                ? const SkeletonList(count: 4)
                : _error != null
                    ? ErrorView(message: _error!, onRetry: _load)
                    : _items.isEmpty
                        ? EmptyState(
                            icon: Icons.campaign_outlined,
                            title: 'لسه مفيش حاجة في القسم ده',
                            subtitle: 'أول ما ينزل خبر أو فرصة شغل في قريتك هتلاقيها هنا.',
                            actionLabel: 'حدّث',
                            onAction: _load,
                          )
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                              itemCount: _items.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final p = _items[i];
                                final title = (p['title'] ?? p['name'] ?? '').toString();
                                final body = (p['body'] ?? p['description'] ?? '').toString();
                                final kind = (p['kind'] ?? p['type'] ?? '').toString();
                                return Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(20)),
                                          child: Text(_kindLabel(kind), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.navy)),
                                        ),
                                        const Spacer(),
                                        Text(_when(p['published_at'] ?? p['created_at']),
                                            style: const TextStyle(color: AppColors.gray, fontSize: 11)),
                                      ]),
                                      const SizedBox(height: 8),
                                      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                                      if (body.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(body,
                                            maxLines: 4,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(color: AppColors.gray, fontSize: 13, height: 1.7)),
                                      ],
                                      if (p['village_name'] != null || p['area_name'] != null) ...[
                                        const SizedBox(height: 8),
                                        Row(children: [
                                          const Icon(Icons.location_on_outlined, size: 14, color: AppColors.gray),
                                          const SizedBox(width: 4),
                                          Text('${p['village_name'] ?? p['area_name']}',
                                              style: const TextStyle(color: AppColors.gray, fontSize: 11)),
                                        ]),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  String _kindLabel(String kind) {
    switch (kind) {
      case 'news': return 'خبر';
      case 'job': return 'فرصة شغل';
      case 'ad': return 'إعلان';
      case 'event': return 'فعالية';
      default: return 'البلد';
    }
  }
}
