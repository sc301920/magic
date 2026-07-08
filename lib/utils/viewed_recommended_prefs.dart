import 'package:shared_preferences/shared_preferences.dart';

/// 热门推荐池「已看过」城市名持久化。
///
/// 唯一作用：控制首页热门 Dock 去重与视觉标记，不影响业务数据。
/// 存储位置：本地 SharedPreferences（非服务端字段）。
class ViewedRecommendedPrefs {
  ViewedRecommendedPrefs._();

  static const String _key = 'viewed_recommended_city_names_v1';

  static Future<Set<String>> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> raw = prefs.getStringList(_key) ?? <String>[];
    return raw.toSet();
  }

  static Future<void> save(Set<String> names) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, names.toList());
  }

  static Future<void> markViewed(String cityName) async {
    final Set<String> names = await load();
    if (names.add(cityName)) {
      await save(names);
    }
  }
}
