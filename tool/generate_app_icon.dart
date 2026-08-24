import 'dart:io';

import 'package:image/image.dart';

Future<void> main() async {
  const String sourcePath = 'assets/app_icon.png';
  const String windowsIcoPath = 'windows/runner/resources/app_icon.ico';

  final Image? source = decodeImage(await File(sourcePath).readAsBytes());
  if (source == null) {
    stderr.writeln('Failed to decode $sourcePath');
    exitCode = 1;
    return;
  }

  final Image icon = Image(width: source.width, height: source.height);
  icon.frames.clear();
  for (final int size in <int>[16, 32, 48, 64, 128, 256]) {
    icon.frames.add(
      copyResize(
        source,
        width: size,
        height: size,
        interpolation: Interpolation.cubic,
      ),
    );
  }

  await encodeIcoFile(windowsIcoPath, icon);
  stdout.writeln('Wrote $windowsIcoPath');
}
