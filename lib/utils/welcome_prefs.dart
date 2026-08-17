import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 首次打开 App 的欢迎启动页是否已看过。
class WelcomePrefs {
  WelcomePrefs._();

  static const String _keySeen = 'welcome_splash_seen_v1';

  static Future<bool> hasSeen() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keySeen) ?? false;
  }

  static Future<void> markSeen() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySeen, true);
  }

  @visibleForTesting
  static Future<void> clearSeen() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keySeen);
  }
}
