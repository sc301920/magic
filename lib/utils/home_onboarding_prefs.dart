import 'package:shared_preferences/shared_preferences.dart';

/// 主页一次性新用户引导是否已展示。
class HomeOnboardingPrefs {
  HomeOnboardingPrefs._();

  static const String _keySeen = 'home_map_onboarding_seen_v1';

  static Future<bool> hasSeen() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keySeen) ?? false;
  }

  static Future<void> markSeen() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySeen, true);
  }
}
