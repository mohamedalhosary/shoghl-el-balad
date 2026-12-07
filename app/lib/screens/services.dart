import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';
import '../ui/states.dart';
import 'providers.dart';
import 'orders.dart';

/// ألوان ونصوص حالات توفر الخدمة (زي ما هي في دليل التصنيفات).
class ServiceState {
  static const available = 'available';
  static const noProvider = 'no_provider';
  static const soon = 'soon';
  static const disabled = 'disabled';
  static const needsVerified = 'needs_verified';
  static const otherAreas = 'other_areas';

  static String label(String? s) {
    switch (s) {
      case available:
        return 'متاحة في منطقتك';
      case noProvider:
        return 'مفيش مزوّد متاح دلوقتي';
      case soon:
        return 'مفيش مزوّد متاح دلوقتي';
      case disabled:
        return 'مش متاحة للحجز دلوقتي';
      case needsVerified:
        return 'تحتاج مزوّد موثق';
      case otherAreas:
        return 'متاحة في مناطق تانية';
      default:
        return '';
    }
  }

  static Color color(String? s) {
    switch (s) {
      case available:
        return const Color(0xFF1E7D46);
      case noProvider:
      case otherAreas:
        return AppColors.orange;
      case needsVerified:
        return AppColors.navy;
      default:
        return AppColors.gray;
    }
  }

  static IconData icon(String? s) {
    switch (s) {
      case available:
        return Icons.check_circle;
      case noProvider:
        return Icons.person_search;
      case soon:
        return Icons.schedule;
      case needsVerified:
        return Icons.verified_user_outlined;
      case otherAreas:
        return Icons.map_outlined;
      default:
        return Icons.block;
    }
  }
}

Widget stateChip(String? state, {bool small = false, String? text}) {
  final c = ServiceState.color(state);
  return Container(
    padding: EdgeInsets.symmetric(horizontal: small ? 8 : 10, vertical: small ? 3 : 5),
    decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(ServiceState.icon(state), size: small ? 11 : 13, color: c),
      const SizedBox(width: 4),
      Flexible(
        child: Text((text != null && text.trim().isNotEmpty) ? text.trim() : ServiceState.label(state),
            style: TextStyle(color: c, fontSize: small ? 10 : 11, fontWeight: FontWeight.w700)),
      ),
    ]),
  );
}

/// كل الخدمات: الأقسام الرئيسية الـ23 في شبكة منظمة.
class AllServicesScreen extends StatefulWidget {
  const AllServicesScreen({super.key});

  @override
  State<AllServicesScreen> createState() => _AllServicesScreenState();
}

class _AllServicesScreenState extends State<AllServicesScreen> {
  List<Map<String, dynamic>> _cats = [];
  bool _loading = true;
  bool _needsArea = false;
  String? _error;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (await api.needsHomeArea()) {
        if (!mounted) return;
        setState(() {
          _needsArea = true;
          _loading = false;
        });
        return;
      }
      _needsArea = false;
      final v = await api.catalogTree(villageId: await catalogScope());
      if (!mounted) return;
      setState(() {
        _cats = v;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _q.isEmpty
        ? _cats
        : _cats.where((c) => '${c['name_ar']}'.contains(_q)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('كل الخدمات')),
      body: RefreshIndicator(
        onRefresh: _load,
        // padding سفلي بيسيب مساحة لشريط تنقل النظام عشان مايغطيش آخر الكروت
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            TextField(
              decoration: const InputDecoration(
                hintText: 'دوّر على قسم أو خدمة',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _q = v.trim()),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
            else if (_needsArea)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: NeedsAreaView(onPicked: _load),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.all(30),
                child: ErrorView(message: _error!, onRetry: _load),
              )
            else if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: Text('مفيش قسم بالاسم ده', style: TextStyle(color: AppColors.gray))),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.35,
                ),
                itemBuilder: (_, i) {
                  final c = items[i];
                  final active = c['status'] == 'active';
                  final avail = (c['available_count'] as num?)?.toInt() ?? 0;
                  return InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => CategoryScreen(slug: '${c['slug']}', title: '${c['name_ar']}'))),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE7E9E0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Icon(Icons.handyman_outlined, size: 18, color: AppColors.navy),
                            const Spacer(),
                            if (avail == 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                    color: AppColors.orange.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10)),
                                child: const Text('مفيش مزوّد',
                                    style: TextStyle(fontSize: 9, color: AppColors.orange)),
                              ),
                          ]),
                          const Spacer(),
                          Text('${c['name_ar']}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, height: 1.4)),
                          const SizedBox(height: 4),
                          Text(
                              ((c['services_count'] as num?)?.toInt() ?? 0) == 0
                                  ? 'لسه بنجهّز الخدمات هنا'
                                  : avail > 0
                                      ? '$avail خدمة متاحة من ${c['services_count'] ?? 0}'
                                      : '${c['services_count'] ?? 0} خدمة — تقدر تطلبها',
                              style: const TextStyle(color: AppColors.gray, fontSize: 10)),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// صفحة قسم رئيسي: الأقسام الفرعية والخدمات وحالة كل خدمة.
class CategoryScreen extends StatefulWidget {
  final String slug;
  final String? title;
  const CategoryScreen({super.key, required this.slug, this.title = ''});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  Map<String, dynamic>? _d;
  bool _loading = true;
  bool _needsArea = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final v = await api.categoryDetail(widget.slug);
      if (!mounted) return;
      setState(() {
        _d = v;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  /// اسم القسم: من البيانات المحمّلة، ولو مش موجود نستخدم اللي جاي مع الشاشة.
  String get _title {
    final loaded = (_d?['category'] as Map?)?['name_ar']?.toString();
    final passed = widget.title?.toString();
    for (final v in [loaded, passed]) {
      if (v != null && v.isNotEmpty && v != 'null') return v;
    }
    return 'القسم';
  }

  @override
  Widget build(BuildContext context) {
    final cat = (_d?['category'] as Map?)?.cast<String, dynamic>() ?? {};
    final services = ((_d?['services'] as List?) ?? []).cast<Map<String, dynamic>>();
    final subs = ((_d?['subcategories'] as List?) ?? []).cast<Map<String, dynamic>>();
    final available = services.where((s) => s['state'] == ServiceState.available).toList();
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_loading)
              const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
            else if (_needsArea)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: NeedsAreaView(onPicked: _load),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.all(30),
                child: ErrorView(message: _error!, onRetry: _load),
              )
            else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(20)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${cat['name_ar'] ?? widget.title}',
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('${available.length} خدمة متاحة في منطقتك من ${services.length}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ProvidersScreen(categorySlug: widget.slug, title: widget.title))),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('اطلب خدمة'),
                  ),
                ]),
              ),
              if (subs.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text('أقسام فرعية', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: subs
                      .map((s) => ActionChip(
                            label: Text('${s['name_ar']} (${s['services_count'] ?? 0})',
                                style: const TextStyle(fontSize: 11)),
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => CategoryScreen(
                                    slug: '${s['slug']}', title: '${s['name_ar']}'))),
                          ))
                      .toList(),
                ),
              ],
              const SizedBox(height: 18),
              if (services.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE7E9E0)),
                  ),
                  child: Column(children: [
                    const Icon(Icons.construction_outlined, size: 34, color: AppColors.orange),
                    const SizedBox(height: 10),
                    const Text('لسه بنجهّز الخدمات هنا',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 6),
                    Text(
                      'القسم ده مفتوح في التطبيق بس الخدمات جواه لسه بتتضاف. لو محتاج شغلانة معينة فيه، كلّمنا من «حسابي ← المساعدة» وهنوصلها بأسرع وقت.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.gray, fontSize: 12, height: 1.6),
                    ),
                  ]),
                )
              else ...[
              const Text('الخدمات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 8),
              ...services.map((s) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                    child: ListTile(
                      title: Text('${s['name_ar']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: stateChip(s['state'] as String?, small: true,
                            text: (s['availability_message'] ?? s['availability_note'] ?? '').toString()),
                      ),
                      trailing: const Icon(Icons.chevron_left, color: AppColors.gray),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => ServiceScreen(service: s, categoryTitle: _title))),
                    ),
                  )),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// صفحة خدمة محددة: حالتها وزر الطلب أو التنبيه عند التوفر.
class ServiceScreen extends StatefulWidget {
  final Map<String, dynamic> service;
  final String categoryTitle;
  const ServiceScreen({super.key, required this.service, required this.categoryTitle});

  @override
  State<ServiceScreen> createState() => _ServiceScreenState();
}

class _ServiceScreenState extends State<ServiceScreen> {
  bool _busy = false;
  String? _availMsg;

  @override
  void initState() {
    super.initState();
    _loadAvailability();
  }

  /// رسالة التوفّر من الباك اند (svc_service_availability) — بنعرضها زي ما هي.
  Future<void> _loadAvailability() async {
    try {
      final a = await api.serviceAvailability('${widget.service['id']}');
      final m = (a['message'] ?? '').toString().trim();
      if (mounted && m.isNotEmpty) setState(() => _availMsg = m);
    } catch (_) {}
  }

  Future<void> _watch() async {
    setState(() => _busy = true);
    try {
      final on = await api.watchService('${widget.service['id']}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(on ? 'هيوصلك إشعار أول ما يتوفر مزوّد للخدمة دي' : 'اتلغى التنبيه')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final state = s['state'] as String?;
    final hasProviders = ((s['providers_total'] as num?)?.toInt() ?? 0) > 0;
    return Scaffold(
      appBar: AppBar(title: Text('${s['name_ar']}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s['name_ar']}',
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(widget.categoryTitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 12),
              stateChip(state, text: _availMsg),
            ]),
          ),
          const SizedBox(height: 16),
          // الطلب دايمًا متاح: العميل يقدر يبعت طلب مفتوح يستقبل عروض من أي مزوّد،
          // حتى لو فيه مزوّدين مسجّلين — مش بنقفل الطلب على المستخدم.
          FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => CreateOrderScreen(
                        providerId: null,
                        providerName: 'مزوّدين الخدمة',
                        serviceId: '${s['id']}',
                        serviceName: '${s['name_ar']}',
                      ))),
              icon: const Icon(Icons.send_outlined, size: 18),
              label: const Text('اطلب الخدمة'),
            ),
          if (hasProviders)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ProvidersScreen(serviceId: '${s['id']}', title: '${s['name_ar']}'))),
                icon: const Icon(Icons.person_search, size: 18),
                label: const Text('شوف المزوّدين'),
              ),
            ),
          if (state != ServiceState.available)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _watch,
                icon: const Icon(Icons.notifications_active_outlined, size: 18),
                label: const Text('عرّفني لما تتوفر'),
              ),
            ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('الخدمة دي بتشمل إيه', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 8),
              Text(
                state == ServiceState.soon
                    ? 'مفيش مزوّد مسجل للخدمة دي في منطقتك دلوقتي. سجّل طلبك عادي وهيفضل مفتوح لحد ما مزوّد يستلمه، أو سجّل تنبيه وهنبلغك أول ما يتوفر.'
                    : hasProviders
                        ? 'مزوّدين معتمدين بيقدّموا الخدمة دي. ابعت طلبك وحدد التفاصيل والميعاد، وهتستقبل عروض أسعار تقارنها.'
                        : 'لسه مفيش مزوّد مسجل للخدمة دي في منطقتك. سجّل تنبيه وهنبلغك أول ما يتوفر.',
                style: const TextStyle(color: AppColors.gray, height: 1.8, fontSize: 12),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}
