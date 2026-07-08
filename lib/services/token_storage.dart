import 'package:shared_preferences/shared_preferences.dart';

class StoredSession {
  const StoredSession({
    required this.accessToken,
    required this.refreshToken,
    this.phoneE164,
  });

  final String accessToken;
  final String refreshToken;
  final String? phoneE164;
}

class TokenStorage {
  static const String _accessKey = 'auth_access_token';
  static const String _refreshKey = 'auth_refresh_token';
  static const String _phoneKey = 'auth_phone_e164';

  static Future<StoredSession?> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? access = prefs.getString(_accessKey);
    final String? refresh = prefs.getString(_refreshKey);
    if (access == null || refresh == null) {
      return null;
    }
    return StoredSession(
      accessToken: access,
      refreshToken: refresh,
      phoneE164: prefs.getString(_phoneKey),
    );
  }

  static Future<void> save({
    required String accessToken,
    required String refreshToken,
    String? phoneE164,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accessKey, accessToken);
    await prefs.setString(_refreshKey, refreshToken);
    if (phoneE164 != null) {
      await prefs.setString(_phoneKey, phoneE164);
    }
  }

  static Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accessKey);
    await prefs.remove(_refreshKey);
    await prefs.remove(_phoneKey);
  }
}
