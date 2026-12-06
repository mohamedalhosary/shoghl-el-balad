/// نص السعر اللي يظهر للمستخدم — كل المنطق في مكان واحد.
///
/// - خدمة `pricing_mode = fixed`: بنعرض السعر الثابت اللي المزوّد حدّده.
/// - خدمة `negotiable`: مفيش رقم من المزوّد. لو عندنا إحصاءات شغل مكتمل
///   (`completed_count >= 5`) بنعرض «آخر الشغلانات بين X و Y ج».
/// - غير كده: «السعر بالاتفاق مع المزوّد».
///
/// كل الحقول دي اختيارية لحد ما الباك اند يبعتها، فأي غياب بيرجّع النص الآمن
/// بدل ما الشاشة تكسر أو تعرض رقم مش حقيقي.
String servicePriceLabel(Map<String, dynamic> s) {
  final mode = (s['pricing_mode'] ?? 'negotiable').toString().trim();
  final fixed = s['fixed_price'];
  if (mode == 'fixed' && fixed != null && (fixed is num ? fixed > 0 : '$fixed'.trim().isNotEmpty)) {
    return '$fixed ج';
  }
  final count = (s['completed_count'] as num?)?.toInt() ?? 0;
  final mn = s['price_min'];
  final mx = s['price_max'];
  if (count >= 5 && mn != null && mx != null) {
    return 'آخر $count شغلانة بين $mn و $mx ج';
  }
  return 'السعر بالاتفاق مع المزوّد';
}

/// نفس المنطق على مستوى المزوّد (كروت البحث والرئيسية وصفحة المزوّد).
String providerPriceLabel(Map<String, dynamic> p) {
  final mode = (p['pricing_mode'] ?? 'negotiable').toString().trim();
  final fixed = p['fixed_price'] ?? p['price_min'];
  if (mode == 'fixed' && fixed != null && (fixed is num ? fixed > 0 : '$fixed'.trim().isNotEmpty)) {
    return 'من $fixed ج';
  }
  return 'السعر بالاتفاق';
}
