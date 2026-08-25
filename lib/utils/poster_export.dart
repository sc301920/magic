import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// 将海报 PNG 保存到系统相册或图片目录。
///
/// iOS/Android 走分享面板（可「存储图像」），避免 `gal` 插件在启动注册时
/// 导致真机 SIGSEGV 闪退（见 Runner-2026-08-25 崩溃栈）。
class PosterExport {
  PosterExport._();

  static Future<String> savePng(Uint8List bytes, {String? fileName}) async {
    final String name =
        fileName ?? 'travel_poster_${DateTime.now().millisecondsSinceEpoch}.png';

    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      final Directory temp = await getTemporaryDirectory();
      final File file = File('${temp.path}${Platform.pathSeparator}$name');
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles(
        <XFile>[XFile(file.path, mimeType: 'image/png', name: name)],
        subject: '自游记海报',
      );
      return '请在分享菜单中选择「存储图像」保存到相册';
    }

    Directory? dir;
    if (!kIsWeb && Platform.isWindows) {
      dir = await getApplicationDocumentsDirectory();
      final Directory pictures =
          Directory('${dir.path}${Platform.pathSeparator}Pictures');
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
