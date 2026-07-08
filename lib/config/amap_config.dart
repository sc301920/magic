import 'package:x_amap_base/x_amap_base.dart';

/// 高德原生地图 SDK Key（Android / iOS 各申请一个，与 Web 服务 Key 不同）。
abstract final class AmapConfig {
  static const String androidKey = String.fromEnvironment(
    'AMAP_ANDROID_KEY',
    defaultValue: '',
  );

  static const String iosKey = String.fromEnvironment(
    'AMAP_IOS_KEY',
    defaultValue: '',
  );

  static const AMapApiKey apiKeys = AMapApiKey(
    androidKey: androidKey,
    iosKey: iosKey,
  );

  static const AMapPrivacyStatement privacyStatement = AMapPrivacyStatement(
    hasContains: true,
    hasShow: true,
    hasAgree: true,
  );

  static bool get isConfigured =>
      androidKey.isNotEmpty || iosKey.isNotEmpty;

  /// Dart 侧未传 Key 时，仍可在 AndroidManifest / Info.plist 中配置原生 Key。
  static bool get hasDartSideKeys => isConfigured;
}
