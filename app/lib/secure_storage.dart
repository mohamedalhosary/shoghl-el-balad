import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show LocalStorage;

/// تخزين جلسة Supabase في التخزين الآمن (Android Keystore / EncryptedSharedPreferences)
/// بدل SharedPreferences النص الصريح. التوكن والـrefresh token الاتنين بيتحفظوا هنا.
///
/// الهجرة: أي جلسة قديمة متخزنة نص صريح في SharedPreferences بتتنقل مرة واحدة
/// للتخزين الآمن وبتتمسح من SharedPreferences بعدها.
class SecureLocalStorage extends LocalStorage {
  static const _key = 'supabase.auth.token';
  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  bool _hasToken = false;

  @override
  Future<void> initialize() async {
    await _migrateFromPrefs();
    _hasToken = (await _secure.read(key: _key))?.isNotEmpty ?? false;
  }

  Future<void> _migrateFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getString(_key);
      if (legacy == null || legacy.isEmpty) return;
      final current = await _secure.read(key: _key);
      if (current == null || current.isEmpty) {
        await _secure.write(key: _key, value: legacy);
      }
      await prefs.remove(_key);
    } catch (_) {
      // لو الهجرة فشلت لأي سبب، منمسحش حاجة — الجلسة تفضل شغالة من مكانها القديم.
    }
  }

  @override
  Future<String?> accessToken() async {
    final v = await _secure.read(key: _key);
    _hasToken = v != null && v.isNotEmpty;
    return v;
  }

  @override
  Future<bool> hasAccessToken() async => _hasToken;

  @override
  Future<void> persistSession(String persistSessionString) async {
    await _secure.write(key: _key, value: persistSessionString);
    _hasToken = persistSessionString.isNotEmpty;
  }

  @override
  Future<void> removePersistedSession() async {
    await _secure.delete(key: _key);
    _hasToken = false;
  }
}
