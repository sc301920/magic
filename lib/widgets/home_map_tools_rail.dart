import 'package:flutter/material.dart';

/// 地图右侧收纳：路线 / 缩放 / 复位。
class HomeMapToolsRail extends StatelessWidget {
  const HomeMapToolsRail({
    super.key,
    required this.showRoute,
    required this.zoom,
    required this.onToggleRoute,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onResetView,
  });

  final bool showRoute;
  final double zoom;
  final VoidCallback onToggleRoute;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onResetView;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xF5FFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD6E4F3)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            onPressed: onToggleRoute,
            tooltip: showRoute ? '隐藏路线' : '显示路线',
            icon: Icon(
              showRoute ? Icons.route_rounded : Icons.route_outlined,
              color: showRoute
                  ? const Color(0xFF8B6914)
                  : const Color(0xFF355470),
            ),
          ),
          const _RailDivider(),
          IconButton(
            onPressed: onZoomIn,
            tooltip: '放大',
            icon: const Icon(Icons.add_rounded, color: Color(0xFF355470)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              zoom.toStringAsFixed(1),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Color(0xFF6C737A),
              ),
            ),
          ),
          IconButton(
            onPressed: onZoomOut,
            tooltip: '缩小',
            icon: const Icon(Icons.remove_rounded, color: Color(0xFF355470)),
          ),
          const _RailDivider(),
          IconButton(
            onPressed: onResetView,
            tooltip: '回到全国',
            icon: const Icon(Icons.home_rounded, color: Color(0xFF355470)),
          ),
        ],
      ),
    );
  }
}

class _RailDivider extends StatelessWidget {
  const _RailDivider();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 28,
      child: Divider(height: 1, thickness: 1),
    );
  }
}
