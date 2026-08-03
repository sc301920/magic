/// 城市足迹成就（按累计去过城市数解锁）。
/// 设计文档：自游记城市足迹成就系统 v1.0
class CityAchievement {
  const CityAchievement({
    required this.level,
    required this.minCities,
    required this.title,
    required this.description,
    required this.iconKey,
    this.milestone = false,
  });

  final int level;
  final int minCities;
  final String title;
  final String description;
  /// 视觉符号 key，便于后续换图标资源。
  final String iconKey;
  final bool milestone;
}

/// 11 级成长体系（Lv.0～Lv.10）。
const List<CityAchievement> kCityAchievements = <CityAchievement>[
  CityAchievement(
    level: 0,
    minCities: 0,
    title: '准备出发',
    description: '每一段旅程，都从期待开始',
    iconKey: 'luggage',
  ),
  CityAchievement(
    level: 1,
    minCities: 1,
    title: '旅途初见',
    description: '第一座城市，第一枚足迹',
    iconKey: 'flag',
    milestone: true,
  ),
  CityAchievement(
    level: 2,
    minCities: 3,
    title: '城市漫步者',
    description: '开始走进不同城市的街巷',
    iconKey: 'footprint',
  ),
  CityAchievement(
    level: 3,
    minCities: 5,
    title: '街巷拾光者',
    description: '收藏城市里平凡又闪亮的瞬间',
    iconKey: 'camera',
  ),
  CityAchievement(
    level: 4,
    minCities: 10,
    title: '足迹收藏家',
    description: '十座城市，组成第一本旅行图鉴',
    iconKey: 'collection',
    milestone: true,
  ),
  CityAchievement(
    level: 5,
    minCities: 20,
    title: '路线探索者',
    description: '城市之间，逐渐连成自己的路线',
    iconKey: 'route',
  ),
  CityAchievement(
    level: 6,
    minCities: 30,
    title: '山海行者',
    description: '走过街巷，也见过山海',
    iconKey: 'mountain',
    milestone: true,
  ),
  CityAchievement(
    level: 7,
    minCities: 50,
    title: '经纬旅人',
    description: '足迹开始跨越更远的经纬',
    iconKey: 'globe',
    milestone: true,
  ),
  CityAchievement(
    level: 8,
    minCities: 75,
    title: '远方追光者',
    description: '每一次出发，都在寻找新的风景',
    iconKey: 'star',
  ),
  CityAchievement(
    level: 9,
    minCities: 100,
    title: '百城旅行家',
    description: '一百座城市，见证一百种生活',
    iconKey: 'city_map',
    milestone: true,
  ),
  CityAchievement(
    level: 10,
    minCities: 200,
    title: '星球旅人',
    description: '把整颗星球，慢慢写进自己的游记',
    iconKey: 'planet',
    milestone: true,
  ),
];

/// 根据当前城市数解析成就进度。
class CityAchievementProgress {
  const CityAchievementProgress({
    required this.cityCount,
    required this.current,
    required this.next,
    required this.progress,
    required this.citiesToNext,
  });

  final int cityCount;
  final CityAchievement current;
  final CityAchievement? next;
  /// 当前等级到下一等级的进度，满级为 1.0。
  final double progress;
  /// 距离下一称号还差几座；已满级为 0。
  final int citiesToNext;

  bool get isMaxLevel => next == null;

  String get shareEyebrow => 'Lv.${current.level}';

  /// 分享卡主标题（成就称号）。
  String get shareTitle => current.title;

  /// 分享卡副文案。
  String get shareDescription => current.description;
}

CityAchievement getCurrentAchievement(int cityCount) {
  final int safe = cityCount < 0 ? 0 : cityCount;
  return kCityAchievements.lastWhere(
    (CityAchievement a) => safe >= a.minCities,
    orElse: () => kCityAchievements.first,
  );
}

CityAchievement? getNextAchievement(int cityCount) {
  final int safe = cityCount < 0 ? 0 : cityCount;
  for (final CityAchievement a in kCityAchievements) {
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

CityAchievementProgress resolveCityAchievement(int cityCount) {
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

/// 分享卡主色：随等级成长（文档色彩建议）。
ColorFamily achievementColorFamily(int level) {
  if (level >= 10) {
    return ColorFamily.planet;
  }
  if (level >= 9) {
    return ColorFamily.gold;
  }
  if (level >= 6) {
    return ColorFamily.starry;
  }
  if (level >= 3) {
    return ColorFamily.teal;
  }
  return ColorFamily.sky;
}

enum ColorFamily {
  sky,
  teal,
  starry,
  gold,
  planet,
}
