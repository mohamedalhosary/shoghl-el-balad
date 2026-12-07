import 'dart:math';
import '../google_auth.dart';
import '../ui/pricing.dart';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode, debugPrint;
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

/// إعدادات المشروع — بتتقرأ من --dart-define وقت البناء
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  static const supabaseKey = String.fromEnvironment('SUPABASE_KEY', defaultValue: '');
  static bool get hasBackend => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

/// رسالة عربية مفهومة بدل نص الخطأ الإنجليزي الخام
bool isOfflineError(Object e) {
  final l = e.toString().toLowerCase();
  return l.contains('failed host lookup') ||
      l.contains('socketexception') ||
      l.contains('clientexception') ||
      l.contains('connection refused') ||
      l.contains('connection closed') ||
      l.contains('connection reset') ||
      l.contains('handshake') ||
      l.contains('timed out') ||
      l.contains('timeout') ||
      l.contains('network is unreachable') ||
      l.contains('network error');
}

String friendlyError(Object e) {
  if (isOfflineError(e)) {
    return 'مفيش اتصال بالسيرفر. اتأكد من النت وجرّب تاني.';
  }
  final s = e.toString();
  final l = s.toLowerCase();
  if (l.contains('invalid login credentials') || l.contains('invalid_credentials')) {
    return 'الرقم أو كلمة المرور مش صح.';
  }
  if (l.contains('user already registered') || l.contains('already been registered')) {
    return 'الرقم ده متسجل قبل كده — جرّب تدخل بيه.';
  }
  if (l.contains('password should be at least') || l.contains('weak password')) {
    return 'كلمة المرور قصيرة — خليها ٦ حروف على الأقل.';
  }
  if (l.contains('rate limit') || l.contains('too many requests')) {
    return 'جرّبت كتير في وقت قصير — استنى دقيقة وجرّب تاني.';
  }
  // 75: إيميل مش صالح — دي غلطة المستخدم، مش عطل في السيرفر.
  if (l.contains('invalid format') ||
      l.contains('unable to validate email') ||
      l.contains('email address is invalid') ||
      l.contains('invalid email') ||
      l.contains('invalid_email')) {
    return 'الإيميل ده مش صحيح — اكتبه بالشكل: example@mail.com';
  }
  // أخطاء قاعدة البيانات بترجع نص زي: PostgrestException(message: ..., code: P0001, ...)
  final m = RegExp(r'message:\s*([^,]+)').firstMatch(s);
  if (m != null) {
    final msg = m.group(1)!.trim();
    // بس الرسائل العربي اللي جاية من قواعد العمل بتتعرض للمستخدم.
    // أي نص إنجليزي تقني (RLS, constraint, PostgREST…) مابيوصلوش له.
    final hasArabic = RegExp(r'[\u0600-\u06FF]').hasMatch(msg);
    if (hasArabic && msg.isNotEmpty && !msg.startsWith('Could not find')) return msg;
  }
  // سقوط آمن: رسالة عربية واحدة معروفة + طريق للتواصل — مش نص الاستثناء الخام
  return 'حصلت مشكلة مؤقتة. جرّب تاني، ولو فضلت المشكلة كلّمنا من «حسابي ← المساعدة».';
}

/// رسائل قواعد العمل اللي بتتقال كنص عادي مش كخطأ تقني.
/// التصنيف بالكود اللي جاي من القاعدة (P0001 = raise exception من قواعد العمل)،
/// مش بكلمات في النص — عشان تعديل أي صياغة مايقلبش تنبيه عادي لخطأ أحمر.
bool isBusinessError(Object e) {
  if (e is sb.PostgrestException) return e.code == 'P0001';
  if (e is sb.FunctionException) return true;
  return false;
}

/// نفس شكل دوال قاعدة البيانات — الشاشات بتكلم الواجهة دي بس
abstract class Api {
  Future<void> signIn(String phone, String password);

  /// الدخول بحساب جوجل — بيرجّع false لو المستخدم قفل النافذة
  Future<bool> signInWithGoogle();

  /// حفظ توكن الإشعارات للجهاز عشان نقدر نبعتله
  Future<void> registerPushToken(String token, String platform);

  /// بيمسح توكن الجهاز من السيرفر عند تسجيل الخروج.
  Future<void> removePushToken(String token);
  Future<void> signUp(String name, String phone, String password);
  Future<void> signOut();

  /// الحساب محتاج يغيّر الباسورد (الإدارة عملتله إعادة تعيين)
  Future<bool> mustChangePassword();
  Future<void> changePassword(String newPassword);

  /// يبعت رابط استعادة على إيميل حقيقي — لو الحساب مسجّل واحد
  Future<void> sendPasswordReset(String email);

  /// الإيميل الحقيقي على الحساب، أو null لو الحساب مسجّل برقم موبايل بس
  String? get userEmail;

  /// يحدّد إيميل حقيقي للحساب (اختياري) — بيتبعتله رابط تأكيد
  Future<void> setAccountEmail(String email);
  bool get isSignedIn;
  String? get userId;
  String? get userName;
  String? get userPhone;

  /// هل المستخدم لسه ماختارش منطقته؟ بنقراها من svc_profile_me_areas
  /// عند فتح أي شاشة قائمة — مش من شكل رد الدالة (من 094/099).
  Future<bool> needsHomeArea();
  Future<List<Map<String, dynamic>>> places();
  Future<void> setPlace(String? governorateId, String? areaId, String? villageId);

  Future<List<Map<String, dynamic>>> catalog();
  Future<List<Map<String, dynamic>>> catalogTree({String? villageId});
  Future<Map<String, dynamic>> categoryDetail(String slug, {String? villageId});
  Future<List<Map<String, dynamic>>> popularCategories({String? villageId, int limit = 8});
  Future<bool> watchService(String serviceId, {String? villageId});
  /// رسالة توفّر الخدمة كما بيحددها الباك اند (state + message).
  Future<Map<String, dynamic>> serviceAvailability(String serviceId, {String? villageId});
  Future<List<Map<String, dynamic>>> searchProviders({String? categorySlug, String? q, String? serviceId});
  Future<Map<String, dynamic>> providerDetail(String providerId);

  /// الملف المهني للمزوّد نفسه — نفس رد svc_provider_detail من غير توحيد،
  /// عشان فورم التعديل يشوف category_id/village_ids/villages زي ما الباك اند بيبعتها.
  Future<Map<String, dynamic>> providerSelfDetail();

  /// طلب حذف الحساب (بيتسجل للمراجعة) وإلغاؤه لو غيّر رأيه.
  Future<void> accountDeleteRequest(String reason);
  Future<void> accountDeleteCancel();

  /// الدفع: بيفتح عملية دفع للطلب. لو الدفع مش مفعّل على السيرفر بيرجّع
  /// {'enabled': false} — والواجهة بتقول للمستخدم «الدفع غير مفعّل».
  Future<Map<String, dynamic>> paymentStart(String orderId);
  Future<List<Map<String, dynamic>>> myPayments();

  Future<Map<String, dynamic>> createOrder({
    required String serviceId,
    required String description,
    String? villageId,
    String? address,
    num? estimate,
    List<String> targets,
    String mode,
    DateTime? scheduledAt,
    List<String> photos,
  });
  Future<List<Map<String, dynamic>>> myOrders({String role});
  Future<Map<String, dynamic>> orderDetail(String orderId);
  Future<List<Map<String, dynamic>>> catalogFull();
  Future<String> uploadOrderPhoto(String orderId, String ext, List<int> bytes);
  Future<void> setOrderAnswers(String orderId, Map<String, dynamic> answers);
  Future<List<Map<String, dynamic>>> orderMedia(String orderId);

  /// رابط عرض صورة الطلب من الـstorage (bucket عام).
  /// رابط موقّع قصير الأجل لصورة الطلب (الحاوية private).
  Future<String> orderPhotoUrl(String path);

  /// رابط موقّع لأي حاوية خاصة — نفس المدة لكل الصور.
  Future<String> signedUrl(String bucket, String path, {int seconds = 3600});
  Future<void> addOrderMedia(String orderId, String path, {String? mime, int? bytes});
  Future<List<Map<String, dynamic>>> localFeed({String? kind});
  Future<Map<String, dynamic>> jobDetail(String jobId);
  Future<List<Map<String, dynamic>>> myPayouts();
  Future<String?> myProviderId();
  Future<List<Map<String, dynamic>>> myJobs();
  Future<void> registerProvider({
    required String categoryId,
    required String headline,
    int years,
    String? bio,
    List<String> serviceIds,
    List<String> villageIds,
    String? displayName,
    String? phone,
    num travelFee,
  });
  Future<void> providerSetAvailability({dynamic hours, num? travelFee, bool? available});
  Future<void> providerPortfolioAdd(String path, {String? caption});
  Future<void> providerPortfolioRemove(String id);
  Future<String> uploadPublicPhoto(String ext, List<int> bytes);
  Future<List<Map<String, dynamic>>> myCommissions();
  Future<List<Map<String, dynamic>>> myFavorites();
  Future<bool> favoriteToggle(String providerId);
  Future<bool> isFavorite(String providerId);
  Future<void> withdrawQuote(String quoteId);
  Future<void> collectionSubmit(String jobId, num amount, String method,
      {String? reference, String? proofPath, String? note});
  Future<void> submitQuote(String orderId, num price, {String? note, int? eta});
  Future<void> counterOffer(String quoteId, num price, {String? body});
  Future<void> respondCounter(String quoteId, String action, {num? price});
  Future<void> providerStatus(String orderId, String status, {num? finalPrice, num? collected, String? method});
  Future<Map<String, dynamic>> confirmCompletion(String orderId);
  Future<void> sendMessage(String orderId, String body);
  Future<void> submitReview(String orderId, int stars, {List<String> tags, String? comment});
  Future<void> acceptQuote(String quoteId);
  Future<void> cancelOrder(String orderId, {String? reason});
  Future<void> openDispute(String orderId, String reason);
  Future<void> markNotificationsRead({String? id});
  Future<Map<String, dynamic>> notificationPrefs();
  Future<List<Map<String, dynamic>>> myDisputes();

  /// إعدادات عامة (svc_public_settings) — ممكن support_phone ييجي فاضي.
  Future<Map<String, dynamic>> publicSettings() async => <String, dynamic>{};

  // ---- البلاغات (054) ----
  /// يفتح بلاغ على محتوى ويرجّع رقمه، أو null لو الطلب فشل.
  Future<String?> reportContent({
    required String targetType,
    required String targetId,
    required String reasonCode,
    String? body,
  });
  Future<String> uploadReportAttachment(String reportId, String ext, List<int> bytes,
      {String mime = 'image/jpeg'});
  Future<void> reportAttach(String reportId, List<String> paths);
  Future<List<Map<String, dynamic>>> myReports({int limit = 30, int offset = 0});

  Future<Map<String, dynamic>> me();
  Future<void> setNotificationPrefs(Map<String, dynamic> prefs);
  Future<void> updateProfile({String? name, String? phone});
  Future<List<Map<String, dynamic>>> myReceipts();
  Future<List<Map<String, dynamic>>> notifications();

  // ---- وضع المزوّد ----
  Future<List<Map<String, dynamic>>> providerOrders();
  Future<List<Map<String, dynamic>>> providerEarnings();

  // ---- لوحة الإدارة ----
  Future<Map<String, dynamic>> adminOverview();
  Future<List<Map<String, dynamic>>> adminProviders({String status});
  Future<void> adminProviderReview(String providerId, String status, {String? note});
  Future<List<Map<String, dynamic>>> adminOrders();
  Future<Map<String, dynamic>> adminSettings();
  Future<void> adminSettingsSet(Map<String, dynamic> patch);
  Future<List<Map<String, dynamic>>> adminCategories();
  Future<void> adminCategorySave(String categoryId, String status);
}

class MockApi implements Api {
  @override
  Future<bool> needsHomeArea() async => false;
  String? _name;
  String? _phone;
  String? _village = 'عرب درويش';
  final _rand = Random(7);
  final List<Map<String, dynamic>> _orders = [];
  final List<Map<String, dynamic>> _receipts = [];
  int _orderSeq = 1048;
  int _receiptSeq = 1;

  static const categories = [
    {'id': 'c1', 'slug': 'crafts', 'name': 'صنايع', 'status': 'active', 'count': 52, 'color': 0xFF1B2440},
    {'id': 'c2', 'slug': 'transport', 'name': 'نقل وتوصيل', 'status': 'active', 'count': 21, 'color': 0xFFE2603A},
    {'id': 'c3', 'slug': 'daily-labor', 'name': 'عمالة يومية', 'status': 'active', 'count': 34, 'color': 0xFF657280},
    {'id': 'c4', 'slug': 'cars', 'name': 'سيارات', 'status': 'coming_soon'},
    {'id': 'c5', 'slug': 'home', 'name': 'خدمات منزل', 'status': 'coming_soon'},
    {'id': 'c6', 'slug': 'agri', 'name': 'زراعة ومواشي', 'status': 'coming_soon'},
    {'id': 'c7', 'slug': 'tech', 'name': 'تقنية', 'status': 'coming_soon'},
    {'id': 'c8', 'slug': 'events', 'name': 'مناسبات', 'status': 'coming_soon'},
    {'id': 'c9', 'slug': 'education', 'name': 'تعليم', 'status': 'coming_soon'},
    {'id': 'c10', 'slug': 'health', 'name': 'صحة', 'status': 'coming_soon'},
  ];

  static const services = [
    {'id': 's1', 'category': 'crafts', 'name': 'سباكة', 'needs_license': false},
    {'id': 's2', 'category': 'crafts', 'name': 'كهرباء', 'needs_license': false},
    {'id': 's3', 'category': 'crafts', 'name': 'نجارة', 'needs_license': false},
    {'id': 's4', 'category': 'crafts', 'name': 'نقاشة', 'needs_license': false},
    {'id': 's5', 'category': 'transport', 'name': 'نقل أثاث', 'needs_license': false},
    {'id': 's6', 'category': 'transport', 'name': 'توك توك', 'needs_license': false},
    {'id': 's7', 'category': 'daily-labor', 'name': 'تحميل', 'needs_license': false},
    {'id': 's8', 'category': 'daily-labor', 'name': 'حصاد', 'needs_license': false},
  ];

  static const providers = [
    {'id': 'p1', 'name': 'أبو إسلام', 'service': 'سباكة', 'category': 'crafts', 'rating': 4.8, 'reviews': 127, 'badge': 'موثّق', 'village': 'عرب درويش', 'years': 12, 'from': 100, 'completed': 412, 'accept': 96, 'reply_min': 15, 'verified': true, 'available': true, 'points': 31},
    {'id': 'p2', 'name': 'صلاح الدين', 'service': 'سباكة', 'category': 'crafts', 'rating': 4.9, 'reviews': 203, 'badge': 'مميز', 'village': 'أم عجرم', 'years': 15, 'from': 120, 'completed': 520, 'accept': 98, 'reply_min': 9, 'verified': true, 'available': true, 'points': 44},
    {'id': 'p3', 'name': 'أسطى محمود', 'service': 'كهرباء', 'category': 'crafts', 'rating': 4.6, 'reviews': 88, 'badge': 'موثّق', 'village': 'عرب درويش', 'years': 8, 'from': 80, 'completed': 260, 'accept': 91, 'reply_min': 22, 'verified': true, 'available': false, 'points': 22},
    {'id': 'p4', 'name': 'عم رجب', 'service': 'نقل أثاث', 'category': 'transport', 'rating': 4.1, 'reviews': 80, 'badge': 'موثّق', 'village': 'عرب درويش', 'years': 7, 'from': 150, 'completed': 190, 'accept': 88, 'reply_min': 18, 'verified': true, 'available': true, 'points': 26},
    {'id': 'p5', 'name': 'عم مصطفى', 'service': 'تحميل', 'category': 'daily-labor', 'rating': 4.0, 'reviews': 76, 'badge': 'موثّق', 'village': 'عرب درويش', 'years': 3, 'from': 150, 'completed': 140, 'accept': 85, 'reply_min': 30, 'verified': true, 'available': true, 'points': 8},
  ];

  @override
  Future<Map<String, dynamic>> publicSettings() async => <String, dynamic>{};

  @override
  bool get isSignedIn => _phone != null;
  @override
  String? get userId => 'me';
  String? get userName => _name;
  @override
  String? get userPhone => _phone;
  String get villageName => _village ?? 'عرب درويش';

  @override
  Future<void> signIn(String phone, String password) async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (password.length < 6) throw ApiException('كلمة المرور لازم ٦ حروف على الأقل');
    _phone = phone;
    _name = 'عميل تجريبي';
  }

  @override
  Future<void> signUp(String name, String phone, String password) async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (name.trim().isEmpty) throw ApiException('اكتب اسمك');
    if (phone.trim().length < 11) throw ApiException('اكتب رقم موبايل صحيح');
    if (password.length < 6) throw ApiException('كلمة المرور لازم ٦ حروف على الأقل');
    _name = name.trim();
    _phone = phone.trim();
  }

  @override
  Future<void> signOut() async {
    _phone = null;
    _name = null;
  }

  @override
  Future<bool> mustChangePassword() async => false;

  @override
  Future<void> changePassword(String newPassword) async {
    if (newPassword.length < 6) throw ApiException('كلمة المرور لازم ٦ حروف على الأقل');
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    throw ApiException('استعادة كلمة المرور بالإيميل محتاجة اتصال بالسيرفر.');
  }

  @override
  String? get userEmail => null;

  @override
  Future<void> setAccountEmail(String email) async {
    throw ApiException('إضافة الإيميل محتاجة اتصال بالسيرفر.');
  }

  @override
  Future<bool> signInWithGoogle() async {
    throw ApiException('الدخول بجوجل محتاج اتصال بالسيرفر.');
  }

  @override
  Future<void> registerPushToken(String token, String platform) async {}

  @override
  Future<void> removePushToken(String token) async {}

  @override
  Future<List<Map<String, dynamic>>> places() async => [
        {
          'id': 'g1', 'name': 'الشرقية',
          'areas': [
            {'id': 'a1', 'name': 'مركز فاقوس', 'villages': [{'id': 'v1', 'name': 'عرب درويش'}, {'id': 'v2', 'name': 'أم عجرم'}]},
            {'id': 'a2', 'name': 'مدينة فاقوس', 'villages': <Map<String, dynamic>>[]},
          ],
        },
      ];

  @override
  Future<void> setPlace(String? governorateId, String? areaId, String? villageId) async {
    if (villageId != null) _village = villageId;
  }


  @override
  Future<List<Map<String, dynamic>>> catalogTree({String? villageId}) async => categories
      .map((c) => {
            ...c,
            'available_count': c['count'] ?? 0,
            'services_count': services.where((s) => s['category'] == c['slug']).length,
          })
      .toList();

  @override
  Future<Map<String, dynamic>> categoryDetail(String slug, {String? villageId}) async => {
        'category': categories.firstWhere((c) => c['slug'] == slug, orElse: () => categories.first),
        'subcategories': const [],
        'services': services
            .where((s) => s['category'] == slug)
            .map((s) => {...s, 'state': 'available', 'providers_total': 1, 'providers_area': 1})
            .toList(),
      };

  @override
  Future<List<Map<String, dynamic>>> popularCategories({String? villageId, int limit = 8}) async =>
      categories.where((c) => c['status'] == 'active').take(limit).toList();

  @override
  Future<bool> watchService(String serviceId, {String? villageId}) async => true;
  @override
  Future<Map<String, dynamic>> serviceAvailability(String serviceId, {String? villageId}) async => {
        'state': 'available',
        'message': 'متاحة في منطقتك',
        'can_request_notify': false,
        'providers_count': 1,
      };
  @override
  Future<List<Map<String, dynamic>>> catalog() async => categories
      .map((c) => {
            ...c,
            'services': c['status'] == 'active'
                ? services.where((s) => s['category'] == c['slug']).toList()
                : <Map<String, dynamic>>[],
          })
      .toList();

  @override
  Future<List<Map<String, dynamic>>> searchProviders({String? categorySlug, String? q, String? serviceId}) async {
    var list = providers.toList();
    if (categorySlug != null) list = list.where((p) => p['category'] == categorySlug).toList();
    if (q != null && q.trim().isNotEmpty) {
      final t = q.trim();
      list = list.where((p) => '${p['name']} ${p['service']}'.contains(t)).toList();
    }
    list.sort((a, b) => (b['rating'] as num).compareTo(a['rating'] as num));
    return list;
  }

  @override
  Future<Map<String, dynamic>> paymentStart(String orderId) async => {'enabled': false};

  @override
  Future<List<Map<String, dynamic>>> myPayments() async => const [];

  @override
  Future<void> accountDeleteRequest(String reason) async {}

  @override
  Future<void> accountDeleteCancel() async {}

  @override
  Future<Map<String, dynamic>> providerSelfDetail() async => <String, dynamic>{
        'provider': <String, dynamic>{},
        'services': const <dynamic>[],
        'village_ids': const <dynamic>[],
        'villages': const <dynamic>[],
      };

  @override
  Future<Map<String, dynamic>> providerDetail(String providerId) async {
    final p = providers.firstWhere((e) => e['id'] == providerId);
    return {
      ...p,
      'services': [
        {'name': 'كشف وتحديد العطل', 'price': '50 ج.م', 'note': 'خلال نفس اليوم'},
        {'name': 'إصلاح تسريب', 'price': '100 – 250 ج.م', 'note': 'ضمان أسبوع'},
        {'name': 'تركيب سخان', 'price': '200 ج.م', 'note': 'ضمان شهر'},
      ],
      'reviews_list': [
        {'name': 'أم يوسف', 'stars': 5, 'when': 'الأسبوع الماضي', 'text': 'شغل نظيف ووجه في ميعاده وسعره عادل.'},
        {'name': 'محمد س.', 'stars': 5, 'when': 'من أسبوعين', 'text': 'جميل جداً وسريع في الرد.'},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> createOrder({
    required String serviceId,
    required String description,
    String? villageId,
    String? address,
    num? estimate,
    List<String> targets = const [],
    String mode = 'quotes',
    DateTime? scheduledAt,
    List<String> photos = const [],
  }) async {
    if (estimate != null && estimate < 150) throw ApiException('أقل مبلغ للطلب 150 ج.م');
    final svc = services.firstWhere((s) => s['id'] == serviceId, orElse: () => services.first);
    final code = 'SHB-${1000 + _orderSeq}';
    _orderSeq++;
    final o = <String, dynamic>{
      'id': code, 'code': '#$code', 'status': 'sent', 'service': svc['name'],
      'description': description, 'estimate': estimate, 'mode': mode,
      'targets': targets, 'quotes': <Map<String, dynamic>>[], 'agreed': null, 'final': null,
      'created_at': DateTime.now().toIso8601String(),
    };
    _orders.insert(0, o);
    return o;
  }

  @override
  Future<List<Map<String, dynamic>>> myOrders({String role = 'resident'}) async => _orders;

  @override
  Future<Map<String, dynamic>> orderDetail(String orderId) async =>
      _orders.firstWhere((o) => o['id'] == orderId);

  @override
  Future<void> submitQuote(String orderId, num price, {String? note, int? eta}) async {
    if (price < 150) throw ApiException('أقل مبلغ للطلب 150 ج.م');
    final o = _orders.firstWhere((e) => e['id'] == orderId);
    (o['quotes'] as List).add({'id': 'q${_rand.nextInt(9999)}', 'provider': 'أبو إسلام', 'price': price, 'note': note, 'status': 'sent'});
    o['status'] = 'quoted';
  }

  @override
  Future<void> counterOffer(String quoteId, num price, {String? body}) async {
    for (final o in _orders) {
      for (final q in (o['quotes'] as List)) {
        if (q['id'] == quoteId) {
          q['price'] = price;
          q['status'] = 'countered';
        }
      }
    }
  }

  @override
  Future<void> respondCounter(String quoteId, String action, {num? price}) async {
    if (action == 'accept') {
      for (final o in _orders) {
        for (final q in (o['quotes'] as List)) {
          if (q['id'] == quoteId) {
            o['status'] = 'agreed';
            o['agreed'] = price ?? q['price'];
            q['status'] = 'accepted';
          }
        }
      }
    }
  }

  @override
  Future<void> providerStatus(String orderId, String status,
      {num? finalPrice, num? collected, String? method}) async {
    final o = _orders.firstWhere((e) => e['id'] == orderId);
    if (status == 'provider_done' && finalPrice == null) throw ApiException('اكتب السعر النهائي');
    o['status'] = status;
    if (finalPrice != null) o['final'] = finalPrice;
    if (collected != null) o['collected_amount'] = collected;
    if (method != null) o['collection_method'] = method;
  }

  @override
  @override
  Future<void> sendMessage(String orderId, String body) async {}

  Future<Map<String, dynamic>> confirmCompletion(String orderId) async {
    final o = _orders.firstWhere((e) => e['id'] == orderId);
    final amount = (o['final'] ?? o['agreed'] ?? 0) as num;
    o['status'] = 'completed';
    final receipt = {
      'receipt_no': 'R261206-${_receiptSeq.toString().padLeft(4, '0')}',
      'amount': amount,
      'commission_rate': 0.10,
      'commission': (amount * 0.10).toStringAsFixed(2),
      'issued_at': DateTime.now().toIso8601String(),
      'order_code': o['code'],
      'provider': 'أبو إسلام',
      'service': o['service'],
    };
    _receiptSeq++;
    _receipts.insert(0, receipt);
    o['receipt'] = receipt;
    return receipt;
  }

  @override
  @override
  Future<void> acceptQuote(String quoteId) async {}

  @override
  Future<void> cancelOrder(String orderId, {String? reason}) async {}

  @override
  Future<void> openDispute(String orderId, String reason) async {}

  @override
  Future<void> markNotificationsRead({String? id}) async {}

  @override
  Future<Map<String, dynamic>> notificationPrefs() async => const {};

  @override
  Future<List<Map<String, dynamic>>> myDisputes() async => const [];

  @override
  Future<String?> reportContent({
    required String targetType,
    required String targetId,
    required String reasonCode,
    String? body,
  }) async =>
      null;

  @override
  Future<String> uploadReportAttachment(String reportId, String ext, List<int> bytes,
          {String mime = 'image/jpeg'}) async =>
      'mock/$reportId.$ext';

  @override
  Future<void> reportAttach(String reportId, List<String> paths) async {}

  @override
  Future<List<Map<String, dynamic>>> myReports({int limit = 30, int offset = 0}) async => const [];

  @override
  Future<Map<String, dynamic>> me() async => const {};

  @override
  Future<void> setNotificationPrefs(Map<String, dynamic> prefs) async {}

  @override
  Future<void> updateProfile({String? name, String? phone}) async {}

  Future<void> submitReview(String orderId, int stars, {List<String> tags = const [], String? comment}) async {
    final o = _orders.firstWhere((e) => e['id'] == orderId);
    o['review'] = {'stars': stars, 'tags': tags, 'comment': comment};
  }

  @override
  Future<List<Map<String, dynamic>>> myReceipts() async => _receipts;

  @override
  Future<List<Map<String, dynamic>>> notifications() async => [
        {'title': 'وصلك عرض سعر', 'body': 'عرض بـ 180 ج.م على طلب السباكة', 'created_at': DateTime.now().toIso8601String()},
      ];

  @override
  Future<List<Map<String, dynamic>>> providerOrders() async => [
        {'id': 'o1', 'code': '#1052', 'service': 'سباكة', 'description': 'سيفون بيقطر في الحمام',
         'village': 'عرب درويش', 'estimate': 200, 'status': 'sent', 'created_at': DateTime.now().toIso8601String()},
        {'id': 'o2', 'code': '#1053', 'service': 'سباكة', 'description': 'تركيب سخان جديد',
         'village': 'أم عجرم', 'estimate': 260, 'status': 'sent', 'created_at': DateTime.now().toIso8601String()},
        {'id': 'o3', 'code': '#1048', 'service': 'سباكة', 'description': 'تسريب في المطبخ',
         'village': 'عرب درويش', 'estimate': 180, 'status': 'agreed', 'agreed': 180,
         'created_at': DateTime.now().toIso8601String()},
      ];

  @override
  Future<List<Map<String, dynamic>>> providerEarnings() async => [
        {'receipt_no': 'R261206-0001', 'amount': 180, 'commission_rate': 0.10, 'commission_amount': 18.00,
         'net': 167.40, 'issued_at': DateTime.now().toIso8601String()},
        {'receipt_no': 'R261205-0007', 'amount': 250, 'commission_rate': 0.10, 'commission_amount': 25.00,
         'net': 232.50, 'issued_at': DateTime.now().toIso8601String()},
      ];

  @override
  Future<Map<String, dynamic>> adminOverview() async => {
        'providers_pending': 2,
        'providers_approved': 12,
        'orders_open': 3,
        'orders_completed': 41,
        'users_total': 128,
        'receipts_issued': 41,
        'receipts_total_amount': 8420,
        'commission_month': 589.4,
      };

  @override
  Future<List<Map<String, dynamic>>> adminProviders({String status = 'pending'}) async => [
        {'id': 'ap1', 'name': 'أسطى سيد', 'service': 'كهرباء', 'village': 'أم عجرم', 'status': 'pending', 'needs_license': false},
        {'id': 'ap2', 'name': 'أسطى كريم', 'service': 'بلاط', 'village': 'عرب درويش', 'status': 'pending', 'needs_license': false},
      ];

  @override
  Future<void> adminProviderReview(String providerId, String status, {String? note}) async {}

  @override
  Future<List<Map<String, dynamic>>> adminOrders() async => [
        {'code': '#1048', 'service': 'سباكة', 'status': 'completed', 'agreed_price': 180},
        {'code': '#1049', 'service': 'نقل أثاث', 'status': 'agreed', 'agreed_price': 250},
      ];

  @override
  Future<Map<String, dynamic>> adminSettings() async => {
        'commission_rate': 0.10,
        'commission_rate_after': 0.10,
        'min_order_amount': 150,
        'hide_test_data': false,
      };

  @override
  Future<void> adminSettingsSet(Map<String, dynamic> patch) async {}

  @override
  Future<List<Map<String, dynamic>>> adminCategories() async => categories
      .map((c) => {'id': c['id'], 'name': c['name'], 'status': c['status']})
      .toList();

  @override
  Future<void> adminCategorySave(String categoryId, String status) async {}

  @override
  Future<List<Map<String, dynamic>>> catalogFull() async => categories;

  @override
  Future<String> uploadOrderPhoto(String orderId, String ext, List<int> bytes) async =>
      'mock/$orderId/${DateTime.now().millisecondsSinceEpoch}.$ext';

  @override
  Future<void> setOrderAnswers(String orderId, Map<String, dynamic> answers) async {}

  @override
  Future<List<Map<String, dynamic>>> orderMedia(String orderId) async => const [];

  @override
  Future<String> orderPhotoUrl(String path) async => '';

  @override
  Future<String> signedUrl(String bucket, String path, {int seconds = 3600}) async => '';

  @override
  Future<void> addOrderMedia(String orderId, String path, {String? mime, int? bytes}) async {}

  @override
  Future<List<Map<String, dynamic>>> localFeed({String? kind}) async => const [];

  @override
  Future<Map<String, dynamic>> jobDetail(String jobId) async => const {};

  @override
  Future<List<Map<String, dynamic>>> myPayouts() async => const [];

  @override
  Future<String?> myProviderId() async => 'mock-provider';

  @override
  Future<List<Map<String, dynamic>>> myJobs() async => const [];

  @override
  Future<void> registerProvider({
    required String categoryId,
    required String headline,
    int years = 0,
    String? bio,
    List<String> serviceIds = const [],
    List<String> villageIds = const [],
    String? displayName,
    String? phone,
    num travelFee = 0,
  }) async {}

  @override
  Future<void> providerSetAvailability({dynamic hours, num? travelFee, bool? available}) async {}

  @override
  Future<void> providerPortfolioAdd(String path, {String? caption}) async {}

  @override
  Future<void> providerPortfolioRemove(String id) async {}

  @override
  Future<String> uploadPublicPhoto(String ext, List<int> bytes) async =>
      'mock/${DateTime.now().millisecondsSinceEpoch}.$ext';

  @override
  Future<List<Map<String, dynamic>>> myCommissions() async => const [];

  @override
  Future<List<Map<String, dynamic>>> myFavorites() async => const [];

  @override
  Future<bool> favoriteToggle(String providerId) async => true;

  @override
  Future<bool> isFavorite(String providerId) async => false;

  @override
  Future<void> withdrawQuote(String quoteId) async {}

  @override
  Future<void> collectionSubmit(String jobId, num amount, String method,
      {String? reference, String? proofPath, String? note}) async {}
}

class SupabaseApi implements Api {
  final _c = sb.Supabase.instance.client;

  @override
  Future<bool> needsHomeArea() async {
    try {
      final r = await _c.rpc('svc_profile_me_areas');
      if (r is Map) return r['needs_area'] == true;
      return false;
    } catch (_) {
      // لو الدالة نفسها فشلت، مانمنعش الشاشة — بنكمل ونسيب التحميل يعرض خطأه.
      return false;
    }
  }

  Map<String, dynamic> _json(dynamic v) => (v as Map).cast<String, dynamic>();

  /// توحيد شكل صف الطلب
  Map<String, dynamic> _normOrder(Map<String, dynamic> r) => {
        ...r,
        'service': r['service_name'] ?? r['service'] ?? '',
        'provider': r['provider_name'] ?? r['provider'] ?? '',
        'resident': r['resident_name'] ?? r['resident'] ?? '',
        'agreed': r['agreed_price'] ?? r['agreed'],
        'final': r['final_price'] ?? r['final'],
        'photos': r['photos'] ?? const [],
        'answers': r['answers'] ?? const {},
      };

  /// تعريب قيم البادج/الحالة الجاية من الداتا — مفيش إنجليزي خام للمستخدم.
  static String _badgeAr(String badge) {
    switch (badge.trim().toLowerCase()) {
      case '':
        return 'جديد';
      case 'verified':
        return 'موثّق';
      case 'committed':
      case 'trusted':
        return 'ملتزم';
      case 'normal':
      case 'active':
        return 'عادي';
      case 'premium':
      case 'featured':
        return 'مميز';
      case 'top':
        return 'الأعلى تقييماً';
      case 'busy':
        return 'مشغول';
      case 'offline':
        return 'مش متاح';
      case 'vacation':
        return 'في أجازة';
      case 'new':
        return 'جديد';
      default:
        return badge;
    }
  }

  /// توحيد شكل بيانات المزوّد الجاية من قاعدة البيانات مع الشكل اللي الشاشات فاهماه
  Map<String, dynamic> _normProvider(Map<String, dynamic> r) {
    final badge = (r['badge'] ?? '').toString();
    return {
      ...r,
      'id': r['id'],
      'name': r['display_name'] ?? r['name'] ?? 'مزوّد',
      'service': r['category_name'] ?? r['service'] ?? '',
      'village': r['village_name'] ?? r['village'] ?? r['area_name'] ?? '',
      'rating': (r['rating_avg'] as num?)?.toDouble() ?? 0,
      'reviews': r['rating_count'] ?? 0,
      'years': r['years_experience'] ?? 0,
      'available': r['is_available'] ?? false,
      'verified': badge == 'verified' || badge == 'committed' || badge == 'trusted',
      'badge': _badgeAr(badge),
      'completed': r['completed_orders'] ?? 0,
      'accept': r['accept_rate'] ?? 100,
      'reply_min': r['reply_minutes'] ?? 30,
    };
  }
  /// ردود الـRPC مش مضمونة تكون List — بعضها بيرجّع Map فيه مفاتيح
  /// (زي {"needs_area": true} أو {"categories": [...]}). أي `as List` على رد
  /// RPC كان بيوقّع الشاشة بخطأ نوع عريان، فبنقرا الحالتين هنا.
  List<Map<String, dynamic>> _list(dynamic v) {
    if (v == null) return [];
    if (v is List) {
      return v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
    }
    if (v is Map) {
      for (final k in const [
        'items', 'data', 'rows', 'list', 'results',
        'services', 'providers', 'orders', 'categories', 'areas',
      ]) {
        final inner = v[k];
        if (inner is List) {
          return inner.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
        }
      }
      return [];
    }
    return [];
  }

  @override
  bool get isSignedIn => _c.auth.currentSession != null;
  @override
  String? get userId => _c.auth.currentUser?.id;
  String? get userName => _c.auth.currentUser?.userMetadata?['full_name'] as String?;
  @override
  String? get userPhone => _c.auth.currentUser?.phone ?? _c.auth.currentUser?.email;

  @override
  Future<void> signIn(String phone, String password) async {
    final clean = phone.trim().replaceAll(RegExp(r'[\s-]'), '');
    final normalized = clean.startsWith('+20')
        ? '0${clean.substring(3)}'
        : (clean.startsWith('20') && clean.length == 12 ? '0${clean.substring(2)}' : clean);
    final email = normalized.contains('@') ? normalized : '$normalized@shoghl-elbalad.com';
    await _c.auth.signInWithPassword(email: email, password: password);
  }

  @override
  Future<void> signUp(String name, String phone, String password) async {
    final clean = phone.trim().replaceAll(RegExp(r'[\s-]'), '');
    final normalized = clean.startsWith('+20')
        ? '0${clean.substring(3)}'
        : (clean.startsWith('20') && clean.length == 12 ? '0${clean.substring(2)}' : clean);
    final email = normalized.contains('@') ? normalized : '$normalized@shoghl-elbalad.com';
    sb.AuthResponse res;
    try {
      res = await _c.auth.signUp(email: email, password: password, data: {'full_name': name});
    } on sb.AuthException catch (e) {
      final c = (e.code ?? '').toLowerCase();
      if (c.contains('already') || c.contains('exists') || c.contains('registered')) {
        throw ApiException('الرقم ده مستخدم قبل كده. جرّب تدخل بيه أو استخدم رقم تاني.');
      }
      if (c.contains('weak') || c.contains('password')) {
        throw ApiException('كلمة المرور ضعيفة. خليها ٦ حروف على الأقل.');
      }
      if (c.contains('rate') || c.contains('too many')) {
        throw ApiException('محاولات كتير في وقت قصير. استنى شوية وجرّب تاني.');
      }
      throw ApiException('مقدرناش نعمل الحساب دلوقتي. جرّب تاني بعد شوية.');
    } catch (_) {
      throw ApiException('مشكلة في الاتصال. اتأكد من النت وجرّب تاني.');
    }
    if (res.session == null) {
      throw ApiException('الحساب اتعمل بس محتاج تأكيد. كلمنا نفعّله.');
    }
    await _c.rpc('svc_ensure_profile', params: {'p_name': name, 'p_phone': phone});
  }

  @override
  Future<void> signOut() async {
    await googleSignOutQuietly();
    await _c.auth.signOut();
  }

  /// العلم بييجي من البروفايل في svc_me (عمود must_change_password من 115).
  @override
  Future<bool> mustChangePassword() async {
    try {
      final me = await this.me();
      final prof = (me['profile'] as Map?)?.cast<String, dynamic>() ??
          const <String, dynamic>{};
      return prof['must_change_password'] == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> changePassword(String newPassword) async {
    if (newPassword.length < 6) throw ApiException('كلمة المرور لازم ٦ حروف على الأقل');
    try {
      await _c.auth.updateUser(sb.UserAttributes(password: newPassword));
    } on sb.AuthException catch (e) {
      final c = (e.code ?? '').toLowerCase();
      if (c.contains('weak') || c.contains('password')) {
        throw ApiException('كلمة المرور ضعيفة. خليها ٦ حروف على الأقل.');
      }
      if (c.contains('same')) throw ApiException('كلمة المرور الجديدة لازم تختلف عن القديمة.');
      throw ApiException('مقدرناش نحفظ كلمة المرور. جرّب تاني.');
    } catch (_) {
      throw ApiException('مشكلة في الاتصال. اتأكد من النت وجرّب تاني.');
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    final clean = email.trim();
    if (!clean.contains('@')) throw ApiException('اكتب إيميل صحيح');
    try {
      await _c.auth.resetPasswordForEmail(clean,
          redirectTo: 'https://shoghl-preview.surge.sh');
    } on sb.AuthException catch (e) {
      if ((e.code ?? '').toLowerCase().contains('rate')) {
        throw ApiException('طلبت كتير في وقت قصير. استنى شوية وجرّب تاني.');
      }
      throw ApiException('مقدرناش نبعت الرابط دلوقتي. جرّب تاني بعد شوية.');
    } catch (_) {
      throw ApiException('مشكلة في الاتصال. اتأكد من النت وجرّب تاني.');
    }
  }

  /// الإيميلات اللي بتنتهي بـ@shoghl-elbalad.com متولّدة من رقم الموبايل —
  /// مفيش بريد حقيقي وراها، فمش بنعتبرها إيميل المستخدم.
  @override
  String? get userEmail {
    final e = _c.auth.currentUser?.email;
    if (e == null || e.isEmpty) return null;
    if (e.toLowerCase().endsWith('@shoghl-elbalad.com')) return null;
    return e;
  }

  @override
  Future<void> setAccountEmail(String email) async {
    final clean = email.trim();
    if (!clean.contains('@') || clean.length < 6) throw ApiException('اكتب إيميل صحيح');
    try {
      await _c.auth.updateUser(sb.UserAttributes(email: clean));
    } on sb.AuthException catch (e) {
      final c = (e.code ?? '').toLowerCase();
      if (c.contains('registered') || c.contains('exists')) {
        throw ApiException('الإيميل ده مستخدم على حساب تاني.');
      }
      throw ApiException('مقدرناش نحدّد الإيميل. جرّب تاني.');
    } catch (_) {
      throw ApiException('مشكلة في الاتصال. اتأكد من النت وجرّب تاني.');
    }
  }

  /// آخر خطأ في تسجيل توكن الإشعارات — بيتعرض للمستخدم وللمطوّر، مش بيتبلع.
  static String? lastPushTokenError;
  static DateTime? lastPushTokenErrorAt;

  @override
  Future<void> registerPushToken(String token, String platform) async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null || token.isEmpty) {
      debugPrint('PUSH_TOKEN_SKIP uid=$uid empty=${token.isEmpty}');
      return;
    }
    try {
      await _c.from('svc_device_tokens').upsert(
        {'user_id': uid, 'token': token, 'platform': platform},
        onConflict: 'token',
      );
      lastPushTokenError = null;
      lastPushTokenErrorAt = null;
      debugPrint('PUSH_TOKEN_OK uid=$uid');
    } catch (e, st) {
      // الخطأ ميتبلعش: بيتسجل في Crashlytics، وبيتحفظ عشان يظهر في الشاشة.
      lastPushTokenError = e.toString();
      lastPushTokenErrorAt = DateTime.now();
      debugPrint('PUSH_TOKEN_ERROR $e');
      try {
        await FirebaseCrashlytics.instance
            .recordError(e, st, reason: 'PUSH_TOKEN_ERROR', fatal: false);
      } catch (_) {
        // لو Crashlytics نفسه مش متاح، مش هنكسر التطبيق.
      }
      if (kDebugMode) rethrow;
    }
  }

  @override
  Future<void> removePushToken(String token) async {
    if (token.isEmpty) return;
    try {
      await _c.from('svc_device_tokens').delete().eq('token', token);
      debugPrint('PUSH_TOKEN_REMOVED');
    } catch (e) {
      debugPrint('PUSH_TOKEN_REMOVE_ERROR $e');
    }
  }

  @override
  Future<bool> signInWithGoogle() async {
    // على الموبايل: شيت اختيار الحساب الأصلي (Credential Manager) + signInWithIdToken.
    // مفيش متصفح ومفيش redirect.
    if (kIsWeb) {
      return _c.auth.signInWithOAuth(
        sb.OAuthProvider.google,
        redirectTo: 'https://shoghl-preview.surge.sh',
      );
    }
    final res = await googleSignIn();
    if (res.canceled) return false;
    if (res.error != null) throw ApiException(res.error!);
    try {
      await _c.auth.signInWithIdToken(
        provider: sb.OAuthProvider.google,
        idToken: res.idToken!,
        accessToken: res.accessToken,
      );
    } on sb.AuthException catch (e) {
      final c = (e.code ?? '').toLowerCase();
      if (c.contains('provider') || c.contains('not enabled')) {
        throw ApiException('الدخول بجوجل مش مفعّل على السيرفر. كلمنا وهنفعّله.');
      }
      if (c.contains('audience') || c.contains('aud')) {
        throw ApiException('إعداد جوجل مش متطابق. كلمنا وهنظبطه.');
      }
      throw ApiException('جوجل رفض الجلسة. جرّب تاني أو كلّمنا.');
    } catch (_) {
      throw ApiException('مشكلة في الاتصال. جرّب تاني.');
    }
    return true;
  }

  @override
  Future<List<Map<String, dynamic>>> places() async {
    final raw = await _c.rpc('svc_places');
    if (raw is! Map) return _list(raw);
    final m = raw.cast<String, dynamic>();
    final govs = ((m['governorates'] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
    final areas = ((m['areas'] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
    final villages = ((m['villages'] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
    for (final a in areas) {
      a['villages'] = villages.where((v) => v['area_id'] == a['id']).toList();
    }
    for (final g in govs) {
      g['areas'] = areas.where((a) => a['governorate_id'] == g['id']).toList();
    }
    return govs;
  }

  @override
  Future<void> setPlace(String? governorateId, String? areaId, String? villageId) async {
    await _c.rpc('svc_set_place', params: {'p_governorate': governorateId, 'p_area': areaId, 'p_village': villageId});
  }

  @override
  Future<List<Map<String, dynamic>>> catalog() async => _list(await _c.rpc('svc_catalog'));

  @override
  Future<List<Map<String, dynamic>>> catalogTree({String? villageId}) async {
    // الباك اند بيرجّع شجرة متداخلة (name + subs[].services[]) — بنسطّحها للشكل
    // اللي الشاشات بتقراه (name_ar / services_count / available_count).
    List<Map<String, dynamic>> raw;
    dynamic first;
    try {
      first = await _c.rpc('svc_catalog_v2', params: {'p_village': villageId});
    } catch (_) {
      first = null;
    }
    // من 094 الدالة بترجّع {needs_area:true} لو المستخدم ملوش منطقة — بنقول
    // للمستخدم يختار منطقته بدل ما الشاشة تفضل فاضية من غير سبب.
    if (first is Map && (first['needs_area'] == true)) {
      throw ApiException('اختار منطقتك الأول عشان نعرضلك الخدمات اللي عندك');
    }
    raw = _list(first);
    if (raw.isEmpty) {
      final second = await _c.rpc('svc_catalog', params: {'p_village': villageId});
      if (second is Map && (second['needs_area'] == true)) {
        throw ApiException('اختار منطقتك الأول عشان نعرضلك الخدمات اللي عندك');
      }
      raw = _list(second);
    }
    // أعداد الخدمات المتاحة بتيجي جاهزة من svc_popular_categories — بندمجها بالـ id.
    final counts = <String, Map<String, dynamic>>{};
    try {
      for (final p in await popularCategories(villageId: villageId, limit: 200)) {
        counts['${p['id']}'] = p;
      }
    } catch (_) {}
    return raw.map((c) {
      final subs = (c['subs'] as List?) ?? const [];
      var total = 0;
      for (final s in subs) {
        total += (((s as Map)['services'] as List?) ?? const []).length;
      }
      final pc = counts['${c['id']}'] ?? const <String, dynamic>{};
      return <String, dynamic>{
        ...c,
        'name_ar': c['name_ar'] ?? c['name'] ?? '',
        'name': c['name'] ?? c['name_ar'] ?? '',
        'services_count': pc['services_count'] ?? c['services_count'] ?? total,
        'available_count': pc['available_count'] ?? c['available_count'] ?? 0,
        'status': c['status'] ?? pc['status'] ?? 'active',
        'subs_count': subs.length,
      };
    }).toList();
  }

  @override
  Future<Map<String, dynamic>> categoryDetail(String slug, {String? villageId}) async {
    final raw = await _c.rpc('svc_category', params: {'p_slug': slug, 'p_village': villageId});
    return (raw as Map).cast<String, dynamic>();
  }

  @override
  Future<List<Map<String, dynamic>>> popularCategories({String? villageId, int limit = 8}) async {
    return _list(await _c.rpc('svc_popular_categories',
        params: {'p_village': villageId, 'p_limit': limit}));
  }

  @override
  Future<bool> watchService(String serviceId, {String? villageId}) async {
    final v = await _c.rpc('svc_watch_service', params: {'p_service': serviceId, 'p_village': villageId});
    return v == true;
  }

  @override
  Future<Map<String, dynamic>> serviceAvailability(String serviceId, {String? villageId}) async =>
      _json(await _c.rpc('svc_service_availability',
          params: {'p_service': serviceId, 'p_village': villageId}));

  @override
  Future<List<Map<String, dynamic>>> searchProviders({String? categorySlug, String? q, String? serviceId}) async {
    final res = await _c.rpc('svc_search_providers', params: {
      'p_category': null, 'p_service': serviceId, 'p_village': null,
      'p_q': q, 'p_sort': 'best', 'p_limit': 30, 'p_offset': 0,
    });
    var list = _list(res).map(_normProvider).toList();
    if (categorySlug != null) {
      list = list.where((p) => p['category_slug'] == categorySlug).toList();
    }
    return list;
  }

  @override
  Future<Map<String, dynamic>> providerDetail(String providerId) async {
    final raw = _json(await _c.rpc('svc_provider_detail', params: {'p_provider': providerId}));
    final base = (raw['provider'] as Map?)?.cast<String, dynamic>() ?? raw;
    final out = _normProvider(base);
    final svcs = ((raw['services'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .map((s) => {
              ...s,
              // مفيش «يبدأ من» ولا سقف سعر — نفس منطق ui/pricing.dart.
              'price': servicePriceLabel(s),
              'note': '',
            })
        .toList();
    final revs = ((raw['reviews'] as List?) ?? const [])
        .map((e) => (e as Map).cast<String, dynamic>())
        .map((r) => {
              'name': r['author_name'] ?? 'عميل',
              'when': r['created_at'] ?? '',
              'stars': r['stars'] ?? 5,
              'text': r['comment'] ?? '',
            })
        .toList();
    out['services'] = svcs;
    out['reviews_list'] = revs;
    out['hours'] = raw['hours'] ?? const [];
    out['portfolio'] = raw['portfolio'] ?? const [];
    out['offers'] = raw['offers'] ?? const [];
    return out;
  }

  @override
  Future<Map<String, dynamic>> paymentStart(String orderId) async {
    try {
      final res = await _c.functions.invoke('paymob-create', body: {'order_id': orderId});
      final data = res.data;
      if (data is Map) return data.cast<String, dynamic>();
      return {'enabled': false};
    } catch (_) {
      // 503 = المفاتيح مش متحطة. أي فشل تاني برضه مش هيوقف الطلب.
      return {'enabled': false};
    }
  }

  @override
  Future<List<Map<String, dynamic>>> myPayments() async {
    final rows = await _c.from('svc_payments').select('*').order('created_at', ascending: false).limit(50);
    return (rows as List).map((e) => (e as Map).cast<String, dynamic>()).toList();
  }

  @override
  Future<void> accountDeleteRequest(String reason) async {
    await _c.rpc('svc_account_delete_request', params: {'p_reason': reason});
  }

  @override
  Future<void> accountDeleteCancel() async {
    await _c.rpc('svc_account_delete_cancel');
  }

  @override
  Future<Map<String, dynamic>> providerSelfDetail() async {
    final pid = await myProviderId();
    if (pid == null || pid.isEmpty) {
      throw Exception('مفيش ملف مزوّد مربوط بالحساب ده');
    }
    return _json(await _c.rpc('svc_provider_detail', params: {'p_provider': pid}));
  }

  @override
  Future<Map<String, dynamic>> createOrder({
    required String serviceId,
    required String description,
    String? villageId,
    String? address,
    num? estimate,
    List<String> targets = const [],
    String mode = 'quotes',
    DateTime? scheduledAt,
    List<String> photos = const [],
  }) async =>
      _json(await _c.rpc('svc_create_order', params: {
        'p_service': serviceId, 'p_description': description, 'p_village': villageId,
        'p_address': address, 'p_estimate': estimate, 'p_targets': targets,
        'p_mode': mode, 'p_photos': photos,
        'p_scheduled': scheduledAt?.toUtc().toIso8601String(),
      }));

  @override
  Future<List<Map<String, dynamic>>> myOrders({String role = 'resident'}) async =>
      _list(await _c.rpc('svc_my_orders', params: {'p_role': role, 'p_limit': 50}))
          .map(_normOrder)
          .toList();

  @override
  Future<Map<String, dynamic>> orderDetail(String orderId) async {
    final d = _json(await _c.rpc('svc_order_detail', params: {'p_order': orderId}));
    if (d['order'] is Map) {
      d['order'] = _normOrder((d['order'] as Map).cast<String, dynamic>());
    }
    return d;
  }

  @override
  Future<void> submitQuote(String orderId, num price, {String? note, int? eta}) async {
    await _c.rpc('svc_submit_quote', params: {'p_order': orderId, 'p_price': price, 'p_note': note, 'p_eta': eta});
  }

  @override
  Future<void> counterOffer(String quoteId, num price, {String? body}) async {
    await _c.rpc('svc_counter_offer', params: {'p_quote': quoteId, 'p_price': price, 'p_body': body});
  }

  @override
  Future<void> respondCounter(String quoteId, String action, {num? price}) async {
    await _c.rpc('svc_respond_counter', params: {'p_quote': quoteId, 'p_action': action, 'p_price': price});
  }

  @override
  Future<void> providerStatus(String orderId, String status,
      {num? finalPrice, num? collected, String? method}) async {
    await _c.rpc('svc_provider_status', params: {
      'p_order': orderId,
      'p_status': status,
      'p_final': finalPrice,
      'p_collected': collected,
      'p_method': method,
    });
  }

  @override
  Future<Map<String, dynamic>> confirmCompletion(String orderId) async =>
      _json(await _c.rpc('svc_confirm_completion', params: {'p_order': orderId}));

  @override
  Future<void> sendMessage(String orderId, String body) async {
    await _c.rpc('svc_send_message', params: {'p_order': orderId, 'p_body': body});
  }

  @override
  Future<void> submitReview(String orderId, int stars, {List<String> tags = const [], String? comment}) async {
    await _c.rpc('svc_submit_review', params: {'p_order': orderId, 'p_stars': stars, 'p_tags': tags, 'p_comment': comment});
  }

  @override
  Future<void> acceptQuote(String quoteId) async {
    await _c.rpc('svc_accept_quote', params: {'p_quote': quoteId});
  }

  @override
  Future<void> cancelOrder(String orderId, {String? reason}) async {
    await _c.rpc('svc_cancel_order', params: {'p_order': orderId, 'p_reason': reason});
  }

  @override
  Future<void> openDispute(String orderId, String reason) async {
    await _c.rpc('svc_open_dispute', params: {'p_order': orderId, 'p_reason': reason});
  }

  @override
  Future<void> markNotificationsRead({String? id}) async {
    await _c.rpc('svc_notifications_read', params: {'p_id': id});
  }

  @override
  Future<Map<String, dynamic>> notificationPrefs() async {
    final raw = await _c.rpc('svc_notification_prefs_get');
    return _json(raw);
  }

  @override
  Future<Map<String, dynamic>> publicSettings() async {
    try {
      final rows = await _c.from('svc_public_settings').select('*').limit(1);
      final list = _list(rows);
      return list.isEmpty ? <String, dynamic>{} : list.first;
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  @override
  Future<List<Map<String, dynamic>>> myDisputes() async {
    final rows = await _c
        .from('svc_disputes')
        .select('*')
        .order('created_at', ascending: false)
        .limit(50);
    return _list(rows);
  }

  @override
  Future<String?> reportContent({
    required String targetType,
    required String targetId,
    required String reasonCode,
    String? body,
  }) async {
    final raw = await _c.rpc('svc_report_content', params: {
      'p_target_type': targetType,
      'p_target_id': targetId,
      'p_reason_code': reasonCode,
      'p_body': body,
    });
    final m = _json(raw);
    // 063 بترجّع صف البلاغ كامل (id)، والنسخة القديمة كانت {ok, report_id} — بنقرا الاتنين.
    final id = m['report_id'] ?? m['id'];
    return id?.toString();
  }

  @override
  Future<String> uploadReportAttachment(String reportId, String ext, List<int> bytes,
      {String mime = 'image/jpeg'}) async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) throw ApiException('لازم تسجل دخول الأول.');
    final path = '$uid/reports/$reportId/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _c.storage.from('svc-report-attachments').uploadBinary(
          path,
          Uint8List.fromList(bytes),
          fileOptions: sb.FileOptions(contentType: mime),
        );
    return path;
  }

  @override
  Future<void> reportAttach(String reportId, List<String> paths) async {
    await _c.rpc('svc_report_attach', params: {'p_report': reportId, 'p_paths': paths});
  }

  @override
  Future<List<Map<String, dynamic>>> myReports({int limit = 30, int offset = 0}) async {
    final raw = await _c.rpc('svc_my_reports', params: {'p_limit': limit, 'p_offset': offset});
    if (raw is! Map) return _list(raw);
    return _list((raw)['reports'] ?? const []);
  }

  @override
  Future<Map<String, dynamic>> me() async {
    final raw = await _c.rpc('svc_me');
    return _json(raw);
  }

  @override
  Future<void> setNotificationPrefs(Map<String, dynamic> prefs) async {
    await _c.rpc('svc_notification_prefs_set', params: {'p': prefs});
  }

  @override
  Future<void> updateProfile({String? name, String? phone}) async {
    await _c.rpc('svc_ensure_profile', params: {'p_name': name, 'p_phone': phone});
  }

  @override
  Future<List<Map<String, dynamic>>> myReceipts() async => _list(await _c.rpc('svc_my_receipts'));

  @override
  Future<List<Map<String, dynamic>>> notifications() async => _list(await _c.rpc('svc_notifications_list'));

  @override
  Future<List<Map<String, dynamic>>> providerOrders() async =>
      _list(await _c.rpc('svc_my_orders', params: {'p_role': 'provider', 'p_limit': 50}))
          .map(_normOrder)
          .toList();

  @override
  Future<List<Map<String, dynamic>>> providerEarnings() async {
    final rows = await myReceipts();
    return rows.map((r) {
      final amount = (r['amount'] as num?) ?? 0;
      final commission = (r['commission_amount'] as num?) ?? 0;
      return {...r, 'net': amount - commission};
    }).toList();
  }

  @override
  Future<Map<String, dynamic>> adminOverview() async => _json(await _c.rpc('svc_admin_overview'));

  @override
  Future<List<Map<String, dynamic>>> adminProviders({String status = 'pending'}) async =>
      _list(await _c.rpc('svc_admin_providers', params: {'p_status': status, 'p_limit': 100}));

  @override
  Future<void> adminProviderReview(String providerId, String status, {String? note}) async {
    await _c.rpc('svc_admin_provider_review', params: {'p_provider': providerId, 'p_status': status, 'p_note': note});
  }

  @override
  Future<List<Map<String, dynamic>>> adminOrders() async =>
      _list(await _c.rpc('svc_admin_orders', params: {'p_limit': 100}));

  @override
  Future<Map<String, dynamic>> adminSettings() async => _json(await _c.rpc('svc_admin_settings_get'));

  @override
  Future<void> adminSettingsSet(Map<String, dynamic> patch) async {
    await _c.rpc('svc_admin_settings_set', params: {'p': patch});
  }

  @override
  Future<List<Map<String, dynamic>>> adminCategories() async => _list(await _c.rpc('svc_catalog'));

  @override
  Future<void> adminCategorySave(String categoryId, String status) async {
    await _c.rpc('svc_admin_category_save', params: {'p_id': categoryId, 'p': {'status': status}});
  }

  @override
  Future<List<Map<String, dynamic>>> catalogFull() async {
    final raw = await _c.rpc('svc_catalog_full', params: {'p_include_inactive': false});
    final cats = raw is Map && raw['categories'] is List
        ? _list(raw['categories'])
        : (raw is List ? _list(raw) : <Map<String, dynamic>>[]);
    return cats.map((c) {
      final svcs = ((c['services'] as List?) ?? const [])
          .map((e) => (e as Map).cast<String, dynamic>())
          .map((x) => {...x, 'name': x['name_ar'] ?? x['name'] ?? ''})
          .toList();
      final fields = ((c['fields'] as List?) ?? const [])
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
      return {
        ...c,
        'name': c['name_ar'] ?? c['name'] ?? '',
        'services': svcs,
        'fields': fields,
      };
    }).toList();
  }

  @override
  Future<String> uploadOrderPhoto(String orderId, String ext, List<int> bytes) async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) throw ApiException('لازم تسجل دخول الأول.');
    final path = '$uid/$orderId/${DateTime.now().millisecondsSinceEpoch}.$ext';
    const mimes = {
      'png': 'image/png',
      'webp': 'image/webp',
      'heic': 'image/heic',
      'heif': 'image/heif',
      'gif': 'image/gif',
    };
    await _c.storage.from('svc-order-photos').uploadBinary(
          path,
          Uint8List.fromList(bytes),
          fileOptions: sb.FileOptions(contentType: mimes[ext] ?? 'image/jpeg'),
        );
    return path;
  }

  @override
  Future<void> setOrderAnswers(String orderId, Map<String, dynamic> answers) async {
    await _c.rpc('svc_order_set_answers', params: {'p_order': orderId, 'p_answers': answers});
  }

  @override
  @override
  Future<String> orderPhotoUrl(String path) => signedUrl('svc-order-photos', path);

  /// الحاويات الخاصة بتقرأ بروابط موقّعة قصيرة الأجل، مش بروابط عامة.
  @override
  Future<String> signedUrl(String bucket, String path, {int seconds = 3600}) async {
    if (path.isEmpty) return '';
    try {
      return await _c.storage.from(bucket).createSignedUrl(path, seconds);
    } catch (_) {
      return '';
    }
  }

  @override
  Future<List<Map<String, dynamic>>> orderMedia(String orderId) async {
    final raw = await _c.rpc('svc_order_media_list', params: {'p_order': orderId});
    if (raw is List) return _list(raw);
    if (raw is Map && raw['media'] is List) return _list(raw['media']);
    return const [];
  }

  @override
  Future<void> addOrderMedia(String orderId, String path, {String? mime, int? bytes}) async {
    await _c.rpc('svc_order_media_add', params: {
      'p_order': orderId, 'p_path': path, 'p_mime': mime, 'p_bytes': bytes,
    });
  }

  @override
  Future<List<Map<String, dynamic>>> localFeed({String? kind}) async {
    final raw = await _c.rpc('svc_local_feed', params: {'p_kind': kind, 'p_limit': 20, 'p_offset': 0});
    if (raw is List) return _list(raw);
    if (raw is Map && raw['posts'] is List) return _list(raw['posts']);
    return const [];
  }

  @override
  Future<Map<String, dynamic>> jobDetail(String jobId) async =>
      _json(await _c.rpc('svc_job_detail', params: {'p_job': jobId}));

  @override
  Future<List<Map<String, dynamic>>> myPayouts() async {
    final raw = await _c.rpc('svc_my_payouts', params: {'p_limit': 50});
    if (raw is List) return _list(raw);
    if (raw is Map && raw['payouts'] is List) return _list(raw['payouts']);
    return const [];
  }

  @override
  Future<String?> myProviderId() async {
    final raw = await _c.rpc('svc_my_provider_id');
    if (raw is String) return raw;
    return null;
  }

  @override
  Future<List<Map<String, dynamic>>> myJobs() async {
    final raw = await _c.rpc('svc_my_jobs', params: {'p_role': 'provider', 'p_limit': 50});
    if (raw is List) return _list(raw);
    if (raw is Map && raw['jobs'] is List) return _list(raw['jobs']);
    return const [];
  }

  @override
  Future<void> registerProvider({
    required String categoryId,
    required String headline,
    int years = 0,
    String? bio,
    List<String> serviceIds = const [],
    List<String> villageIds = const [],
    String? displayName,
    String? phone,
    num travelFee = 0,
  }) async {
    await _c.rpc('svc_register_provider', params: {
      'p_category': categoryId,
      'p_headline': headline,
      'p_years': years,
      'p_bio': bio,
      'p_service_ids': serviceIds,
      'p_village_ids': villageIds,
      'p_display_name': displayName,
      'p_phone': phone,
      'p_travel_fee': travelFee,
    });
  }

  @override
  Future<void> providerSetAvailability({dynamic hours, num? travelFee, bool? available}) async {
    await _c.rpc('svc_provider_set_availability', params: {
      'p_hours': hours,
      'p_travel_fee': travelFee,
      'p_available': available,
    });
  }

  @override
  Future<void> providerPortfolioAdd(String path, {String? caption}) async {
    await _c.rpc('svc_provider_portfolio_add', params: {'p_path': path, 'p_caption': caption});
  }

  @override
  Future<void> providerPortfolioRemove(String id) async {
    await _c.rpc('svc_provider_portfolio_remove', params: {'p_id': id});
  }

  @override
  Future<String> uploadPublicPhoto(String ext, List<int> bytes) async {
    final uid = _c.auth.currentUser?.id;
    if (uid == null) throw ApiException('لازم تسجل دخول الأول.');
    final path = '$uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _c.storage.from('svc-local-media').uploadBinary(
          path,
          Uint8List.fromList(bytes),
          fileOptions: const sb.FileOptions(contentType: 'image/jpeg'),
        );
    return path;
  }

  @override
  Future<List<Map<String, dynamic>>> myFavorites() async {
    final raw = await _c.rpc('svc_my_favorites');
    if (raw is List) return _list(raw);
    return const [];
  }

  @override
  Future<bool> favoriteToggle(String providerId) async {
    final v = await _c.rpc('svc_favorite_toggle', params: {'p_provider': providerId});
    return v == true;
  }

  @override
  Future<bool> isFavorite(String providerId) async {
    final v = await _c.rpc('svc_is_favorite', params: {'p_provider': providerId});
    return v == true;
  }

  @override
  Future<void> withdrawQuote(String quoteId) async {
    await _c.rpc('svc_withdraw_quote', params: {'p_quote': quoteId});
  }

  @override
  Future<List<Map<String, dynamic>>> myCommissions() async {
    final raw = await _c.rpc('svc_my_commissions', params: {'p_limit': 50});
    if (raw is List) return _list(raw);
    if (raw is Map && raw['commissions'] is List) return _list(raw['commissions']);
    return const [];
  }

  @override
  Future<void> collectionSubmit(String jobId, num amount, String method,
      {String? reference, String? proofPath, String? note}) async {
    await _c.rpc('svc_collection_submit', params: {
      'p_job': jobId,
      'p_amount': amount,
      'p_method': method,
      'p_reference': reference,
      'p_proof_path': proofPath,
      'p_note': note,
    });
  }
}

late Api api;

/// اسم المكان المحفوظ للعرض (قرية — مركز، أو مركز/مدينة، أو محافظة).
/// البروفايل بيخزّن معرّفات بس، فبنحوّلها لاسم من شجرة المناطق.
Future<String> placeLabelOf(Api api) async {
  try {
    final d = await api.me();
    final prof = (d['profile'] as Map?)?.cast<String, dynamic>() ?? d;
    final villageId = prof['village_id'];
    final areaId = prof['area_id'];
    final govId = prof['governorate_id'];
    if (villageId == null && areaId == null && govId == null) return '';
    final govs = await api.places();
    for (final g in govs) {
      final govName = (g['name'] ?? '').toString();
      for (final a in ((g['areas'] as List?) ?? const [])) {
        final am = a as Map;
        if (areaId != null && am['id'] == areaId) {
          final areaName = (am['name'] ?? '').toString();
          for (final v in ((am['villages'] as List?) ?? const [])) {
            if (villageId != null && (v as Map)['id'] == villageId) {
              return '${v['name']} — $areaName';
            }
          }
          return areaName;
        }
      }
      if (areaId == null && villageId == null && govId != null && g['id'] == govId) {
        return govName;
      }
    }
  } catch (_) {}
  return '';
}

/// نطاق المكان من بروفايل المستخدم: المركز/المدينة، والقرية لو مفيش مركز.
/// null معناه مفيش نطاق محفوظ — السيرفر بيعرض الكل.
String? placeScopeOf(Map<String, dynamic> prof) {
  for (final k in const ['area_id', 'village_id']) {
    final v = prof[k];
    if (v is String && v.isNotEmpty) return v;
  }
  return null;
}

/// نفس النطاق، بس بقراءة البروفايل من السيرفر — للشاشات اللي مش بتقرأه أصلاً.
Future<String?> catalogScope() async {
  try {
    final d = await api.me();
    final prof = (d['profile'] as Map?)?.cast<String, dynamic>() ?? d;
    return placeScopeOf(prof);
  } catch (_) {
    return null;
  }
}
