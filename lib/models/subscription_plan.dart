/// 订阅档位与套餐定义（与 UI 设计稿三档对齐）。
enum SubscriptionTier {
  free,
  pro,
  max,
}

enum BillingCycle {
  monthly,
  yearly,
}

/// 各档位权益上限；`null` 表示无限制。
class PlanEntitlements {
  const PlanEntitlements({
    required this.maxAlbums,
    required this.maxPhotosPerLocation,
    required this.cloudBackup,
    required this.posterTemplates,
    required this.aiTravelSummary,
    required this.collaborationMapMembers,
  });

  final int? maxAlbums;
  final int? maxPhotosPerLocation;
  final bool cloudBackup;
  /// 0 表示不可用；Max 的 12+ 表示含自定义模板。
  final int posterTemplates;
  final bool aiTravelSummary;
  final int? collaborationMapMembers;

  static const PlanEntitlements free = PlanEntitlements(
    maxAlbums: 3,
    maxPhotosPerLocation: 3,
    cloudBackup: false,
    posterTemplates: 0,
    aiTravelSummary: false,
    collaborationMapMembers: null,
  );

  static const PlanEntitlements pro = PlanEntitlements(
    maxAlbums: null,
    maxPhotosPerLocation: 10,
    cloudBackup: true,
    posterTemplates: 5,
    aiTravelSummary: false,
    collaborationMapMembers: null,
  );

  static const PlanEntitlements max = PlanEntitlements(
    maxAlbums: null,
    maxPhotosPerLocation: null,
    cloudBackup: true,
    posterTemplates: 12,
    aiTravelSummary: true,
    collaborationMapMembers: null,
  );

  static PlanEntitlements forTier(SubscriptionTier tier) {
    switch (tier) {
      case SubscriptionTier.free:
        return free;
      case SubscriptionTier.pro:
        return pro;
      case SubscriptionTier.max:
        return max;
    }
  }

  String formatPhotoLimit() =>
      maxPhotosPerLocation == null ? '无限' : '$maxPhotosPerLocation 张';

  String formatPoster() {
    if (posterTemplates <= 0) {
      return '不可用';
    }
    if (tierHasCustomPosters) {
      return '$posterTemplates 种 + 自定义';
    }
    return '$posterTemplates 种模板';
  }

  bool get tierHasCustomPosters =>
      posterTemplates >= 12 && aiTravelSummary;
}

class SubscriptionPlan {
  const SubscriptionPlan({
    required this.tier,
    required this.name,
    required this.tagline,
    required this.yearlyPriceYuan,
    required this.monthlyPriceYuan,
    this.originalYearlyPriceYuan,
    this.highlightFeatures,
    this.excludedFeatures,
    this.isMostPopular = false,
    this.supportsTrial = false,
    this.trialDays = 7,
  });

  final SubscriptionTier tier;
  final String name;
  final String tagline;
  final int yearlyPriceYuan;
  final int monthlyPriceYuan;
  final int? originalYearlyPriceYuan;
  final List<String>? highlightFeatures;
  final List<String>? excludedFeatures;
  final bool isMostPopular;
  final bool supportsTrial;
  final int trialDays;

  PlanEntitlements get entitlements => PlanEntitlements.forTier(tier);

  int priceFor(BillingCycle cycle) =>
      cycle == BillingCycle.yearly ? yearlyPriceYuan : monthlyPriceYuan;

  String priceLabel(BillingCycle cycle) {
    if (tier == SubscriptionTier.free) {
      return '免费';
    }
    final int price = priceFor(cycle);
    return cycle == BillingCycle.yearly ? '¥$price/年' : '¥$price/月';
  }

  static const SubscriptionPlan free = SubscriptionPlan(
    tier: SubscriptionTier.free,
    name: '免费版',
    tagline: '轻量体验，随时开始',
    yearlyPriceYuan: 0,
    monthlyPriceYuan: 0,
    highlightFeatures: <String>[
      '每地点 3 张照片',
      '本地存储',
      '基础地图记录',
    ],
  );

  static const SubscriptionPlan pro = SubscriptionPlan(
    tier: SubscriptionTier.pro,
    name: 'Pro',
    tagline: '认真记录每一次旅行',
    yearlyPriceYuan: 28,
    monthlyPriceYuan: 5,
    originalYearlyPriceYuan: 48,
    isMostPopular: true,
    supportsTrial: true,
    highlightFeatures: <String>[
      '每地点最多 10 张照片',
      '云端备份 · 多端同步',
      '旅行海报生成（5 种模板）',
    ],
    excludedFeatures: <String>[
      'AI 旅行摘要生成',
    ],
  );

  static const SubscriptionPlan max = SubscriptionPlan(
    tier: SubscriptionTier.max,
    name: 'Max',
    tagline: '深度旅行者的首选',
    yearlyPriceYuan: 68,
    monthlyPriceYuan: 12,
    originalYearlyPriceYuan: 118,
    highlightFeatures: <String>[
      'Pro 全部功能',
      '每地点无限照片',
      'AI 旅行摘要（自动生成）',
      '高级海报（12 种模板 + 自定义）',
    ],
  );

  static const List<SubscriptionPlan> all = <SubscriptionPlan>[
    free,
    pro,
    max,
  ];

  static SubscriptionPlan forTier(SubscriptionTier tier) {
    return all.firstWhere((SubscriptionPlan p) => p.tier == tier);
  }
}

/// 功能对比行（用于 VIP 特权对比表）。
class FeatureComparisonRow {
  const FeatureComparisonRow({
    required this.category,
    required this.feature,
    required this.freeValue,
    required this.proValue,
    required this.maxValue,
    this.freeEnabled = true,
    this.proEnabled = true,
    this.maxEnabled = true,
    this.maxHighlight = false,
  });

  final String category;
  final String feature;
  final String freeValue;
  final String proValue;
  final String maxValue;
  final bool freeEnabled;
  final bool proEnabled;
  final bool maxEnabled;
  final bool maxHighlight;

  static const List<FeatureComparisonRow> rows = <FeatureComparisonRow>[
    FeatureComparisonRow(
      category: '存储与同步',
      feature: '每地点照片',
      freeValue: '3',
      proValue: '10',
      maxValue: '无限',
    ),
    FeatureComparisonRow(
      category: '存储与同步',
      feature: '云端备份',
      freeValue: '',
      proValue: '',
      maxValue: '',
      freeEnabled: false,
      proEnabled: true,
      maxEnabled: true,
    ),
    FeatureComparisonRow(
      category: '分享与创作',
      feature: '旅行海报',
      freeValue: '',
      proValue: '5 种模板',
      maxValue: '12 + 自定义',
      freeEnabled: false,
      proEnabled: true,
      maxEnabled: true,
    ),
    FeatureComparisonRow(
      category: '分享与创作',
      feature: 'AI 旅行摘要',
      freeValue: '',
      proValue: '',
      maxValue: '',
      freeEnabled: false,
      proEnabled: false,
      maxEnabled: true,
      maxHighlight: true,
    ),
  ];
}
