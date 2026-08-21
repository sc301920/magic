import 'package:flutter/material.dart';

import 'app_dialogs.dart';

/// 地图首次加载过渡：插画中国地图（含加载点与文案）。
class MapLoadingTransition extends StatefulWidget {
  const MapLoadingTransition({
    super.key,
    this.backgroundColor = Colors.white,
  });

  final Color backgroundColor;

  @override
  State<MapLoadingTransition> createState() => _MapLoadingTransitionState();
}

class _MapLoadingTransitionState extends State<MapLoadingTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final double artW = (size.width * 0.82).clamp(260.0, 420.0);

    return ColoredBox(
      color: widget.backgroundColor,
      child: SafeArea(
        child: Center(
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (BuildContext context, Widget? child) {
              final double t = _pulse.value;
              final double scale = 0.985 + t * 0.03;
              final double dy = (0.5 - t) * 6;
              return Transform.translate(
                offset: Offset(0, dy),
                child: Transform.scale(scale: scale, child: child),
              );
            },
            child: Image.asset(
              'assets/map_loading_china.png',
              width: artW,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, __, ___) => Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.map_outlined,
                    size: 88,
                    color: AppTheme.accent.withValues(alpha: 0.8),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    '地图加载中...',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF5A6570),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
