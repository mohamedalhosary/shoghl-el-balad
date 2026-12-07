import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';

/// الدفع في التطبيق مبني على واجهة واحدة (provider-agnostic):
/// أي مزوّد (Paymob دلوقتي، Fawry بعدين) بيترجم لنفس النتيجة.
class PaymentOutcome {
  final bool started;
  final String? url;
  final String? message;
  const PaymentOutcome({required this.started, this.url, this.message});
}

/// بيبدأ عملية دفع للطلب. لو الدفع مش مفعّل على السيرفر (مفاتيح مش متحطة)
/// بيرجّع started=false مع رسالة واضحة — مفيش أي زر بيفضل يدور على الفاضي.
Future<PaymentOutcome> startPayment(String orderId) async {
  final r = await api.paymentStart(orderId);
  if (r['enabled'] != true) {
    return const PaymentOutcome(
      started: false,
      message: 'الدفع أونلاين مش مفعّل دلوقتي. اتفق مع المزوّد على السعر، وادفع له كاش وقت الشغل.',
    );
  }
  final url = (r['iframe_url'] ?? '').toString();
  if (url.isEmpty) {
    return const PaymentOutcome(started: false, message: 'مش قادرين نفتح صفحة الدفع. جرّب تاني.');
  }
  return PaymentOutcome(started: true, url: url);
}

/// زرار الدفع: بيفتح صفحة المزوّد في المتصفح، وبعد الرجوع بيقول للمستخدم
/// إن الحالة هتتأكد من السيرفر (مفيش تأكيد من العميل نفسه).
Future<void> payOrder(BuildContext context, String orderId) async {
  final out = await startPayment(orderId);
  if (!context.mounted) return;
  if (!out.started) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(out.message ?? 'الدفع أونلاين مش متاح دلوقتي')));
    return;
  }
  final uri = Uri.tryParse(out.url!);
  final ok = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(ok
        ? 'كمّل الدفع في المتصفح. الحالة هتتأكد لوحدها أول ما البنك يرد.'
        : 'مش قادرين نفتح المتصفح. جرّب تاني.'),
  ));
}
