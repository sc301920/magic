import '../data/city_name_utils.dart';
import '../data/city_recommend_catalog.dart';
import '../models/travel_city.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'city_recommend_service.dart';

class AiRecommendResult {
  const AiRecommendResult({
    required this.items,
    required this.fromAi,
  });

  final List<CityRecommendation> items;
  final bool fromAi;
}

/// 通过后端 DeepSeek-V4-Flash 获取城市推荐；失败时回退本地规则。
class AiCityRecommendApi {
  AiCityRecommendApi._();

  static final AiCityRecommendApi instance = AiCityRecommendApi._();

  final ApiClient _api = ApiClient.instance;
  final CityRecommendService _local = const CityRecommendService();

  Future<AiRecommendResult> recommend({
    required List<TravelCity> visited,
    required List<TravelCity> wishlist,
    DateTime? now,
    Set<String> excludeNames = const <String>{},
  }) async {
    try {
      final Map<String, dynamic> res = await _request(
        visited: visited,
        wishlist: wishlist,
        now: now,
        excludeNames: excludeNames,
      );
      final List<CityRecommendation> items = _mapResponse(
        res,
        visited: visited,
        wishlist: wishlist,
      );
      if (items.isNotEmpty) {
        return AiRecommendResult(
          items: items,
          fromAi: res['fromAi'] == true,
        );
      }
    } catch (_) {
      // 回退本地
    }
    return AiRecommendResult(
      items: _local.recommend(
        visited: visited,
        wishlist: wishlist,
        now: now,
        excludeNames: excludeNames,
      ),
      fromAi: false,
    );
  }

  Future<CityRecommendation?> replaceSlot({
    required RecommendSlot slot,
    required List<CityRecommendation> current,
    required List<TravelCity> visited,
    required List<TravelCity> wishlist,
    DateTime? now,
  }) async {
    final Set<String> exclude =
        current.map((CityRecommendation e) => e.cityName).toSet();
    try {
      final Map<String, dynamic> res = await _request(
        visited: visited,
        wishlist: wishlist,
        now: now,
        excludeNames: exclude,
        slot: _slotApi(slot),
      );
      final List<CityRecommendation> items = _mapResponse(
        res,
        visited: visited,
        wishlist: wishlist,
        forceSlot: slot,
      );
      if (items.isNotEmpty) {
        final CityRecommendation first = items.first;
        return CityRecommendation(
          profile: first.profile,
          slot: slot,
          matchPercent: first.matchPercent,
          headline: '${slot.titlePrefix}：${first.profile.name}',
          subtitle: first.subtitle,
          bottomTag: first.bottomTag,
          reasonSpans: first.reasonSpans,
          fromWishlist: first.fromWishlist,
          matchedThemes: first.matchedThemes,
          visitedRefs: first.visitedRefs,
        );
      }
    } catch (_) {
      // 回退本地
    }
    return _local.replaceSlot(
      slot: slot,
      current: current,
      visited: visited,
      wishlist: wishlist,
      now: now,
    );
  }

  Future<Map<String, dynamic>> _request({
    required List<TravelCity> visited,
    required List<TravelCity> wishlist,
    DateTime? now,
    Set<String> excludeNames = const <String>{},
    String? slot,
  }) {
    final DateTime at = now ?? DateTime.now();
    final Set<String> visitedKeys = <String>{};
    for (final TravelCity c in visited) {
      final String raw = c.name.trim();
      if (raw.isEmpty) {
        continue;
      }
      visitedKeys.add(raw);
      visitedKeys.add(normalizeCityDisplayName(raw));
    }
    final Set<String> exclude = <String>{
      ...excludeNames,
      ...visitedKeys,
    };
    final List<String> candidates = kRecommendCityCatalog
        .map((RecommendCityProfile p) => p.name)
        .where((String name) {
          final String key = normalizeCityDisplayName(name);
          return !visitedKeys.contains(name) && !visitedKeys.contains(key);
        })
        .toList(growable: false);
    return AuthService.instance.withFreshToken(
      (String? token) => _api.post(
        '/v1/ai/city-recommend',
        accessToken: token,
        body: <String, dynamic>{
          'visited': visited.map((TravelCity c) => c.name).toList(),
          'wishlist': wishlist.map((TravelCity c) => c.name).toList(),
          'candidateNames': candidates,
          'excludeNames': exclude.toList(),
          'month': at.month,
          if (slot != null) 'slot': slot,
        },
      ),
    );
  }

  List<CityRecommendation> _mapResponse(
    Map<String, dynamic> res, {
    required List<TravelCity> visited,
    required List<TravelCity> wishlist,
    RecommendSlot? forceSlot,
  }) {
    final Object? rawItems = res['items'];
    if (rawItems is! List) {
      return const <CityRecommendation>[];
    }
    final Set<String> visitedKeys = visited
        .map((TravelCity c) => normalizeCityDisplayName(c.name))
        .toSet();
    final Set<String> wishlistKeys = wishlist
        .map((TravelCity c) => normalizeCityDisplayName(c.name))
        .toSet();
    final List<String> visitedRefs = visited
        .map((TravelCity c) => normalizeCityDisplayName(c.name))
        .where((String n) => findRecommendProfile(n) != null)
        .take(3)
        .toList();

    final List<CityRecommendation> out = <CityRecommendation>[];
    for (int i = 0; i < rawItems.length; i++) {
      final Object? row = rawItems[i];
      if (row is! Map) {
        continue;
      }
      final Map<String, dynamic> m = Map<String, dynamic>.from(row);
      final String cityName = (m['cityName'] ?? '').toString().trim();
      final RecommendCityProfile? profile = findRecommendProfile(cityName) ??
          findRecommendProfile(normalizeCityDisplayName(cityName));
      if (profile == null) {
        continue;
      }
      // 兜底：足迹城市绝不进入推荐列表
      final String profileKey = normalizeCityDisplayName(profile.name);
      if (visitedKeys.contains(profileKey) ||
          visitedKeys.contains(normalizeCityDisplayName(cityName))) {
        continue;
      }
      final RecommendSlot slot = forceSlot ??
          _parseSlot((m['slot'] ?? '').toString(), i);
      final int match = _asInt(m['matchPercent'], 78).clamp(62, 96);
      final String subtitle =
          (m['subtitle'] ?? profile.tagline).toString().trim();
      final String bottomTag =
          (m['bottomTag'] ?? 'AI 推荐').toString().trim();
      final String reason = (m['reason'] ?? '').toString().trim();
      final List<String> themes = _asStringList(m['matchedThemes']);
      final bool fromWishlist =
          wishlistKeys.contains(normalizeCityDisplayName(profile.name));

      final List<RecommendReasonSpan> spans = reason.isEmpty
          ? <RecommendReasonSpan>[
              RecommendReasonSpan(profile.tagline),
            ]
          : <RecommendReasonSpan>[
              RecommendReasonSpan(reason),
            ];

      out.add(CityRecommendation(
        profile: profile,
        slot: slot,
        matchPercent: match,
        headline: '${slot.titlePrefix}：${profile.name}',
        subtitle: subtitle.isEmpty ? profile.tagline : subtitle,
        bottomTag: bottomTag.isEmpty ? 'AI 推荐' : bottomTag,
        reasonSpans: spans,
        fromWishlist: fromWishlist,
        matchedThemes: themes.isEmpty ? profile.themes.take(2).toList() : themes,
        visitedRefs: visitedRefs,
      ));
    }
    return out;
  }

  static RecommendSlot _parseSlot(String raw, int index) {
    switch (raw) {
      case 'bestNow':
        return RecommendSlot.bestNow;
      case 'wishlistFirst':
        return RecommendSlot.wishlistFirst;
      case 'explore':
        return RecommendSlot.explore;
      default:
        return switch (index) {
          0 => RecommendSlot.bestNow,
          1 => RecommendSlot.wishlistFirst,
          _ => RecommendSlot.explore,
        };
    }
  }

  static String _slotApi(RecommendSlot slot) {
    switch (slot) {
      case RecommendSlot.bestNow:
        return 'bestNow';
      case RecommendSlot.wishlistFirst:
        return 'wishlistFirst';
      case RecommendSlot.explore:
        return 'explore';
    }
  }

  static int _asInt(Object? v, int fallback) {
    if (v is int) {
      return v;
    }
    if (v is num) {
      return v.toInt();
    }
    return int.tryParse(v?.toString() ?? '') ?? fallback;
  }

  static List<String> _asStringList(Object? v) {
    if (v is! List) {
      return const <String>[];
    }
    return v
        .map((Object? e) => e.toString().trim())
        .where((String s) => s.isNotEmpty)
        .toList();
  }
}
