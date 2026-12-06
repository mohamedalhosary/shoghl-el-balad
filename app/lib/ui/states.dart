import 'package:flutter/material.dart';
import '../screens/place.dart';
import '../theme.dart';

/// هيكل تحميل (skeleton) بدل السبينر — أخف على العين وأسرع إحساسًا
class SkeletonBox extends StatelessWidget {
  final double height;
  final double? width;
  final double radius;
  const SkeletonBox({super.key, required this.height, this.width, this.radius = 12});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: const Color(0xFFE8ECDF),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// كروت تحميل على شكل قائمة
class SkeletonList extends StatelessWidget {
  final int count;
  const SkeletonList({super.key, this.count = 6});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, __) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Row(
          children: [
            const SkeletonBox(height: 52, width: 52, radius: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  SkeletonBox(height: 14, width: 140),
                  SizedBox(height: 8),
                  SkeletonBox(height: 11, width: 200),
                  SizedBox(height: 8),
                  SkeletonBox(height: 11, width: 90),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// شاشة فاضية بلغة واضحة
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState({
    super.key,
    this.icon = Icons.inbox_outlined,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 74, height: 74,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
              child: Icon(icon, size: 34, color: AppColors.navy),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.gray, fontSize: 13, height: 1.7)),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// خطأ بلغة عربية + زرار محاولة تانية
/// حالة «مفيش منطقة» — رسالة عربية واضحة وزر بيفتح شاشة اختيار المكان.
/// بعد ما المستخدم يختار، بنعيد تحميل الشاشة اللي نادى عليها.
class NeedsAreaView extends StatelessWidget {
  final String message;
  final Future<void> Function()? onPicked;
  const NeedsAreaView({
    super.key,
    this.message = 'اختار منطقتك الأول عشان نعرضلك الخدمات اللي عندك',
    this.onPicked,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.place_outlined, size: 48, color: AppColors.navy),
            const SizedBox(height: 14),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, height: 1.8, fontWeight: FontWeight.w700)),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PlaceScreen(popOnSave: true)),
                );
                if (onPicked != null) await onPicked!();
              },
              icon: const Icon(Icons.map_outlined),
              label: const Text('اختار منطقتك'),
            ),
          ],
        ),
      ),
    );
  }
}

/// بوابة إجبارية بعد الدخول: الحساب معندوش قرية في البروفايل.
/// مفيش زر رجوع، ومفيش أي شاشة تانية قبل ما يختار مكانه — بنفس هوية 0.32.0.
class PlaceGateScreen extends StatelessWidget {
  final Future<void> Function() onDone;
  const PlaceGateScreen({super.key, required this.onDone});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.paper,
        body: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Text('خطوة واحدة ونبدأ',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              Expanded(
                child: NeedsAreaView(
                  message: 'حدد منطقتك أو قريتك الأول، عشان نقدر نعرضلك الخدمات والمزوّدين اللي بيشتغلوا فيها',
                  onPicked: onDone,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorView({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 44, color: AppColors.orange),
            const SizedBox(height: 14),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, height: 1.8, fontWeight: FontWeight.w700)),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('جرّب تاني')),
            ],
          ],
        ),
      ),
    );
  }
}
