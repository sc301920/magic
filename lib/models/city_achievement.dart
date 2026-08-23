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

  factory CityAchievement.fromJson(Map<String, dynamic> json) {
    return CityAchievement(
      level: (json['level'] as num?)?.toInt() ?? 0,
      minCities: (json['minCities'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      iconKey: json['iconKey'] as String? ?? 'luggage',
      milestone: json['milestone'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'level': level,
        'minCities': minCities,
        'title': title,
        'description': description,
        'iconKey': iconKey,
        'milestone': milestone,
      };
}

/// 11 级成长体系（Lv.0～Lv.10）。
const List<CityAchievement> kCityAchievements = <CityAchievement>[
  CityAchievement(
    level: 0,
    minCities: 0,
    title: '还在家里',
    description: '沙发才是终点站',
    iconKey: 'luggage',
  ),
  CityAchievement(
    level: 1,
    minCities: 1,
    title: '成功出门',
    description: '跨出家门，算正式启程',
    iconKey: 'flag',
    milestone: true,
  ),
  CityAchievement(
    level: 2,
    minCities: 3,
    title: '开始乱逛',
    description: '路线不重要，逛到哪算哪',
    iconKey: 'footprint',
  ),
  CityAchievement(
    level: 3,
    minCities: 5,
    title: '地图有点脏了',
    description: '点亮的城市，开始连成片',
    iconKey: 'camera',
  ),
  CityAchievement(
    level: 4,
    minCities: 10,
    title: '相册塞不下了',
    description: '十座城市，照片先爆仓',
    iconKey: 'collection',
    milestone: true,
  ),
  CityAchievement(
    level: 5,
    minCities: 20,
    title: '导航不太可信',
    description: '跟着感觉走，偶尔也会对',
    iconKey: 'route',
  ),
  CityAchievement(
    level: 6,
    minCities: 30,
    title: '山海都是邻居',
    description: '远一点的风景，也像隔壁',
    iconKey: 'mountain',
    milestone: true,
  ),
  CityAchievement(
    level: 7,
    minCities: 50,
    title: '地图开始认识你',
    description: '打开地图，先看到自己的足迹',
    iconKey: 'globe',
    milestone: true,
  ),
  CityAchievement(
    level: 8,
    minCities: 75,
    title: '远方已读不回',
    description: '远方见过你，却不一定记得回',
    iconKey: 'star',
  ),
  CityAchievement(
    level: 9,
    minCities: 100,
    title: '地球熟客',
    description: '一百座城，算半个老熟人',
    iconKey: 'city_map',
    milestone: true,
  ),
  CityAchievement(
    level: 10,
    minCities: 200,
    title: '建议办张星球年卡',
    description: '走得够远，该办个长期通行证了',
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
