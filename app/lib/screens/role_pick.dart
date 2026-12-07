import 'package:flutter/material.dart';
import '../data/api.dart';
import '../role.dart';
import '../theme.dart';

/// «خدمات البلد» — اختيار الدور بعد الدخول وقبل الشروط.
///
/// الاختيار هنا بيحدد حاجتين بس: أنهي شروط تتعرض (عميل/مزوّد)، وأنهي شاشة
/// تيجي بعدها (رئيسية العميل، أو نموذج تسجيل المزوّد). تثبيت الدور نفسه على
/// السيرفر بيحصل في تسجيل المزوّد — الشاشة مش بتكتب دور.
class RolePickScreen extends StatefulWidget {
  final ValueChanged<String> onPick;

  const RolePickScreen({super.key, required this.onPick});

  @override
  State<RolePickScreen> createState() => _RolePickScreenState();
}

class _RolePickScreenState extends State<RolePickScreen> {
  /// اسم المنطقة المختارة — «فاقوس» كانت مكتوبة ثابتة والكارت كان بيقولها
  /// حتى لو المستخدم اختار الزقازيق. لو مفيش اختيار بنستخدم نص عام.
  String _place = '';

  @override
  void initState() {
    super.initState();
    placeLabelOf(api).then((v) {
      if (mounted && v.isNotEmpty) setState(() => _place = v);
    });
  }

  ValueChanged<String> get onPick => widget.onPick;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 30, 18, 22),
          children: [
            const Text('خدمات البلد',
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.navy)),
            const SizedBox(height: 8),
            const Text(
              'انت عايز إيه من التطبيق؟ اختيارك بيحدد الشروط اللي هتقراها والبيانات اللي هنطلبها.',
              style: TextStyle(fontSize: 13.5, height: 1.8, color: AppColors.gray),
            ),
            const SizedBox(height: 22),
            _card(
              context,
              role: RoleState.client,
              icon: Icons.search,
              title: 'عايز خدمة',
              sub: 'دوّر على سباك، كهربائي، نجار، أو أي حد بيشتغل في البلد واطلب منه.',
              points: const ['تطلب خدمة وتستقبل عروض أسعار', 'تتابع الطلب وتقيّم بعد ما يخلص'],
            ),
            const SizedBox(height: 14),
            _card(
              context,
              role: RoleState.provider,
              icon: Icons.handyman_outlined,
              title: 'عايز شغل',
              sub: _place.isEmpty
                  ? 'قدّم خدماتك للناس في منطقتك، واستقبل طلبات من قريتك.'
                  : 'قدّم خدماتك للناس في $_place، واستقبل طلبات من قريتك.',
              points: const ['تسجّل ملفك المهني وخدماتك ومناطقك', 'تستقبل طلبات وتقدّم عروض أسعار'],
            ),
            const SizedBox(height: 18),
            const Text(
              'الدور بيتحدد من اختيارك ده، ولو غيّرت رأيك بعدين كلّمنا من «حسابي ← المساعدة».',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: AppColors.gray, height: 1.7),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(
    BuildContext context, {
    required String role,
    required IconData icon,
    required String title,
    required String sub,
    required List<String> points,
  }) {
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => onPick(role),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: role == RoleState.provider ? AppColors.orange : AppColors.navy,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)),
              ),
              const Icon(Icons.arrow_back_ios_new, size: 14, color: AppColors.gray),
            ]),
            const SizedBox(height: 12),
            Text(sub,
                style: const TextStyle(fontSize: 12.5, height: 1.8, color: AppColors.gray)),
            const SizedBox(height: 10),
            for (final p in points)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.check_circle_outline, size: 15, color: AppColors.green),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(p,
                        style: const TextStyle(fontSize: 12, height: 1.7, color: AppColors.ink)),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
