import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/city_achievement.dart';
import 'api_client.dart';

/// 从服务端 `/v1/achievements` 加载成就配置，失败时使用内置默认。
class AchievementService extends ChangeNotifier {
  AchievementService._();

  static final AchievementService instance = AchievementService._();

  static const String _cacheKey = 'city_achievements_v1';

  final ApiClient _api = ApiClient.instance;
  List<CityAchievement> _items = List<CityAchievement>.from(kCityAchievements);

  List<CityAchievement> get items => _items;

  Future<void> loadCached() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) {
        return;
      }
      final List<CityAchievement>? parsed = _parseItems(raw);
      if (parsed != null && parsed.isNotEmpty) {
        _items = parsed;
        notifyListeners();
      }
    } catch (_) {
      // ignore corrupt cache
    }
  }

  Future<void> refreshFromServer() async {
    try {
      final Map<String, dynamic> res =
          await _api.get('/v1/achievements');
      final dynamic rawItems = res['items'];
      if (rawItems is! List || rawItems.isEmpty) {
        if (kDebugMode) {
          debugPrint('[AchievementService] 服务端返回空列表，保留当前配置');
        }
        return;
      }
      final List<CityAchievement> next = rawItems
          .whereType<Map>()
          .map((Map<dynamic, dynamic> e) =>
              CityAchievement.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((CityAchievement a, CityAchievement b) =>
            a.level.compareTo(b.level));
      if (next.isEmpty) {
        return;
      }
      _items = next;
      notifyListeners();
      await _persistCache(next);
      if (kDebugMode) {
        debugPrint(
          '[AchievementService] 已同步 ${next.length} 条成就，Lv.0=${next.first.title}',
        );
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[AchievementService] 拉取成就失败: $e\n$st');
      }
    }
  }

  Future<void> _persistCache(List<CityAchievement> list) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String encoded = jsonEncode(
        list.map((CityAchievement e) => e.toJson()).toList(),
      );
      await prefs.setString(_cacheKey, encoded);
    } catch (_) {
      // ignore
    }
  }

  List<CityAchievement>? _parseItems(String raw) {
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List) {
        return null;
      }
      final List<CityAchievement> list = decoded
          .whereType<Map>()
          .map((Map<dynamic, dynamic> e) =>
              CityAchievement.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((CityAchievement a, CityAchievement b) =>
            a.level.compareTo(b.level));
      return list.isEmpty ? null : list;
    } catch (_) {
      return null;
    }
  }

  CityAchievement getCurrentAchievement(int cityCount) {
    final int safe = cityCount < 0 ? 0 : cityCount;
    return _items.lastWhere(
      (CityAchievement a) => safe >= a.minCities,
      orElse: () => _items.first,
    );
  }

  CityAchievement? getNextAchievement(int cityCount) {
    final int safe = cityCount < 0 ? 0 : cityCount;
    for (final CityAchievement a in _items) {
      if (a.minCities > safe) {
        return a;
      }
    }
    return null;
  }

  double getAchievementProgress(int cityCount) {
    final CityAchievement current = getCurrentAchievement(cityCount);
    final CityAchievement? next = getNextAchievement(cityCount);
    if (next == null) {
      return 1.0;
    }
    final int totalRange = next.minCities - current.minCities;
    if (totalRange <= 0) {
      return 1.0;
    }
    final int currentRange = cityCount - current.minCities;
    return (currentRange / totalRange).clamp(0.0, 1.0);
  }

  CityAchievementProgress resolve(int cityCount) {
    final int safe = cityCount < 0 ? 0 : cityCount;
    final CityAchievement current = getCurrentAchievement(safe);
    final CityAchievement? next = getNextAchievement(safe);
    final int citiesToNext =
        next == null ? 0 : (next.minCities - safe).clamp(0, next.minCities);
    return CityAchievementProgress(
      cityCount: safe,
      current: current,
      next: next,
      progress: getAchievementProgress(safe),
      citiesToNext: citiesToNext,
    );
  }
}

CityAchievement getCurrentAchievement(int cityCount) =>
    AchievementService.instance.getCurrentAchievement(cityCount);

CityAchievement? getNextAchievement(int cityCount) =>
    AchievementService.instance.getNextAchievement(cityCount);

double getAchievementProgress(int cityCount) =>
    AchievementService.instance.getAchievementProgress(cityCount);

CityAchievementProgress resolveCityAchievement(int cityCount) =>
    AchievementService.instance.resolve(cityCount);
