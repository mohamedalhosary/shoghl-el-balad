import 'package:flutter/material.dart';
import '../data/api.dart';
import '../theme.dart';

/// شاشة «اختار مكانك» — تنقّل بالمستويات (محافظة ← مركز/مدينة ← قرية)،
/// صفوف مسطّحة زي التصميم المرجعي: اسم على اليمين وتحته النوع، ودايرة اختيار
/// على الشمال، وأول صف دايمًا «كل …» لاختيار المستوى كله.
class PlaceScreen extends StatefulWidget {
  const PlaceScreen({super.key, this.popOnSave = true});
  final bool popOnSave;

  @override
  State<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends State<PlaceScreen> {
  List<Map<String, dynamic>> _govs = [];
  bool _loading = true;
  String? _loadError;
  String? _govId;
  String? _areaId; // المستوى اللي فاتحينه دلوقتي (مركز/مدينة)
  String? _villageId; // المحفوظ حاليًا
  String _query = '';

  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// بنحمّل الشجرة كلها مرة واحدة، وبنعلّم على المكان المحفوظ لو المستخدم داخل.
  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final v = await api.places().timeout(const Duration(seconds: 10));
      String? gov;
      String? village;
      try {
        final me = await api.me().timeout(const Duration(seconds: 6));
        final p = (me['profile'] as Map?)?.cast<String, dynamic>() ?? me;
        gov = p['governorate_id']?.toString();
        village = p['village_id']?.toString();
      } catch (_) {
        // مش مسجّل دخول — بنكمل بالمحافظة الأولى وبيتحفظ أول ما يسجّل.
      }
      if (!mounted) return;
      setState(() {
        _govs = v;
        _govId = gov ?? (v.isEmpty ? null : v.first['id'] as String);
        // لو عنده مركز محفوظ، بنفتح على قايمة قرى المركز على طول.
        _areaId = null;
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

  Map<String, dynamic>? get _gov {
    if (_govs.isEmpty) return null;
    return _govs.firstWhere((g) => g['id'] == _govId, orElse: () => _govs.first);
  }

  /// المراكز والمدن بس — القرى مالهاش مكان في مستوى المحافظة.
  List<Map<String, dynamic>> get _areas {
    final all = (_gov?['areas'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    return all.where((a) {
      final k = (a['kind'] ?? '').toString();
      return k == 'markaz' || k == 'city';
    }).toList();
  }

  Map<String, dynamic>? get _area {
    for (final a in _areas) {
      if (a['id'] == _areaId) return a;
    }
    return null;
  }

  List<Map<String, dynamic>> get _villages {
    final a = _area;
    if (a == null) return [];
    return (a['villages'] as List?)?.cast<Map<String, dynamic>>() ?? [];
  }

  String get _govName => (_gov?['name'] ?? '').toString();
  String get _areaName => (_area?['name'] ?? '').toString();
  String get _areaType => (_area?['kind'] == 'city') ? 'مدينة' : 'مركز';

  /// اسم المستوى اللي احنا فيه — بيتحط في العنوان.
  String get _title => _areaId == null ? 'محافظة $_govName' : '$_areaType $_areaName';

  String get _subtitle => _areaId == null
      ? 'اختار المركز، أو اختار محافظة $_govName كلها'
      : 'اختار القرية، أو اختار $_areaType $_areaName كلها';

  /// الحفظ: بنبعت المستوى اللي اختاره. لو لسه مش مسجّل بنكمّل عادي.
  Future<void> _save({String? areaId, String? villageId}) async {
    try {
      await api.setPlace(_govId, areaId, villageId);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('هنحفظ مكانك بعد ما تسجّل الدخول')),
        );
      }
    }
    if (!mounted) return;
    if (widget.popOnSave) {
      Navigator.of(context).maybePop(true);
    } else {
      setState(() {});
    }
  }

  void _back() {
    if (_areaId != null) {
      setState(() {
        _areaId = null;
        _query = '';
        _searchCtrl.clear();
      });
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: _bar(title: 'اختار مكانك', subtitle: null, onBack: () => Navigator.of(context).maybePop()),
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
        backgroundColor: Colors.white,
        appBar: _bar(title: 'اختار مكانك', subtitle: null, onBack: () => Navigator.of(context).maybePop()),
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

    final rows = <Widget>[];
    if (_areaId == null) {
      // مستوى المحافظة: «كل المحافظة» ثم المراكز والمدن.
      final all = 'كل محافظة $_govName';
      if (_query.isEmpty || all.contains(_query)) {
        rows.add(_allRow(
          label: all,
          selected: _villageId == null && _isGovSelected,
          onTap: () => _save(),
        ));
      }
      for (final a in _areas) {
        final name = (a['name'] ?? '').toString();
        if (_query.isNotEmpty && !name.contains(_query)) continue;
        rows.add(_placeRow(
          name: name,
          type: (a['kind'] == 'city') ? 'مدينة' : 'مركز',
          selected: _isAreaSelected(a['id'] as String),
          onTap: () {
            setState(() {
              _areaId = a['id'] as String;
              _query = '';
              _searchCtrl.clear();
            });
          },
        ));
      }
    } else {
      final all = 'كل $_areaType $_areaName';
      if (_query.isEmpty || all.contains(_query)) {
        rows.add(_allRow(
          label: all,
          selected: _villageId == null && _isAreaSelected(_areaId!),
          onTap: () => _save(areaId: _areaId),
        ));
      }
      for (final v in _villages) {
        final name = (v['name'] ?? '').toString();
        if (_query.isNotEmpty && !name.contains(_query)) continue;
        rows.add(_placeRow(
          name: name,
          type: 'قرية',
          selected: _villageId == v['id'],
          onTap: () => _save(areaId: _areaId, villageId: v['id'] as String),
        ));
      }
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _bar(title: _title, subtitle: _subtitle, onBack: _back),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (t) => setState(() => _query = t.trim()),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: _areaId == null ? 'ابحث عن مركز أو مدينة' : 'ابحث عن قرية',
              hintStyle: const TextStyle(color: AppColors.gray, fontSize: 13.5),
              prefixIcon: const Icon(Icons.search, color: AppColors.gray, size: 20),
              filled: true,
              fillColor: const Color(0xFFF3F5F0),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: Text(
                    _query.isEmpty ? 'مفيش حاجة هنا دلوقتي' : 'مفيش نتيجة لـ«$_query»',
                    style: const TextStyle(color: AppColors.gray),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 28),
                  itemCount: rows.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0xFFF0F2EC)),
                  itemBuilder: (_, i) => rows[i],
                ),
        ),
      ]),
    );
  }

  bool get _isGovSelected => _villageId == null && _areaId == null;

  /// هل المركز ده هو اللي المستخدم واقف عليه أو محفوظ؟
  bool _isAreaSelected(String id) {
    if (_areaId != null && _areaId == id) return _villageId == null;
    return false;
  }

  PreferredSizeWidget _bar({required String title, String? subtitle, required VoidCallback onBack}) {
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      leading: IconButton(icon: const Icon(Icons.arrow_back, color: AppColors.ink), onPressed: onBack),
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title,
              style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800, fontSize: 18)),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(subtitle,
                  style: const TextStyle(color: AppColors.gray, fontSize: 11.5, fontWeight: FontWeight.w400)),
            ),
        ],
      ),
    );
  }

  /// صف «كل …»: علامة صح مزدوجة خضرا على الشمال.
  Widget _allRow({required String label, required bool selected, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
        child: Row(children: [
          Expanded(
            child: Text(label,
                textAlign: TextAlign.start,
                style: TextStyle(
                    color: selected ? AppColors.green : AppColors.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5)),
          ),
          Icon(Icons.done_all, size: 22, color: selected ? AppColors.green : AppColors.gray),
        ]),
      ),
    );
  }

  /// صف مكان: الاسم وتحته النوع، ودايرة اختيار + سهم على الشمال.
  Widget _placeRow({
    required String name,
    required String type,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  textAlign: TextAlign.start,
                  style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 3),
              Text(type,
                  textAlign: TextAlign.start,
                  style: const TextStyle(color: AppColors.gray, fontSize: 11.5)),
            ]),
          ),
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: selected ? AppColors.green : const Color(0xFFCBD2C6), width: 1.6),
              color: selected ? AppColors.green : Colors.transparent,
            ),
            child: selected ? const Icon(Icons.check, size: 13, color: Colors.white) : null,
          ),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_left, size: 20, color: Color(0xFFB6BEB2)),
        ]),
      ),
    );
  }
}
