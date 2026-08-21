import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 主页一次性新用户引导是否已展示。
class HomeOnboardingPrefs {
  HomeOnboardingPrefs._();

  static const String _keySeen = 'home_map_onboarding_seen_v3';

  /// 递增后可让首页重新弹出指引。
  static final ValueNotifier<int> replayTicket = ValueNotifier<int>(0);

  static Future<bool> hasSeen() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keySeen) ?? false;
  }

  static Future<void> markSeen() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySeen, true);
  }

  static Future<void> clearSeen() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keySeen);
  }

  static Future<void> requestReplay() async {
    await clearSeen();
    replayTicket.value++;
  }
}
