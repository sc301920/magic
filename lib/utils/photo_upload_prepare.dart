import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// 上传前大图处理结果。
class PreparedPhotoUpload {
  const PreparedPhotoUpload({
    required this.bytes,
    required this.filename,
    required this.mimeType,
    required this.originalBytes,
    required this.compressed,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final String filename;
  final String mimeType;
  final int originalBytes;
  final bool compressed;
  final int width;
  final int height;
}

/// 大图压缩 / 缩放，避免超过服务端 10MB 限制并降低上传失败率。
abstract final class PhotoUploadPrepare {
  static const int maxSide = 2560;
  static const int maxUploadBytes = 8 * 1024 * 1024;

  /// [onProgress]：0~1，表示压缩处理进度。
  static Future<PreparedPhotoUpload> prepare({
    required List<int> sourceBytes,
    required String filename,
    String? mimeType,
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(0.05);
    final Uint8List raw = sourceBytes is Uint8List
        ? sourceBytes
        : Uint8List.fromList(sourceBytes);

    // 小图且格式安全：直接上传。
    final String lower = filename.toLowerCase();
    final bool likelyJpeg =
        (mimeType?.contains('jpeg') ?? false) ||
        (mimeType?.contains('jpg') ?? false) ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg');
    if (raw.lengthInBytes <= maxUploadBytes &&
        likelyJpeg &&
        raw.lengthInBytes < 1.5 * 1024 * 1024) {
      onProgress?.call(1);
      return PreparedPhotoUpload(
        bytes: raw,
        filename: filename,
        mimeType: mimeType ?? 'image/jpeg',
        originalBytes: raw.lengthInBytes,
        compressed: false,
        width: 0,
        height: 0,
      );
    }

    onProgress?.call(0.15);
    final img.Image? decoded = img.decodeImage(raw);
    if (decoded == null) {
      if (raw.lengthInBytes > maxUploadBytes) {
        throw const PhotoPrepareException(
          '图片过大且无法压缩，请选择 10MB 以内的照片重试',
        );
      }
      onProgress?.call(1);
      return PreparedPhotoUpload(
        bytes: raw,
        filename: filename,
        mimeType: mimeType ?? 'image/jpeg',
        originalBytes: raw.lengthInBytes,
        compressed: false,
        width: 0,
        height: 0,
      );
    }

    onProgress?.call(0.35);
    img.Image image = decoded;
    final int longest = math.max(image.width, image.height);
    if (longest > maxSide) {
      final double scale = maxSide / longest;
      image = img.copyResize(
        image,
        width: math.max(1, (image.width * scale).round()),
        height: math.max(1, (image.height * scale).round()),
        interpolation: img.Interpolation.linear,
      );
    }

    onProgress?.call(0.55);
    int quality = 88;
    Uint8List out = Uint8List.fromList(img.encodeJpg(image, quality: quality));
    // 逐步降低质量，直到低于上传上限（“切片式”压缩处理大图）。
    while (out.lengthInBytes > maxUploadBytes && quality > 45) {
      quality -= 8;
      onProgress?.call(0.55 + (88 - quality) / 88 * 0.35);
      out = Uint8List.fromList(img.encodeJpg(image, quality: quality));
    }

    if (out.lengthInBytes > maxUploadBytes) {
      throw const PhotoPrepareException(
        '压缩后仍超过上传限制，请裁剪或换一张较小的照片',
      );
    }

    onProgress?.call(1);
    final String outName = _jpegFilename(filename);
    return PreparedPhotoUpload(
      bytes: out,
      filename: outName,
      mimeType: 'image/jpeg',
      originalBytes: raw.lengthInBytes,
      compressed: out.lengthInBytes < raw.lengthInBytes || longest > maxSide,
      width: image.width,
      height: image.height,
    );
  }

  static String _jpegFilename(String filename) {
    final String base = filename.trim().isEmpty ? 'photo' : filename.trim();
    final int dot = base.lastIndexOf('.');
    final String stem = dot > 0 ? base.substring(0, dot) : base;
    return '$stem.jpg';
  }
}

class PhotoPrepareException implements Exception {
  const PhotoPrepareException(this.message);

  final String message;

  @override
  String toString() => message;
}
