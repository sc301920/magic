import 'package:flutter/material.dart';

import 'app_dialogs.dart';

/// 地图首次加载过渡：轻量 PNG + 主题色加载点（不解析 china.geojson，避免真机 OOM 闪退）。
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
  late final AnimationController _dots;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final double cardW = (size.width * 0.88).clamp(300.0, 480.0);
    final double mapH = cardW * 0.72;

    return ColoredBox(
      color: widget.backgroundColor,
      child: SafeArea(
        child: Center(
          child: SizedBox(
            width: cardW,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  height: mapH,
                  width: double.infinity,
                  child: Image.asset(
                    'assets/map_loading_china.png',
                    fit: BoxFit.contain,
                    errorBuilder: (BuildContext context, Object error,
                        StackTrace? stackTrace) {
                      return Icon(
                        Icons.map_outlined,
                        size: 72,
                        color: AppTheme.accent.withOpacity(0.35),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                AnimatedBuilder(
                  animation: _dots,
                  builder: (BuildContext context, Widget? child) {
                    return _LoadingDots(
                      activeIndex: (_dots.value * 3).floor() % 3,
                    );
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  '地图加载中...',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.subtitle.withOpacity(0.92),
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingDots extends StatelessWidget {
  const _LoadingDots({required this.activeIndex});

  final int activeIndex;

  static const Color _idle = Color(0xFFD5DADF);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List<Widget>.generate(3, (int index) {
        final bool active = index == activeIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: EdgeInsets.only(left: index == 0 ? 0 : 8),
          width: active ? 9 : 7,
          height: active ? 9 : 7,
          decoration: BoxDecoration(
            color: active ? AppTheme.accent : _idle,
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }
}
