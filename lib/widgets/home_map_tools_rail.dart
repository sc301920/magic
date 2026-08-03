import 'package:flutter/material.dart';

/// 地图右侧工具：复位 / 路线 / 定位。
class HomeMapToolsRail extends StatelessWidget {
  const HomeMapToolsRail({
    super.key,
    required this.showRoute,
    required this.onToggleRoute,
    required this.onResetView,
    required this.onFocusMyLocation,
    this.onSimulateLightAtMapCenter,
  });

  final bool showRoute;
  final VoidCallback onToggleRoute;
  final VoidCallback onResetView;
  final VoidCallback onFocusMyLocation;

  /// Windows 等无定位时：长按定位按钮，用当前地图中心模拟点亮。
  final VoidCallback? onSimulateLightAtMapCenter;

  static const Color _iconColor = Color(0xFF355470);
  static const Color _routeActiveColor = Color(0xFF21638D);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _MapToolCircleButton(
          tooltip: '回到全国',
          icon: Icons.map_outlined,
          onPressed: onResetView,
        ),
        const SizedBox(height: 12),
        _MapToolCircleButton(
          tooltip: showRoute ? '隐藏路线' : '显示路线',
          icon: showRoute ? Icons.route_rounded : Icons.route_outlined,
          iconColor: showRoute ? _routeActiveColor : _iconColor,
          onPressed: onToggleRoute,
        ),
        const SizedBox(height: 12),
        _MapToolCircleButton(
          tooltip: onSimulateLightAtMapCenter == null
              ? '定位到我的位置'
              : '定位到我的位置（长按：模拟点亮当前地图中心城市）',
          icon: Icons.my_location_rounded,
          onPressed: onFocusMyLocation,
          onLongPress: onSimulateLightAtMapCenter,
        ),
      ],
    );
  }
}

class _MapToolCircleButton extends StatelessWidget {
  const _MapToolCircleButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.onLongPress,
    this.iconColor = HomeMapToolsRail._iconColor,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final VoidCallback? onLongPress;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        elevation: 2,
        shadowColor: const Color(0x1A000000),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onPressed,
          onLongPress: onLongPress,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 22, color: iconColor),
          ),
        ),
      ),
    );
  }
}
