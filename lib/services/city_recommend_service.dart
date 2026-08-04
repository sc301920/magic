import '../data/city_name_utils.dart';
import '../data/city_recommend_catalog.dart';
import '../models/travel_city.dart';

enum RecommendSlot {
  bestNow,
  wishlistFirst,
  explore,
}

extension RecommendSlotX on RecommendSlot {
  String get titlePrefix {
    switch (this) {
      case RecommendSlot.bestNow:
        return '现在最适合';
      case RecommendSlot.wishlistFirst:
        return '清单优先';
      case RecommendSlot.explore:
        return '探索推荐';
    }
  }
}

class CityRecommendation {
  const CityRecommendation({
    required this.profile,
    required this.slot,
    required this.matchPercent,
    required this.headline,
    required this.subtitle,
    required this.bottomTag,
    required this.reasonSpans,
    required this.fromWishlist,
    required this.matchedThemes,
    required this.visitedRefs,
  });

  final RecommendCityProfile profile;
  final RecommendSlot slot;
  final int matchPercent;
  final String headline;
  final String subtitle;
  final String bottomTag;
  final List<RecommendReasonSpan> reasonSpans;
  final bool fromWishlist;
  final List<String> matchedThemes;
  final List<String> visitedRefs;

  String get cityName => profile.name;

  TravelCity toTravelCity() {
    return TravelCity(
      name: profile.name,
      coordinate: profile.coordinate,
      days: 0,
      photos: 0,
      adcodePrefix: profile.adcodePrefix,
      status: 'wishlist',
    );
  }
}

class RecommendReasonSpan {
  const RecommendReasonSpan(this.text, {this.emphasis = false});

  final String text;
  final bool emphasis;
}

class CityRecommendService {
  const CityRecommendService();

  /// 生成三个固定推荐位；[excludeNames] 用于「换一个」。
  List<CityRecommendation> recommend({
    required List<TravelCity> visited,
    required List<TravelCity> wishlist,
    DateTime? now,
    Set<String> excludeNames = const <String>{},
  }) {
    final DateTime at = now ?? DateTime.now();
    final int month = at.month;
    final Set<String> visitedKeys = visited
        .map((TravelCity c) => normalizeCityDisplayName(c.name))
        .toSet();
    final Set<String> wishlistKeys = wishlist
        .map((TravelCity c) => normalizeCityDisplayName(c.name))
        .toSet();
    final Map<String, double> prefs = _buildPreference(visited);
    final List<MapEntry<String, double>> topVisitedThemes = prefs.entries.toList()
      ..sort((MapEntry<String, double> a, MapEntry<String, double> b) =>
          b.value.compareTo(a.value));
    final List<String> preferredThemes = topVisitedThemes
        .take(4)
        .map((MapEntry<String, double> e) => e.key)
        .toList();
    final List<String> visitedRefNames = visited
        .map((TravelCity c) => normalizeCityDisplayName(c.name))
        .where((String n) => findRecommendProfile(n) != null)
        .take(3)
        .toList();

    final List<_Scored> scored = <_Scored>[];
    for (final RecommendCityProfile profile in kRecommendCityCatalog) {
      final String key = normalizeCityDisplayName(profile.name);
      if (excludeNames.contains(key) || excludeNames.contains(profile.name)) {
        continue;
      }
      final bool alreadyVisited = visitedKeys.contains(key);
      final bool inWishlist = wishlistKeys.contains(key);
      // 已去过且不在想去清单中：不作为推荐
      if (alreadyVisited && !inWishlist) {
        continue;
      }
      final double score = _score(
        profile: profile,
        prefs: prefs,
        month: month,
        inWishlist: inWishlist,
        alreadyVisited: alreadyVisited,
      );
      scored.add(_Scored(profile: profile, score: score, inWishlist: inWishlist));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));

    final List<CityRecommendation> result = <CityRecommendation>[];
    final Set<String> used = <String>{};

    _Scored? bestNow;
    for (final _Scored s in scored) {
      if (!used.contains(s.profile.name)) {
        bestNow = s;
        break;
      }
    }
    if (bestNow != null) {
      used.add(bestNow.profile.name);
      result.add(_toRecommendation(
        scored: bestNow,
        slot: RecommendSlot.bestNow,
        preferredThemes: preferredThemes,
        visitedRefs: visitedRefNames,
      ));
    }

    // 2) 清单优先
    _Scored? wishlistPick;
    for (final _Scored s in scored) {
      if (s.inWishlist && !used.contains(s.profile.name)) {
        wishlistPick = s;
        break;
      }
    }
    wishlistPick ??= () {
      for (final _Scored s in scored) {
        if (!used.contains(s.profile.name)) {
          return s;
        }
      }
      return null;
    }();
    if (wishlistPick != null) {
      used.add(wishlistPick.profile.name);
      result.add(_toRecommendation(
        scored: wishlistPick,
        slot: RecommendSlot.wishlistFirst,
        preferredThemes: preferredThemes,
        visitedRefs: visitedRefNames,
      ));
    }

    // 3) 探索：偏好弱相关 / 小众主题优先
    _Scored? explore;
    for (final _Scored s in scored) {
      if (used.contains(s.profile.name)) {
        continue;
      }
      final bool niche = s.profile.themes.contains('小众') ||
          s.profile.themes.contains('历史文化') ||
          s.profile.themes.contains('古城');
      if (niche) {
        explore = s;
        break;
      }
    }
    explore ??= () {
      for (final _Scored s in scored) {
        if (!used.contains(s.profile.name)) {
          return s;
        }
      }
      return null;
    }();
    if (explore != null) {
      used.add(explore.profile.name);
      result.add(_toRecommendation(
        scored: explore,
        slot: RecommendSlot.explore,
        preferredThemes: preferredThemes,
        visitedRefs: visitedRefNames,
      ));
    }

    return result;
  }

  /// 为某一槽位换一座城市。
  CityRecommendation? replaceSlot({
    required RecommendSlot slot,
    required List<CityRecommendation> current,
    required List<TravelCity> visited,
    required List<TravelCity> wishlist,
    DateTime? now,
  }) {
    final Set<String> exclude = current.map((CityRecommendation e) => e.cityName).toSet();
    final List<CityRecommendation> next = recommend(
      visited: visited,
      wishlist: wishlist,
      now: now,
      excludeNames: exclude,
    );
    if (next.isEmpty) {
      return null;
    }
    // 优先同槽位风格：清单位优先想去，探索位优先小众
    CityRecommendation? pick;
    if (slot == RecommendSlot.wishlistFirst) {
      for (final CityRecommendation e in next) {
        if (e.fromWishlist) {
          pick = e;
          break;
        }
      }
    } else if (slot == RecommendSlot.explore) {
      for (final CityRecommendation e in next) {
        if (e.profile.themes.contains('小众') ||
            e.slot == RecommendSlot.explore) {
          pick = e;
          break;
        }
      }
    }
    pick ??= next.first;
    return CityRecommendation(
      profile: pick.profile,
      slot: slot,
      matchPercent: pick.matchPercent,
      headline: '${slot.titlePrefix}：${pick.profile.name}',
      subtitle: pick.subtitle,
      bottomTag: pick.bottomTag,
      reasonSpans: pick.reasonSpans,
      fromWishlist: pick.fromWishlist,
      matchedThemes: pick.matchedThemes,
      visitedRefs: pick.visitedRefs,
    );
  }

  Map<String, double> _buildPreference(List<TravelCity> visited) {
    final Map<String, double> prefs = <String, double>{};
    if (visited.isEmpty) {
      // 冷启动默认偏好
      prefs['慢生活'] = 0.7;
      prefs['美食'] = 0.65;
      prefs['海边'] = 0.55;
      prefs['历史文化'] = 0.5;
      return prefs;
    }
    for (final TravelCity city in visited) {
      final RecommendCityProfile? p =
          findRecommendProfile(normalizeCityDisplayName(city.name));
      if (p == null) {
        continue;
      }
      for (final String theme in p.themes) {
        prefs[theme] = (prefs[theme] ?? 0) + 1.0;
      }
    }
    final double maxV =
        prefs.values.fold<double>(0, (double a, double b) => a > b ? a : b);
    if (maxV <= 0) {
      return prefs;
    }
    return prefs.map((String k, double v) => MapEntry<String, double>(k, v / maxV));
  }

  double _score({
    required RecommendCityProfile profile,
    required Map<String, double> prefs,
    required int month,
    required bool inWishlist,
    required bool alreadyVisited,
  }) {
    double wishlistScore = inWishlist ? 1.0 : 0.0;
    if (alreadyVisited) {
      wishlistScore *= 0.4;
    }

    double pref = 0;
    for (final String theme in profile.themes) {
      pref += prefs[theme] ?? 0;
    }
    pref = (pref / profile.themes.length).clamp(0.0, 1.0);

    final double season =
        profile.bestMonths.contains(month) ? 1.0 : 0.35;
    final double duration = profile.maxDays <= 5 ? 0.85 : 0.6;
    final double budget = profile.budgetMax <= 2500 ? 0.8 : 0.55;
    final double novelty = profile.themes.contains('小众') ? 0.9 : 0.45;
    final double intent = inWishlist ? 0.9 : 0.55;

    return wishlistScore * 0.30 +
        pref * 0.20 +
        intent * 0.15 +
        season * 0.10 +
        duration * 0.08 +
        budget * 0.07 +
        0.05 * 0.7 + // transport placeholder
        novelty * 0.05;
  }

  CityRecommendation _toRecommendation({
    required _Scored scored,
    required RecommendSlot slot,
    required List<String> preferredThemes,
    required List<String> visitedRefs,
  }) {
    final RecommendCityProfile p = scored.profile;
    final List<String> matched = p.themes
        .where((String t) => preferredThemes.contains(t))
        .toList();
    if (matched.isEmpty) {
      matched.addAll(p.themes.take(2));
    }
    final int percent = (55 + scored.score * 40).round().clamp(62, 96);

    String subtitle;
    String bottomTag;
    switch (slot) {
      case RecommendSlot.bestNow:
        subtitle = p.themes.contains('海边')
            ? '沿海慢生活，适合周末放松'
            : '结合你的足迹与当前季节，适合近期出发';
        bottomTag = matched.isNotEmpty
            ? '符合你的${matched.first}偏好'
            : '当前季节较适合';
      case RecommendSlot.wishlistFirst:
        subtitle = scored.inWishlist
            ? '你心愿单中的优选目的地'
            : '综合匹配较高，值得列入计划';
        bottomTag = p.bestMonths.contains(DateTime.now().month)
            ? '气候适宜出行'
            : '可先加入计划择期出发';
      case RecommendSlot.explore:
        subtitle = p.tagline;
        bottomTag = p.themes.contains('小众') ? '小众文化深度游' : '尝试一点不同';
    }

    final List<RecommendReasonSpan> spans = _buildReason(
      profile: p,
      matchedThemes: matched,
      visitedRefs: visitedRefs,
      fromWishlist: scored.inWishlist,
    );

    return CityRecommendation(
      profile: p,
      slot: slot,
      matchPercent: percent,
      headline: '${slot.titlePrefix}：${p.name}',
      subtitle: subtitle,
      bottomTag: bottomTag,
      reasonSpans: spans,
      fromWishlist: scored.inWishlist,
      matchedThemes: matched,
      visitedRefs: visitedRefs,
    );
  }

  List<RecommendReasonSpan> _buildReason({
    required RecommendCityProfile profile,
    required List<String> matchedThemes,
    required List<String> visitedRefs,
    required bool fromWishlist,
  }) {
    final List<RecommendReasonSpan> spans = <RecommendReasonSpan>[];
    if (visitedRefs.isNotEmpty) {
      spans.add(const RecommendReasonSpan('根据你过去在'));
      spans.add(RecommendReasonSpan(
        visitedRefs.map((String e) => '「$e」').join('、'),
        emphasis: true,
      ));
      spans.add(const RecommendReasonSpan('的游记足迹，我们发现你更偏爱'));
    } else {
      spans.add(const RecommendReasonSpan('作为开始探索的第一步，我们留意到你可能喜欢'));
    }
    for (int i = 0; i < matchedThemes.length; i++) {
      if (i > 0) {
        spans.add(const RecommendReasonSpan('和'));
      }
      spans.add(RecommendReasonSpan(matchedThemes[i], emphasis: true));
    }
    spans.add(const RecommendReasonSpan('。'));
    spans.add(RecommendReasonSpan(profile.name, emphasis: true));
    spans.add(const RecommendReasonSpan('不仅'));
    spans.add(RecommendReasonSpan(profile.reasonHint, emphasis: true));
    spans.add(const RecommendReasonSpan('，'));
    spans.add(RecommendReasonSpan(profile.tagline));
    if (fromWishlist) {
      spans.add(const RecommendReasonSpan(' 它已在你的想去清单中，现在正是适合兑现的时候。'));
    } else {
      spans.add(const RecommendReasonSpan(' 正好符合你找一个安静角落放松一下的期待。'));
    }
    return spans;
  }
}

class _Scored {
  const _Scored({
    required this.profile,
    required this.score,
    required this.inWishlist,
  });

  final RecommendCityProfile profile;
  final double score;
  final bool inWishlist;
}
