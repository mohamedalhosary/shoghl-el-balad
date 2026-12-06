import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';
import 'services.dart' show CategoryScreen;

/// مظهر كل قسم: أيقونة ولون خفيف. (٣ تصميمات مقترحة لشاشة «كل الخدمات»)
class _CatStyle {
  final IconData icon;
  final Color color;
  const _CatStyle(this.icon, this.color);
}

const Map<String, _CatStyle> _styles = {
  'm01': _CatStyle(Icons.handyman_rounded, Color(0xFFE2603A)),
  'm02': _CatStyle(Icons.ac_unit_rounded, Color(0xFF2F80C7)),
  'm03': _CatStyle(Icons.engineering_rounded, Color(0xFFC98A16)),
  'm04': _CatStyle(Icons.cleaning_services_rounded, Color(0xFF2E9E8F)),
  'm05': _CatStyle(Icons.local_shipping_rounded, Color(0xFF5B6FD1)),
  'm06': _CatStyle(Icons.directions_car_rounded, Color(0xFF3D7F5A)),
  'm07': _CatStyle(Icons.agriculture_rounded, Color(0xFF6E9E2F)),
  'm08': _CatStyle(Icons.pets_rounded, Color(0xFFA0662C)),
  'm09': _CatStyle(Icons.grass_rounded, Color(0xFF8A9B2E)),
  'm10': _CatStyle(Icons.celebration_rounded, Color(0xFFD1548B)),
  'm11': _CatStyle(Icons.restaurant_rounded, Color(0xFFCF6A24)),
  'm12': _CatStyle(Icons.school_rounded, Color(0xFF4A78B8)),
  'm13': _CatStyle(Icons.local_hospital_rounded, Color(0xFFC0453E)),
  'm14': _CatStyle(Icons.spa_rounded, Color(0xFFB055A8)),
  'm15': _CatStyle(Icons.yard_rounded, Color(0xFF4C9A63)),
  'm16': _CatStyle(Icons.business_center_rounded, Color(0xFF52678A)),
  'm17': _CatStyle(Icons.router_rounded, Color(0xFF3A7EA8)),
  'm18': _CatStyle(Icons.shield_rounded, Color(0xFF5A5F73)),
  'm19': _CatStyle(Icons.volunteer_activism_rounded, Color(0xFFB4703A)),
  'm20': _CatStyle(Icons.sports_soccer_rounded, Color(0xFF2C8C6B)),
  'm21': _CatStyle(Icons.gavel_rounded, Color(0xFF7A5C3E)),
  'm22': _CatStyle(Icons.mosque_rounded, Color(0xFF2F7A6B)),
  'm23': _CatStyle(Icons.apps_rounded, Color(0xFF657280)),
};

_CatStyle _styleFor(String slug) =>
    _styles[slug] ?? const _CatStyle(Icons.handyman_rounded, AppColors.navy);

class _Cat {
  final String slug;
  final String name;
  final int services;
  final int available;
  final int providers;
  _Cat(this.slug, this.name, this.services, this.available, this.providers);
  bool get hasProvider => available > 0 || providers > 0;
}

/// صفحة المعاينة: بتحمّل الكتالوج الحقيقي وتفتح التصميم المطلوب.
class ServicesDesignPage extends StatefulWidget {
  final String variant;
  const ServicesDesignPage({super.key, required this.variant});

  @override
  State<ServicesDesignPage> createState() => _ServicesDesignPageState();
}

class _ServicesDesignPageState extends State<ServicesDesignPage> {
  List<_Cat> _cats = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await api.catalogTree();
      final list = <_Cat>[];
      for (final c in raw) {
        final slug = '${c['slug'] ?? ''}';
        if (slug.startsWith('zz-')) continue; // أقسام اختبار
        list.add(_Cat(
          slug,
          '${c['name_ar'] ?? c['name'] ?? ''}'.trim(),
          (c['services_count'] as num?)?.toInt() ?? 0,
          (c['available_count'] as num?)?.toInt() ?? 0,
          // بعض ردود الكتالوج مابتجيبش providers_count — بنستخدم عدد الخدمات المتاحة
          (c['providers_count'] as num?)?.toInt() ??
              (c['available_count'] as num?)?.toInt() ??
              0,
        ));
      }
      if (!mounted) return;
      setState(() {
        _cats = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  void _open(_Cat c) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CategoryScreen(slug: c.slug, title: c.name)));
  }

  @override
  Widget build(BuildContext context) {
    final body = _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)))
            : switch (widget.variant) {
                'A' => _DesignA(cats: _cats, onOpen: _open),
                'B' => _DesignB(cats: _cats, onOpen: _open),
                _ => _DesignC(cats: _cats, onOpen: _open),
              };
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(backgroundColor: AppColors.paper, body: body),
    );
  }
}

// ─────────────────────────── A: شبكة كروت ملوّنة ───────────────────────────
class _DesignA extends StatelessWidget {
  final List<_Cat> cats;
  final void Function(_Cat) onOpen;
  const _DesignA({required this.cats, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        const SliverAppBar(
          pinned: true,
          backgroundColor: AppColors.paper,
          title: Text('كل الخدمات', style: TextStyle(fontWeight: FontWeight.w800)),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          sliver: SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE3E7DC)),
              ),
              child: const TextField(
                decoration: InputDecoration(
                  hintText: 'دوّر على قسم أو خدمة',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  prefixIcon: Icon(Icons.search, color: AppColors.gray),
                  filled: false,
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(14, 6, 14, 16 + MediaQuery.of(context).viewPadding.bottom),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 132,
            ),
            delegate: SliverChildBuilderDelegate((_, i) {
              final c = cats[i];
              final st = _styleFor(c.slug);
              return InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => onOpen(c),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.topStart,
                      end: AlignmentDirectional.bottomEnd,
                      colors: [Colors.white, st.color.withValues(alpha: 0.10)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: st.color.withValues(alpha: 0.22)),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            height: 38,
                            width: 38,
                            decoration: BoxDecoration(
                              color: st.color.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(st.icon, size: 21, color: st.color),
                          ),
                          const Spacer(),
                          if (c.hasProvider)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.green.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                const Icon(Icons.check_circle, size: 11, color: AppColors.green),
                                const SizedBox(width: 3),
                                Text('${c.providers} مزوّد',
                                    style: const TextStyle(
                                        fontSize: 9.5,
                                        color: AppColors.green,
                                        fontWeight: FontWeight.w800)),
                              ]),
                            ),
                        ],
                      ),
                      const Spacer(),
                      Text(c.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, height: 1.35, fontWeight: FontWeight.w800, color: AppColors.ink)),
                      const SizedBox(height: 5),
                      Text(
                        c.services == 0
                            ? 'لسه بنجهّز الخدمات'
                            : c.hasProvider
                                ? '${c.available} خدمة متاحة'
                                : '${c.services} خدمة',
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: c.hasProvider ? AppColors.green : AppColors.gray),
                      ),
                    ],
                  ),
                ),
              );
            }, childCount: cats.length),
          ),
        ),
      ],
    );
  }
}

// ───────────────────── B: قائمة أفقية بأغلفة كبيرة ─────────────────────
class _DesignB extends StatelessWidget {
  final List<_Cat> cats;
  final void Function(_Cat) onOpen;
  const _DesignB({required this.cats, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(14, 8, 14, 16 + MediaQuery.of(context).viewPadding.bottom),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 4, top: 6),
          child: Text('كل الخدمات',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.ink)),
        ),
        const Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: Text('اختار القسم اللي محتاجه وحدد الخدمة',
              style: TextStyle(fontSize: 12, color: AppColors.gray)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE3E7DC)),
          ),
          child: const TextField(
            decoration: InputDecoration(
              hintText: 'دوّر على قسم أو خدمة',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              prefixIcon: Icon(Icons.search, color: AppColors.gray),
              filled: false,
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (final c in cats)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => onOpen(c),
              child: Container(
                height: 96,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE7E9E0)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            _styleFor(c.slug).color,
                            _styleFor(c.slug).color.withValues(alpha: 0.68),
                          ],
                        ),
                        borderRadius: const BorderRadius.horizontal(
                            right: Radius.circular(18), left: Radius.zero),
                      ),
                      child: Icon(_styleFor(c.slug).icon, color: Colors.white, size: 34),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(c.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14, height: 1.35, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          Row(children: [
                            if (c.hasProvider)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.green.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text('متاح الآن · ${c.providers} مزوّد',
                                    style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.green,
                                        fontWeight: FontWeight.w800)),
                              )
                            else
                              Text('${c.services} خدمة — قريبًا',
                                  style: const TextStyle(fontSize: 10.5, color: AppColors.gray)),
                          ]),
                        ],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(left: 10),
                      child: Icon(Icons.chevron_left, color: AppColors.gray),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ───────────────── C: شرائح تصنيف + قائمة مضغوطة ─────────────────
class _DesignC extends StatefulWidget {
  final List<_Cat> cats;
  final void Function(_Cat) onOpen;
  const _DesignC({required this.cats, required this.onOpen});

  @override
  State<_DesignC> createState() => _DesignCState();
}

class _DesignCState extends State<_DesignC> {
  int _filter = 0; // 0 الكل · 1 فيه مزوّدين · 2 لسه

  @override
  Widget build(BuildContext context) {
    final shown = switch (_filter) {
      1 => widget.cats.where((c) => c.hasProvider).toList(),
      2 => widget.cats.where((c) => !c.hasProvider).toList(),
      _ => widget.cats,
    };
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 14, 16, 18),
          decoration: const BoxDecoration(
            color: AppColors.navy,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('كل الخدمات',
                  style: TextStyle(
                      color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('${widget.cats.length} قسم · ${widget.cats.where((c) => c.hasProvider).length} فيهم مزوّدين',
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const TextField(
                  decoration: InputDecoration(
                    hintText: 'دوّر على قسم أو خدمة',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    prefixIcon: Icon(Icons.search, color: AppColors.gray),
                    filled: false,
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            children: [
              for (final (i, label) in const [
                (0, 'الكل'),
                (1, 'فيه مزوّدين'),
                (2, 'لسه بنجهّز')
              ])
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _filter = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: _filter == i ? AppColors.orange : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: _filter == i ? AppColors.orange : const Color(0xFFE3E7DC)),
                      ),
                      child: Text(label,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _filter == i ? Colors.white : AppColors.ink)),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.fromLTRB(14, 4, 14, 16 + MediaQuery.of(context).viewPadding.bottom),
            itemCount: shown.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final c = shown[i];
              final st = _styleFor(c.slug);
              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => widget.onOpen(c),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: st.color.withValues(alpha: 0.18)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        height: 34,
                        width: 34,
                        decoration: BoxDecoration(
                          color: st.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(st.icon, size: 18, color: st.color),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 8),
                      if (c.hasProvider)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.green.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text('${c.providers} مزوّد',
                              style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.green,
                                  fontWeight: FontWeight.w800)),
                        )
                      else
                        Text('${c.services} خدمة',
                            style: const TextStyle(fontSize: 10.5, color: AppColors.gray)),
                      const Icon(Icons.chevron_left, size: 18, color: AppColors.gray),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
