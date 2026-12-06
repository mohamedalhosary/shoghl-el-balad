import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';
import '../ui/states.dart';
import 'providers.dart';
import 'services.dart';
import 'orders.dart';
import 'profile.dart';
import 'place.dart';
import 'local.dart';
import 'notifications.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  List<Map<String, dynamic>> _cats = [];
  List<Map<String, dynamic>> _popular = [];
  List<Map<String, dynamic>> _top = [];
  bool _loading = true;
  int _unread = 0;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final cats = await api.catalogTree();
      List<Map<String, dynamic>> popular = [];
      try {
        popular = await api.popularCategories();
      } catch (_) {
        popular = cats.where((c) => c['status'] == 'active').toList();
      }
      final top = await api.searchProviders();
      var unread = _unread;
      try {
        final me = await api.me();
        unread = ((me['unread_notifications'] as num?) ?? 0).toInt();
      } catch (_) {}
      if (!mounted) return;
      setState(() { _cats = cats; _popular = popular; _top = top; _unread = unread; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // الترتيب: الرئيسية ← الخدمات ← طلباتي ← البلد ← حسابي
    final pages = [
      _home(context),
      const AllServicesScreen(),
      const MyOrdersScreen(),
      const LocalFeedScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: _tab == 0 ? (_loading && _cats.isEmpty ? const SkeletonList(count: 5) : _home(context)) : pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        backgroundColor: Colors.white,
        indicatorColor: AppColors.paper,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: 'الخدمات'),
          NavigationDestination(icon: Icon(Icons.list_alt_outlined), selectedIcon: Icon(Icons.list_alt), label: 'طلباتي'),
          NavigationDestination(icon: Icon(Icons.campaign_outlined), selectedIcon: Icon(Icons.campaign), label: 'البلد'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'حسابي'),
        ],
      ),
    );
  }

  Widget _home(BuildContext context) {
    final active = _cats.where((c) => c['status'] == 'active').toList();
    final soon = _cats.where((c) => c['status'] == 'coming_soon').toList();
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(
              children: [
                Container(
                  width: 46, height: 46,
                  decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(14)),
                  alignment: Alignment.center,
                  child: const Text('شغ', style: TextStyle(color: AppColors.orange, fontSize: 17, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('شغل البلد', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                      Text('خدمات فاقوس والقرى', style: TextStyle(color: AppColors.gray, fontSize: 12)),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () async {
                    await Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
                    _load();
                  },
                  icon: Stack(clipBehavior: Clip.none, children: [
                    const Icon(Icons.notifications_none),
                    if (_unread > 0)
                      Positioned(
                        right: -4,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                              color: AppColors.orange, borderRadius: BorderRadius.circular(20)),
                          child: Text('$_unread',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
                        ),
                      ),
                  ]),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlaceScreen())),
                  icon: const Icon(Icons.location_on_outlined),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(22)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('محتاج إيه النهارده؟',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                          child: TextField(
                            controller: _search,
                            textInputAction: TextInputAction.search,
                            decoration: const InputDecoration(
                              hintText: 'دوّر على صنايعي أو خدمة',
                              prefixIcon: Icon(Icons.search),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              filled: false,
                            ),
                            onSubmitted: (v) => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => ProvidersScreen(query: v)),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(74, 52),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => ProvidersScreen(query: _search.text)),
                        ),
                        child: const Text('دوّر'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: ['سباك', 'كهربائي', 'نقل', 'يومية']
                        .map((t) => ActionChip(
                              label: Text(t,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                              backgroundColor: AppColors.navy,
                              side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => ProvidersScreen(query: t)),
                              ),
                            ))
                        .toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('الأكثر طلبًا في منطقتك', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AllServicesScreen())),
                  child: const Text('كل الخدمات', style: TextStyle(color: AppColors.gray)),
                ),
              ],
            ),
            if (_loading)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else
              SizedBox(
                height: 132,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: (_popular.isEmpty ? active : _popular).length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final list = _popular.isEmpty ? active : _popular;
                    final c = list[i];
                    final color = Color((c['color'] as int?) ?? 0xFF1B2440);
                    return InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => CategoryScreen(slug: '${c['slug']}', title: '${c['name_ar'] ?? c['name']}')),
                      ),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 168,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Icon(Icons.handyman_outlined, color: Colors.white70),
                            Text('${c['name_ar'] ?? c['name']}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5, height: 1.3)),
                            Text('${c['available_count'] ?? c['count'] ?? 0} خدمة متاحة',
                                style: const TextStyle(color: Colors.white70, fontSize: 11)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 18),
            const Text('الأعلى تقييماً في فاقوس', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            ..._top.take(4).map((p) => _providerCard(context, p)),
            const SizedBox(height: 10),
            if (soon.isNotEmpty) ...[
              const Text('قريباً', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8, runSpacing: 8,
                children: soon.map((c) => Chip(
                      label: Text('${c['name']}', style: const TextStyle(fontSize: 12, color: AppColors.gray)),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFFE3E7DC)),
                    )).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _providerCard(BuildContext context, Map<String, dynamic> p) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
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
                  radius: 24,
                  backgroundColor: AppColors.navy,
                  child: Text((p['name'] as String).characters.first,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(p['name'] as String, style: const TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(width: 6),
                          if (p['verified'] == true) const Icon(Icons.verified, size: 16, color: AppColors.orange),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text('${p['service']} · ${p['badge']}', style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.star, size: 15, color: AppColors.amber),
                          const SizedBox(width: 3),
                          Text('${p['rating']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          Text(' (${p['reviews']})', style: const TextStyle(color: AppColors.gray, fontSize: 12)),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('يبدأ من', style: TextStyle(color: AppColors.gray, fontSize: 11)),
                    if (((p['from'] as num?) ?? 0) > 0)
                      Text('${p['from']} ج', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))
                    else
                      const Text('حسب الشغل', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}
