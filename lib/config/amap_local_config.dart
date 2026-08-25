import 'dart:io' show Directory, File, Platform;

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/services.dart' show rootBundle;

/// 加载高德 Key：
/// 1. 打包资源 `assets/amap.local.properties`（真机 / CI 必用）
/// 2. Debug 桌面额外可读工程 `config/amap.local.properties`
abstract final class AmapLocalConfig {
  static const String _fileName = 'amap.local.properties';
  static const String _configDir = 'config';
  static const String _assetPath = 'assets/amap.local.properties';

  static Future<Map<String, String>> load() async {
    if (kIsWeb) {
      return const <String, String>{};
    }

    // 真机优先 assets，避免沙盒扫盘。
    try {
      final String asset = await rootBundle.loadString(_assetPath);
      final Map<String, String> values = _parseProperties(asset);
      if (values.isNotEmpty) {
        return values;
      }
    } catch (_) {}

    if (kDebugMode && _isDesktop) {
      for (final File file in _desktopCandidateFiles()) {
        try {
          if (!file.existsSync()) {
            continue;
          }
          final Map<String, String> values =
              _parseProperties(await file.readAsString());
          if (values.isNotEmpty) {
            return values;
          }
        } catch (_) {}
      }
    }

    return const <String, String>{};
  }

  static bool get _isDesktop {
    if (kIsWeb) {
      return false;
    }
    return Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  }

  static List<File> _desktopCandidateFiles() {
    final List<File> files = <File>[];
    final Set<String> seen = <String>{};

    void addDirectory(String directory) {
      try {
        final String normalized = Directory(directory).absolute.path;
        final String path =
            '$normalized/$_configDir/$_fileName'.replaceAll('\\', '/');
        if (seen.add(path)) {
          files.add(File(path));
        }
      } catch (_) {}
    }

    addDirectory(Directory.current.path);
    addDirectory('.');
    return files;
  }

  static Map<String, String> _parseProperties(String content) {
    final Map<String, String> values = <String, String>{};
    final String normalized = content.replaceFirst('\uFEFF', '');
    for (final String rawLine in normalized.split('\n')) {
      final String line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) {
        continue;
      }
      final int index = line.indexOf('=');
      if (index <= 0) {
        continue;
      }
      final String key = line.substring(0, index).trim();
      final String value = line.substring(index + 1).trim();
      if (key.isNotEmpty && value.isNotEmpty) {
        values[key] = value;
      }
    }
    return values;
  }
}
