import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 宝丽来风格占位相纸（白边、底留白、轻旋转、阴影）。
class PolaroidPhotoCard extends StatelessWidget {
  const PolaroidPhotoCard({
    required this.color,
    this.imageUrl,
    this.imageHeaders,
    this.iconSize = 28,
    this.rotationSeed,
  });

  final Color color;
  final String? imageUrl;
  final Map<String, String>? imageHeaders;
  final double iconSize;
  final int? rotationSeed;

  @override
  Widget build(BuildContext context) {
    final int hash = rotationSeed ?? color.value;
    final double rotateDeg = ((hash % 9) - 4) * 0.8;
    return Transform.rotate(
      angle: rotateDeg * math.pi / 180,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFFCFCFA),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFE8E6DE), width: 1),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
        child: Column(
          children: <Widget>[
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: imageUrl != null && imageUrl!.isNotEmpty
                    ? Image.network(
                        imageUrl!,
                        headers: imageHeaders,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        errorBuilder: (_, __, ___) => _placeholder(),
                      )
                    : _placeholder(),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() {
    return ColoredBox(
      color: color,
      child: Center(
        child: Icon(
          Icons.image_outlined,
          color: const Color(0xD9FFFFFF),
          size: iconSize,
        ),
      ),
    );
  }
}
