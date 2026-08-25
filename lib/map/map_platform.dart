import 'dart:io' show File, Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

bool? _androidEmulatorCached;

/// 是否为 Android 模拟器（含 x86/x86_64）。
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

/// 各端均不再使用高德原生 SDK（统一 WebView / 开发底图）。
bool get useNativeAmap => false;

/// Windows / iOS / Android 通过 WebView 嵌入高德 JS API 2.0。
bool get useAmapWebView {
  if (kIsWeb) {
    return false;
  }
  return Platform.isWindows || Platform.isIOS || Platform.isAndroid;
}

bool get isAndroidEmulator {
  if (kIsWeb || !Platform.isAndroid) {
    return false;
  }
  return _androidEmulatorCached ??= _isAndroidEmulator();
}

String get mapBackendLabel {
  if (useAmapWebView) {
    return '高德地图（WebView）';
  }
  return 'GeoJSON 开发底图';
}
