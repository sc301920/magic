import 'package:flutter/foundation.dart';

/// 数据分析抽象；dev 环境打印日志，生产可替换为友盟/神策等实现。
abstract class AnalyticsService {
  void track(String event, [Map<String, Object?> params = const {}]);

  static AnalyticsService instance = DevAnalyticsService();
}

class DevAnalyticsService implements AnalyticsService {
  @override
  void track(String event, [Map<String, Object?> params = const {}]) {
    if (kDebugMode) {
      debugPrint('[analytics] $event ${params.isEmpty ? '' : params}');
    }
  }
}

/// 便捷方法，避免各处重复 import。
void trackEvent(String event, [Map<String, Object?> params = const {}]) {
  AnalyticsService.instance.track(event, params);
}
