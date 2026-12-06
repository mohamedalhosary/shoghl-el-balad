import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';

class PlaceScreen extends StatefulWidget {
  const PlaceScreen({super.key});
  @override
  State<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends State<PlaceScreen> {
  List<Map<String, dynamic>> _govs = [];
  bool _loading = true;
  String? _loadError;
  String? _govId;
  String? _areaId;
  String? _villageId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// بنحمّل شجرة الأماكن وبنعلّم على المكان المحفوظ، عشان الشاشة تفتح على اختيارك الحالي.
  Future<void> _load() async {
    setState(() { _loading = true; _loadError = null; });
    try {
      final v = await api.places();
      String? gov;
      String? area;
      String? village;
      try {
        final me = await api.me();
        final p = (me['profile'] as Map?)?.cast<String, dynamic>() ?? me;
        gov = p['governorate_id']?.toString();
        area = p['area_id']?.toString();
        village = p['village_id']?.toString();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _govs = v;
        _govId = gov ?? (v.isEmpty ? null : v.first['id'] as String);
        _areaId = area;
        _villageId = village;
        _loading = false;
        if (v.isEmpty) _loadError = 'مفيش مناطق متاحة دلوقتي.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final gov = _govs.isEmpty ? null : _govs.firstWhere((g) => g['id'] == _govId, orElse: () => _govs.first);
    final areas = (gov?['areas'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final area = areas.where((a) => a['id'] == _areaId).isEmpty ? null : areas.firstWhere((a) => a['id'] == _areaId);
    final villages = (area?['villages'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('اختار مكانك')),
        body: const Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text('بنجيب المحافظات والمراكز…', style: TextStyle(color: AppColors.gray)),
          ]),
        ),
      );
    }
    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('اختار مكانك')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.cloud_off, size: 44, color: AppColors.gray),
              const SizedBox(height: 12),
              Text(_loadError!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.gray, height: 1.7)),
              const SizedBox(height: 16),
              FilledButton(onPressed: _load, child: const Text('جرّب تاني')),
            ]),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('اختار مكانك')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('عشان نعرضلك الصنايعية اللي بيخدموا عندك',
              style: TextStyle(color: AppColors.gray)),
          const SizedBox(height: 20),
          _section('المحافظة'),
          ..._govs.map((g) => _tile(g['name'] as String, _govId == g['id'], () {
                setState(() { _govId = g['id'] as String; _areaId = null; _villageId = null; });
              })),
          if (areas.isNotEmpty) ...[
            const SizedBox(height: 18),
            _section('المركز / المدينة'),
            ...areas.map((a) => _tile(a['name'] as String, _areaId == a['id'], () {
                  setState(() { _areaId = a['id'] as String; _villageId = null; });
                })),
          ],
          if (villages.isNotEmpty) ...[
            const SizedBox(height: 18),
            _section('القرية'),
            ...villages.map((v) => _tile(v['name'] as String, _villageId == v['id'], () {
                  setState(() => _villageId = v['id'] as String);
                })),
          ],
          const SizedBox(height: 28),
          FilledButton(
            onPressed: (_govId == null)
                ? null
                : () async {
                    // الحفظ على السيرفر محتاج تسجيل دخول. لو المستخدم لسه مش داخل
                    // (شاشة المكان بتظهر قبل الدخول) منقفلش الطريق عليه: بنكمّل
                    // والمكان بيتحفظ أول ما يسجّل.
                    try {
                      await api.setPlace(_govId, _areaId, _villageId);
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text('هنحفظ مكانك بعد ما تسجّل الدخول')));
                      }
                    }
                    if (!context.mounted) return;
                    Navigator.of(context).maybePop();
                  },
            child: const Text('احفظ مكاني'),
          ),
        ],
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
      );

  Widget _tile(String name, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: selected ? AppColors.navy : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? AppColors.navy : const Color(0xFFE3E7DC)),
            ),
            child: Row(
              children: [
                Expanded(child: Text(name,
                    style: TextStyle(color: selected ? Colors.white : AppColors.ink, fontWeight: FontWeight.w700))),
                if (selected) const Icon(Icons.check_circle, color: AppColors.orange, size: 20),
              ],
            ),
          ),
        ),
      );
}
