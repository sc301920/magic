import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/services.dart' show rootBundle;

/// 加载高德 Key：优先工程目录 `config/amap.local.properties`（桌面本地），
/// 其次打包资源 `assets/amap.local.properties`（真机 / CI 直接打包可用，无需环境变量）。
abstract final class AmapLocalConfig {
  static const String _fileName = 'amap.local.properties';
  static const String _exampleFileName = 'amap.local.properties.example';
  static const String _configDir = 'config';
  static const String _assetPath = 'assets/amap.local.properties';

  static Future<Map<String, String>> load() async {
    if (kIsWeb) {
      return const <String, String>{};
    }

    for (final File file in _candidateFiles()) {
      if (!file.existsSync()) {
        continue;
      }
      final Map<String, String> values =
          _parseProperties(await file.readAsString());
      if (values.isNotEmpty) {
        if (kDebugMode && file.path.contains(_exampleFileName)) {
          // ignore: avoid_print
          print(
            '[AmapConfig] 正在使用 $_exampleFileName，'
            '建议复制为 $_fileName 后再填入 Key',
          );
        }
        return values;
      }
    }

    try {
      final String asset = await rootBundle.loadString(_assetPath);
      final Map<String, String> values = _parseProperties(asset);
      if (values.isNotEmpty) {
        return values;
      }
    } catch (_) {}

    return const <String, String>{};
  }

  static List<File> _candidateFiles() {
    final List<File> files = <File>[];
    final Set<String> seen = <String>{};

    void addDirectory(String directory) {
      final String normalized = _normalizeDirectory(directory);
      if (normalized.isEmpty) {
        return;
      }

      final String propertiesPath =
          '$normalized/$_configDir/$_fileName'.replaceAll('\\', '/');
      if (seen.add(propertiesPath)) {
        files.add(File(propertiesPath));
      }

      if (kDebugMode) {
        final String examplePath =
            '$normalized/$_configDir/$_exampleFileName'.replaceAll('\\', '/');
        if (seen.add(examplePath)) {
          files.add(File(examplePath));
        }
      }
    }

    addDirectory(Directory.current.path);
    addDirectory('.');

    try {
      Directory directory = File(Platform.resolvedExecutable).parent;
      for (int depth = 0; depth < 8; depth++) {
        addDirectory(directory.path);
        if (_hasPubspec(directory.path)) {
          break;
        }
        if (directory.parent.path == directory.path) {
          break;
        }
        directory = directory.parent;
      }
    } catch (_) {}

    return files;
  }

  static bool _hasPubspec(String directory) {
    return File('${_normalizeDirectory(directory)}/pubspec.yaml').existsSync();
  }

  static String _normalizeDirectory(String directory) {
    try {
      return Directory(directory).absolute.path;
    } catch (_) {
      return directory;
    }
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
