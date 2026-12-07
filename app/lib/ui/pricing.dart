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
    return '$fixed ج.م';
  }
  // مفيش «يبدأ من» ولا مدى أسعار — بنعرض عدد الشغلانات المكتملة بس، والسعر بيتحدد في العرض.
  final count = (s['completed_count'] as num?)?.toInt() ?? 0;
  if (count > 0) return '$count شغلانة مكتملة';
  return 'السعر بالاتفاق مع المزوّد';
}

/// نفس المنطق على مستوى المزوّد (كروت البحث والرئيسية وصفحة المزوّد).
String providerPriceLabel(Map<String, dynamic> p) {
  final mode = (p['pricing_mode'] ?? 'negotiable').toString().trim();
  // السعر الثابت الحقيقي بس هو اللي بيتعرض. أي «من/يبدأ من» اتشال.
  final fixed = p['fixed_price'];
  if (mode == 'fixed' && fixed != null && (fixed is num ? fixed > 0 : '$fixed'.trim().isNotEmpty)) {
    return '$fixed ج.م';
  }
  return 'السعر بالاتفاق';
}
