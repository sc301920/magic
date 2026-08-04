import 'package:shared_preferences/shared_preferences.dart';

/// 本地「最近同行」姓名列表（设备级，非服务端）。
abstract final class CompanionHistoryPrefs {
  static const String _key = 'companion_history_names_v1';
  static const int _maxItems = 30;

  static Future<List<String>> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String>? raw = prefs.getStringList(_key);
    if (raw == null || raw.isEmpty) {
      return const <String>[];
    }
    return raw
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList(growable: false);
  }

  /// 将本次使用的姓名插到最前，去重并截断。
  static Future<List<String>> remember(Iterable<String> names) async {
    final List<String> incoming = names
        .map((String s) => s.trim())
        .where((String s) => s.isNotEmpty)
        .toList();
    if (incoming.isEmpty) {
      return load();
    }
    final List<String> existing = await load();
    final List<String> merged = <String>[];
    final Set<String> seen = <String>{};
    for (final String name in <String>[...incoming, ...existing]) {
      if (seen.add(name)) {
        merged.add(name);
      }
      if (merged.length >= _maxItems) {
        break;
      }
    }
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, merged);
    return merged;
  }
}
