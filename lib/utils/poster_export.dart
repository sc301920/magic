import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

/// 将海报 PNG 保存到系统相册或图片目录。
class PosterExport {
  PosterExport._();

  static Future<String> savePng(Uint8List bytes, {String? fileName}) async {
    final String name =
        fileName ?? 'travel_poster_${DateTime.now().millisecondsSinceEpoch}.png';

    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      await Gal.putImageBytes(bytes, name: name);
      return '海报已保存到相册';
    }

    Directory? dir;
    if (!kIsWeb && Platform.isWindows) {
      dir = await getApplicationDocumentsDirectory();
      final Directory pictures = Directory('${dir.path}${Platform.pathSeparator}Pictures');
      if (!await pictures.exists()) {
        await pictures.create(recursive: true);
      }
      dir = pictures;
    } else if (!kIsWeb && Platform.isMacOS) {
      final Directory? home = await getDownloadsDirectory();
      dir = home ?? await getApplicationDocumentsDirectory();
    } else {
      dir = await getApplicationDocumentsDirectory();
    }

    final File file = File('${dir.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(bytes, flush: true);
    return '海报已保存：${file.path}';
  }
}
