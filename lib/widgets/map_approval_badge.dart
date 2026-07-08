import 'package:flutter/material.dart';

import '../config/map_config.dart';

/// 地图右下角审图号展示。
class MapApprovalBadge extends StatelessWidget {
  const MapApprovalBadge({super.key, this.bottom = 8, this.right = 8});

  final double bottom;
  final double right;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: right,
      bottom: bottom,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.82),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            MapConfig.approvalNumber,
            style: TextStyle(
              fontSize: 9,
              color: Colors.black.withOpacity(0.65),
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}
