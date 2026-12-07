import 'package:flutter/material.dart';
import '../data/api.dart';
import '../ui/pricing.dart';
import '../theme.dart';
import '../ui/states.dart';
import 'orders.dart';
import 'reports.dart';

class ProvidersScreen extends StatefulWidget {
  final String? categorySlug;
  final String? query;
  final String? title;
  final String? serviceId;
  const ProvidersScreen({super.key, this.categorySlug, this.query, this.title, this.serviceId});
  @override
  State<ProvidersScreen> createState() => _ProvidersScreenState();
}

class _ProvidersScreenState extends State<ProvidersScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _needsArea = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      if (await api.needsHomeArea()) {
        if (!mounted) return;
        setState(() { _needsArea = true; _loading = false; });
        return;
      }
      _needsArea = false;
    } catch (_) {}
    try {
      final v = await api.searchProviders(categorySlug: widget.categorySlug, q: widget.query, serviceId: widget.serviceId);
      if (!mounted) return;
      setState(() { _items = v; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = friendlyError(e); _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? (widget.query != null ? 'نتائج: ${widget.query}' : 'كل المزوّدين'))),
      body: _loading
          ? const SkeletonList()
          : _needsArea
              ? NeedsAreaView(onPicked: _load)
              : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : _items.isEmpty
                  ? EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'مفيش نتايج قريبة منك.',
                      subtitle: 'جرّب تدوّر باسم تاني، أو وسّع البحث على القرى اللي حواليك.',
                      actionLabel: 'جرّب تاني',
                      onAction: _load,
                    )
                  : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final p = _items[i];
                return InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => ProviderProfileScreen(providerId: p['id'] as String)),
                  ),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 26, backgroundColor: AppColors.navy,
                          child: Text((p['name'] as String).characters.first,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p['name'] as String, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                              Text('${p['service'] ?? ''} · ${p['village'] ?? ''}',
                                  style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                              const SizedBox(height: 4),
                              Row(children: [
                                const Icon(Icons.star, size: 15, color: AppColors.amber),
                                Text(' ${p['rating']} (${p['reviews']})',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                              ]),
                            ],
                          ),
                        ),
                        Text(providerPriceLabel(p),
                            textAlign: TextAlign.end,
                            style: const TextStyle(color: AppColors.gray, fontSize: 11, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class ProviderProfileScreen extends StatefulWidget {
  final String providerId;
  const ProviderProfileScreen({super.key, required this.providerId});
  @override
  State<ProviderProfileScreen> createState() => _ProviderProfileScreenState();
}

class _ProviderProfileScreenState extends State<ProviderProfileScreen> {
  Map<String, dynamic>? _p;
  bool _fav = false;

  Future<void> _toggleFav() async {
    try {
      final v = await api.favoriteToggle(widget.providerId);
      if (mounted) setState(() => _fav = v);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  void initState() {
    super.initState();
    api.providerDetail(widget.providerId).then((v) {
      if (mounted) setState(() => _p = v);
    });
    api.isFavorite(widget.providerId).then((v) {
      if (mounted) setState(() => _fav = v);
    }).catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final services = (p['services'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    num? minPrice;
    for (final s in services) {
      final m = RegExp(r'\d+').firstMatch('${s['price'] ?? ''}');
      final v = m == null ? null : num.tryParse(m.group(0)!);
      if (v != null && v > 0 && (minPrice == null || v < minPrice)) minPrice = v;
    }
    final reviews = (p['reviews_list'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 44, 16, 24),
            decoration: const BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 38, backgroundColor: Colors.white,
                  child: Text((p['name'] as String).characters.first,
                      style: const TextStyle(color: AppColors.navy, fontSize: 26, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(p['name'] as String,
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                    if (p['verified'] == true) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.verified, color: AppColors.orange, size: 18),
                    ],
                  ],
                ),
                Text('${p['service']} · ${p['village']} · ${p['years']} سنة خبرة',
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: _toggleFav,
                      icon: Icon(_fav ? Icons.favorite : Icons.favorite_border,
                          size: 16, color: _fav ? Colors.redAccent : Colors.white70),
                      label: Text(_fav ? 'في المفضلة' : 'ضيف للمفضلة',
                          style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ),
                    TextButton.icon(
                      onPressed: () => openReportSheet(
                        context,
                        targetType: 'provider',
                        targetId: widget.providerId,
                        title: 'المزوّد',
                      ),
                      icon: const Icon(Icons.flag_outlined, size: 16, color: Colors.white70),
                      label: const Text('بلّغ',
                          style: TextStyle(color: Colors.white70, fontSize: 11)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 8, children: [
                  _chip(p['badge'] as String? ?? 'موثّق'),
                  _chip(p['available'] == true ? 'متاح دلوقتي' : 'مشغول'),
                ]),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _stat('${p['completed']}', 'خدمة خلصت'),
                    _stat('${p['accept']}%', 'قبول الطلبات'),
                    _stat('${p['reply_min']} د', 'وقت الرد'),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.star, color: AppColors.amber, size: 18),
                  Text(' ${p['rating']} · ${p['reviews']} تقييم',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 16),
                const Text('الخدمات والأسعار', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                ...services.map((s) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(s['note'] as String? ?? '', style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                              ],
                            ),
                          ),
                          Text(servicePriceLabel(s),
                              textAlign: TextAlign.end,
                              style: const TextStyle(color: AppColors.gray, fontSize: 12, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    )),
                // قسم التقييمات بيظهر بس لو فيه تقييم فعلي — مفيش عنوان فاضي.
                if (reviews.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text('آخر تقييم', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                ],
                ...reviews.map((r) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Text(r['name'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(width: 8),
                            Text('· ${r['when']}', style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                            const Spacer(),
                            Row(children: List.generate((r['stars'] as int?) ?? 5,
                                (_) => const Icon(Icons.star, size: 14, color: AppColors.amber))),
                          ]),
                          const SizedBox(height: 6),
                          Text(r['text'] as String),
                        ],
                      ),
                    )),
                const SizedBox(height: 90),
              ],
            ),
          ),
        ],
      ),
      // SafeArea عشان شريط تنقل النظام ما يغطّيش الزرار السفلي.
      bottomSheet: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: Container(
          color: AppColors.paper,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          // السعر في سطر لوحده فوق الزرار — مش جنبه، عشان الزرار مايتقطعش.
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(providerPriceLabel(p),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.gray, fontSize: 11, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: FilledButton(
                onPressed: services.isEmpty
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => CreateOrderScreen(
                            providerId: widget.providerId,
                            providerName: p['name'] as String,
                            serviceId: services.first['id'] as String,
                            categoryId: p['category_id'] as String?,
                            serviceName: services.first['name'] as String? ?? (p['service'] as String? ?? ''),
                          ),
                        )),
                  child: Text(services.isEmpty ? 'مفيش خدمة محددة' : 'اطلب دلوقتي'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 11)),
      );

  Widget _stat(String value, String label) => Column(
        children: [
          Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      );
}
