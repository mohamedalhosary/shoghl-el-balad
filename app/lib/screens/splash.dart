import 'package:flutter/material.dart';
import '../theme.dart';
import '../app_mode.dart';

/// شاشة البداية: كحلي + لوجو شغل البلد + الاسم + الشعار.
/// نفس لون السبلاش الأصلي (نافذة الأندرويد) عشان مفيش وميض ولا شاشة سودا.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  static const tagline = 'صنايعي بلدك على بعد ضغطة';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 108,
                  height: 108,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 10))],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/branding/icon-512.png',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Text('شغ',
                          style: TextStyle(color: AppColors.navy, fontSize: 34, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Text('شغل البلد',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, height: 1.2)),
                const SizedBox(height: 10),
                const Text(tagline,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFFFD9C9), fontSize: 16.5, fontWeight: FontWeight.w700, height: 1.5)),
                const SizedBox(height: 30),
                const SizedBox(
                  width: 26, height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.orange),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// بيتحول من السبلاش للبوابة بعد لحظة قصيرة — من غير ما يعطّل فتح التطبيق.
class SplashGate extends StatefulWidget {
  final Widget child;
  const SplashGate({super.key, required this.child});
  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool _done = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      child: _done ? widget.child : const SplashScreen(),
    );
  }
}
