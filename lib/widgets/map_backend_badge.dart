import 'package:flutter/material.dart';

import '../map/map_platform.dart';

/// 左下角展示当前地图后端，便于区分高德 / 开发 fallback。
class MapBackendBadge extends StatelessWidget {
  const MapBackendBadge({super.key, this.bottom = 72, this.left = 8});

  final double bottom;
  final double left;

  @override
  Widget build(BuildContext context) {
    final bool native = useNativeAmap;
    return Positioned(
      left: left,
      bottom: bottom,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: native
                ? const Color(0xD9E8F4FF)
                : Colors.white.withOpacity(0.88),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: native
                  ? const Color(0xFF1E88E5)
                  : const Color(0xFFB0BEC5),
            ),
          ),
          child: Text(
            mapBackendLabel,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: native
                  ? const Color(0xFF1565C0)
                  : const Color(0xFF546E7A),
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}
