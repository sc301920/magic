/// 订阅档位与套餐定义（对齐《自游记 VIP 套餐与会员权益方案》v1.0）。
enum SubscriptionTier {
  free,
  pro,
  max,
}

enum BillingCycle {
  monthly,
  yearly,
}

enum ExportQuality {
  standard,
  hd,
  fullHd,
}

/// 各档位权益上限；`null` 表示无限制，模板数 `-1` 表示全部。
class PlanEntitlements {
  const PlanEntitlements({
    required this.maxAlbums,
    required this.maxPhotosPerLocation,
    required this.storageMb,
    required this.cloudBackup,
    required this.posterTemplates,
    required this.aiVoiceMonthlyLimit,
    required this.aiPostcardMonthlyLimit,
    required this.aiTravelCopy,
    required this.aiCityMemorySummary,
    required this.aiAnnualSummary,
    required this.removeWatermark,
    required this.exportQuality,
    this.collaborationMapMembers,
  });

  /// 可创建城市数；全档支持多城市时为 `null`。
  final int? maxAlbums;
  final int? maxPhotosPerLocation;
  /// 云端总存储（MB）。
  final int storageMb;
  final bool cloudBackup;
  /// 分享模板套数；`-1` = 全部模板。
  final int posterTemplates;
  final int aiVoiceMonthlyLimit;
  /// AI 明信片：Free=1（终身），Pro/Max 为每月额度。
  final int aiPostcardMonthlyLimit;
  /// 是否可用 AI 旅行文案（免费为基础体验）。
  final bool aiTravelCopy;
  final bool aiCityMemorySummary;
  final bool aiAnnualSummary;
  final bool removeWatermark;
  final ExportQuality exportQuality;
  final int? collaborationMapMembers;

  bool get aiTravelSummary => aiCityMemorySummary || aiAnnualSummary;

  static const PlanEntitlements free = PlanEntitlements(
    maxAlbums: null,
    maxPhotosPerLocation: 3,
    storageMb: 300,
    cloudBackup: true,
    posterTemplates: 1,
    aiVoiceMonthlyLimit: 0,
    aiPostcardMonthlyLimit: 1,
    aiTravelCopy: true,
    aiCityMemorySummary: false,
    aiAnnualSummary: false,
    removeWatermark: false,
    exportQuality: ExportQuality.standard,
  );

  static const PlanEntitlements pro = PlanEntitlements(
    maxAlbums: null,
    maxPhotosPerLocation: 50,
    storageMb: 10 * 1024,
    cloudBackup: true,
    posterTemplates: 6,
    aiVoiceMonthlyLimit: 20,
    aiPostcardMonthlyLimit: 20,
    aiTravelCopy: true,
    aiCityMemorySummary: true,
    aiAnnualSummary: false,
    removeWatermark: false,
    exportQuality: ExportQuality.hd,
  );

  static const PlanEntitlements max = PlanEntitlements(
    maxAlbums: null,
    maxPhotosPerLocation: 100,
    storageMb: 30 * 1024,
    cloudBackup: true,
    posterTemplates: -1,
    aiVoiceMonthlyLimit: 80,
    aiPostcardMonthlyLimit: 100,
    aiTravelCopy: true,
    aiCityMemorySummary: true,
    aiAnnualSummary: true,
    removeWatermark: true,
    exportQuality: ExportQuality.fullHd,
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

  String formatStorage() {
    if (storageMb < 1024) {
      return '${storageMb}MB';
    }
    final int gb = storageMb ~/ 1024;
    return '${gb}GB';
  }

  String formatPoster() {
    if (posterTemplates < 0) {
      return '全部模板';
    }
    if (posterTemplates <= 0) {
      return '不可用';
    }
    return '$posterTemplates 套模板';
  }

  String formatAiVoice() {
    if (aiVoiceMonthlyLimit <= 0) {
      return '不支持';
    }
    return '$aiVoiceMonthlyLimit 次/月';
  }

  String formatAiPostcard() {
    if (aiPostcardMonthlyLimit <= 0) {
      return '不可用';
    }
    if (aiPostcardMonthlyLimit == 1) {
      return '1 张';
    }
    return '$aiPostcardMonthlyLimit 张/月';
  }

  String formatExportQuality() {
    switch (exportQuality) {
      case ExportQuality.standard:
        return '普通清晰度';
      case ExportQuality.hd:
        return '高清';
      case ExportQuality.fullHd:
        return '超高清';
    }
  }

  bool get tierHasCustomPosters => posterTemplates < 0;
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
    this.badgeLabel,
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
  /// 角标文案，如「最受欢迎」。
  final String? badgeLabel;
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
    tagline: '免费记录你的每一次出发',
    yearlyPriceYuan: 0,
    monthlyPriceYuan: 0,
    highlightFeatures: <String>[
      '多城市旅行足迹',
      '每个城市 3 张照片',
      '1 套基础分享模板',
      'AI 明信片 1 张体验',
      '300MB 云端空间',
    ],
  );

  static const SubscriptionPlan pro = SubscriptionPlan(
    tier: SubscriptionTier.pro,
    name: 'Pro',
    tagline: '完整记录旅程，让 AI 为你的城市回忆配上声音',
    yearlyPriceYuan: 168,
    monthlyPriceYuan: 18,
    originalYearlyPriceYuan: 216,
    isMostPopular: true,
    badgeLabel: '最受欢迎',
    highlightFeatures: <String>[
      '每个城市最多 50 张照片',
      '每月 20 次 AI 语音',
      'AI 明信片 20 张/月',
      '6 套精美分享模板',
      '10GB 云端空间',
    ],
    excludedFeatures: <String>[
      '分享页去水印',
      'AI 年度旅行总结',
    ],
  );

  static const SubscriptionPlan max = SubscriptionPlan(
    tier: SubscriptionTier.max,
    name: 'Max',
    tagline: '把旅程变成值得长期收藏和分享的作品',
    yearlyPriceYuan: 368,
    monthlyPriceYuan: 38,
    originalYearlyPriceYuan: 456,
    badgeLabel: '高级体验',
    highlightFeatures: <String>[
      '每个城市最多 100 张照片',
      '每月 80 次 AI 语音',
      'AI 明信片 100 张/月',
      '全部高级分享模板',
      'AI 年度旅行总结',
      '高清无水印作品',
      '30GB 云端空间',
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
      category: '城市与照片',
      feature: '支持创建多个城市',
      freeValue: '',
      proValue: '',
      maxValue: '',
    ),
    FeatureComparisonRow(
      category: '城市与照片',
      feature: '每个城市照片上限',
      freeValue: '3张',
      proValue: '50张',
      maxValue: '100张',
    ),
    FeatureComparisonRow(
      category: '城市与照片',
      feature: '基础旅行记录',
      freeValue: '',
      proValue: '',
      maxValue: '',
    ),
    FeatureComparisonRow(
      category: '城市与照片',
      feature: '城市足迹地图',
      freeValue: '',
      proValue: '',
      maxValue: '',
    ),
    FeatureComparisonRow(
      category: '分享与创作',
      feature: '基础分享模板',
      freeValue: '1套',
      proValue: '6套',
      maxValue: '全部模板',
    ),
    FeatureComparisonRow(
      category: '分享与创作',
      feature: '分享页去水印',
      freeValue: '',
      proValue: '',
      maxValue: '',
      freeEnabled: false,
      proEnabled: false,
      maxEnabled: true,
      maxHighlight: true,
    ),
    FeatureComparisonRow(
      category: '分享与创作',
      feature: '高清图片导出',
      freeValue: '普通清晰度',
      proValue: '高清',
      maxValue: '超高清',
    ),
    FeatureComparisonRow(
      category: '分享与创作',
      feature: '新模板优先体验',
      freeValue: '',
      proValue: '部分',
      maxValue: '',
      freeEnabled: false,
      proEnabled: true,
      maxEnabled: true,
    ),
    FeatureComparisonRow(
      category: 'AI 能力',
      feature: 'AI 明信片海报',
      freeValue: '1张',
      proValue: '20张/月',
      maxValue: '100张/月',
    ),
    FeatureComparisonRow(
      category: 'AI 能力',
      feature: 'AI语音点亮',
      freeValue: '',
      proValue: '',
      maxValue: '',
      freeEnabled: false,
      proEnabled: true,
      maxEnabled: true,
    ),
    FeatureComparisonRow(
      category: 'AI 能力',
      feature: 'AI语音生成次数',
      freeValue: '—',
      proValue: '20次/月',
      maxValue: '80次/月',
      freeEnabled: false,
    ),
    FeatureComparisonRow(
      category: 'AI 能力',
      feature: 'AI旅行文案',
      freeValue: '基础体验',
      proValue: '',
      maxValue: '',
    ),
    FeatureComparisonRow(
      category: 'AI 能力',
      feature: 'AI城市回忆总结',
      freeValue: '',
      proValue: '',
      maxValue: '',
      freeEnabled: false,
      proEnabled: true,
      maxEnabled: true,
    ),
    FeatureComparisonRow(
      category: '存储与服务',
      feature: '云端存储空间',
      freeValue: '300MB',
      proValue: '10GB',
      maxValue: '30GB',
    ),
    FeatureComparisonRow(
      category: '存储与服务',
      feature: '客服优先级',
      freeValue: '普通',
      proValue: '优先',
      maxValue: '专属优先',
    ),
  ];
}
