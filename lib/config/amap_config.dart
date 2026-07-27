import 'package:x_amap_base/x_amap_base.dart';

import 'amap_local_config.dart';

/// 高德地图 Key 配置（移动端 SDK Key 与 Web JS API Key 需分别申请）。
abstract final class AmapConfig {
  static const String _envAndroidKey = String.fromEnvironment(
    'AMAP_ANDROID_KEY',
    defaultValue: '',
  );

  static const String _envIosKey = String.fromEnvironment(
    'AMAP_IOS_KEY',
    defaultValue: '',
  );

  static const String _envWebKey = String.fromEnvironment(
    'AMAP_WEB_KEY',
    defaultValue: '',
  );

  static const String _envWebSecurityCode = String.fromEnvironment(
    'AMAP_WEB_SECURITY_CODE',
    defaultValue: '',
  );

  static const String _envWebServiceKey = String.fromEnvironment(
    'AMAP_WEB_SERVICE_KEY',
    defaultValue: '',
  );

  static String _localAndroidKey = '';
  static String _localIosKey = '';
  static String _localWebKey = '';
  static String _localWebSecurityCode = '';
  static String _localWebServiceKey = '';

  static String get androidKey =>
      _envAndroidKey.isNotEmpty ? _envAndroidKey : _localAndroidKey;

  static String get iosKey =>
      _envIosKey.isNotEmpty ? _envIosKey : _localIosKey;

  /// Web 端（JS API 2.0）Key，用于 Windows WebView 等非原生平台。
  static String get webKey =>
      _envWebKey.isNotEmpty ? _envWebKey : _localWebKey;

  /// Web 端安全密钥（与 webKey 配对，在高德控制台申请）。
  static String get webSecurityCode => _envWebSecurityCode.isNotEmpty
      ? _envWebSecurityCode
      : _localWebSecurityCode;

  /// Web 服务 API Key（POI 搜索等 REST 接口）。未配置时回退到 [webKey]。
  static String get webServiceKey {
    if (_envWebServiceKey.isNotEmpty) {
      return _envWebServiceKey;
    }
    if (_localWebServiceKey.isNotEmpty) {
      return _localWebServiceKey;
    }
    return webKey;
  }

  static AMapApiKey get apiKeys => AMapApiKey(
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

  static bool get hasWebKeys =>
      webKey.isNotEmpty && webSecurityCode.isNotEmpty;

  /// Dart 侧未传 Key 时，仍可在 AndroidManifest / Info.plist 中配置原生 Key。
  static bool get hasDartSideKeys => isConfigured;

  /// 启动时加载 `config/amap.local.properties`（`--dart-define` 优先）。
  static Future<void> loadLocal() async {
    final Map<String, String> values = await AmapLocalConfig.load();
    _localAndroidKey = values['AMAP_ANDROID_KEY'] ?? '';
    _localIosKey = values['AMAP_IOS_KEY'] ?? '';
    _localWebKey = values['AMAP_WEB_KEY'] ?? '';
    _localWebSecurityCode = values['AMAP_WEB_SECURITY_CODE'] ?? '';
    _localWebServiceKey = values['AMAP_WEB_SERVICE_KEY'] ?? '';
  }
}
