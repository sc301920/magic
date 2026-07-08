import 'package:flutter/material.dart';

import '../data/city_icon_assets.dart';

/// 城市缩略图：有本地 icon 才显示，否则不占位。
class CityIconThumbnail extends StatelessWidget {
  const CityIconThumbnail({
    super.key,
    required this.cityName,
    this.size = 30,
    this.borderRadius = 7,
  });

  final String cityName;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final String? assetPath = cityIconAssetPathForName(cityName);
    if (assetPath == null) {
      return const SizedBox.shrink();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.asset(
        assetPath,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      ),
    );
  }
}
