import 'package:flutter/material.dart';
import '../role.dart';
import '../theme.dart';

/// اختيار الدور: بتظهر لما الحساب يملك الدورين، قبل ما التطبيق يفتح تجربة منهم.
class RoleSelectScreen extends StatelessWidget {
  /// بتتنده بعد ما المستخدم يختار، عشان البوابة تعرض التجربة المختارة.
  final VoidCallback? onPicked;

  /// لما بتتفتح قبل الدخول: بنسجّل نيّة الدور بس، من غير ما نلمس دور الحساب.
  final ValueChanged<String>? onChoose;
  const RoleSelectScreen({super.key, this.onPicked, this.onChoose});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
          children: [
            const Text('شغل البلد',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('هتستخدم التطبيق إزاي دلوقتي؟',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.gray, fontSize: 13)),
            const SizedBox(height: 28),
            _card(
              context,
              icon: Icons.person_outline,
              title: 'عايز أطلب خدمة',
              subtitle: 'اختار الخدمة، ابعت طلبك، واستقبل عروض من الصنايعية والسواقين.',
              onTap: () {
                if (onChoose != null) {
                  RoleState.intent = RoleState.client;
                  onChoose!(RoleState.client);
                } else {
                  RoleState.switchTo(RoleState.client);
                }
                onPicked?.call();
              },
            ),
            const SizedBox(height: 12),
            _card(
              context,
              icon: Icons.handyman_outlined,
              title: 'عايز أشتغل وأقدّم خدمة',
              subtitle: 'استقبل الطلبات اللي في نطاقك، ابعت سعرك، وتابع شغلاناتك وعمولتك.',
              onTap: () {
                if (onChoose != null) {
                  RoleState.intent = RoleState.provider;
                  onChoose!(RoleState.provider);
                } else {
                  RoleState.switchTo(RoleState.provider);
                }
                onPicked?.call();
              },
            ),
            const SizedBox(height: 24),
            const Text('تقدر تبدّل بينهم في أي وقت من «حسابي».',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.gray, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context,
      {required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE3E7DC)),
        ),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: AppColors.navy),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(color: AppColors.gray, fontSize: 12, height: 1.6)),
            ]),
          ),
          const Icon(Icons.chevron_left, color: AppColors.gray),
        ]),
      ),
    );
  }
}
