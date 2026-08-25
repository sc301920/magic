import 'dart:io' show File, Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

bool? _androidNativeAmapSupported;

/// 是否为 Android 模拟器（含 x86/x86_64，高德 SDK 无对应 native 库）。
bool _isAndroidEmulator() {
  try {
    final String buildProp =
        File('/system/build.prop').readAsStringSync().toLowerCase();
    if (buildProp.contains('ro.kernel.qemu=1') ||
        buildProp.contains('ro.boot.qemu=1')) {
      return true;
    }
  } catch (_) {}

  try {
    final String cpuinfo =
        File('/proc/cpuinfo').readAsStringSync().toLowerCase();
    if (cpuinfo.contains('intel') ||
        cpuinfo.contains('amd') ||
        cpuinfo.contains('x86')) {
      return true;
    }
  } catch (_) {}

  return false;
}

/// 高德 Android SDK 仅提供 ARM 架构 .so，模拟器无法加载原生地图。
bool _androidSupportsNativeAmap() {
  _androidNativeAmapSupported ??= !_isAndroidEmulator();
  return _androidNativeAmapSupported!;
}

/// 仅 Android 真机使用高德原生 SDK；iOS 统一走 WebView。
bool get useNativeAmap {
  if (kIsWeb) {
    return false;
  }
  if (Platform.isIOS) {
    return false;
  }
  if (Platform.isAndroid) {
    return _androidSupportsNativeAmap();
  }
  return false;
}

/// Windows / iOS（及 Android 模拟器可扩展）通过 WebView 嵌入高德 JS API 2.0。
bool get useAmapWebView {
  if (useNativeAmap || kIsWeb) {
    return false;
  }
  return Platform.isWindows || Platform.isIOS;
}

bool get isAndroidEmulator =>
    !kIsWeb && Platform.isAndroid && _isAndroidEmulator();

String get mapBackendLabel {
  if (useNativeAmap) {
    return '高德地图';
  }
  if (useAmapWebView) {
    return '高德地图（WebView）';
  }
  if (isAndroidEmulator) {
    return '开发底图（模拟器，非高德）';
  }
  return 'GeoJSON 开发底图';
}
