import 'package:flutter/material.dart';

/// 首页首次加载骨架：对齐顶栏 / 右侧工具 / 底部摘要卡与导航。
class HomeLoadingSkeleton extends StatefulWidget {
  const HomeLoadingSkeleton({super.key});

  @override
  State<HomeLoadingSkeleton> createState() => _HomeLoadingSkeletonState();
}

class _HomeLoadingSkeletonState extends State<HomeLoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.paddingOf(context).top;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;

    return AnimatedBuilder(
      animation: _shimmer,
      builder: (BuildContext context, Widget? child) {
        return _ShimmerScope(
          t: _shimmer.value,
          child: child!,
        );
      },
      child: ColoredBox(
        color: const Color(0xFFB2CEFE),
        child: Stack(
          children: <Widget>[
            // 地图区占位：柔和色块模拟中国轮廓感
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  28,
                  topInset + 100,
                  28,
                  220 + bottomInset,
                ),
                child: const _MapPlaceholder(),
              ),
            ),
            // 顶栏
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(20),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Color(0xFFEEF6FC),
                      Colors.white,
                    ],
                    stops: <double>[0.0, 0.55],
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Color(0x0F000000),
                      blurRadius: 16,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                padding: EdgeInsets.fromLTRB(16, topInset + 14, 14, 14),
                child: const Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _Bone(width: 72, height: 18, radius: 6),
                          SizedBox(height: 10),
                          _Bone(width: 128, height: 12, radius: 5),
                        ],
                      ),
                    ),
                    _Bone(width: 48, height: 48, radius: 24),
                  ],
                ),
              ),
            ),
            // 右侧工具栏
            Positioned(
              right: 16,
              top: 0,
              bottom: 0,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const <Widget>[
                    _Bone(width: 44, height: 44, radius: 22),
                    SizedBox(height: 12),
                    _Bone(width: 44, height: 44, radius: 22),
                    SizedBox(height: 12),
                    _Bone(width: 44, height: 44, radius: 22),
                  ],
                ),
              ),
            ),
            // 底部码头
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 24,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Column(
                        children: <Widget>[
                          Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: 18,
                              horizontal: 12,
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(child: _StatBone()),
                                Expanded(child: _StatBone()),
                                Expanded(child: _StatBone()),
                              ],
                            ),
                          ),
                          Divider(height: 1, color: Color(0xFFE8EAED)),
                          Padding(
                            padding: EdgeInsets.fromLTRB(16, 14, 16, 16),
                            child: Row(
                              children: <Widget>[
                                _Bone(width: 52, height: 52, radius: 12),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      _Bone(
                                        width: 96,
                                        height: 14,
                                        radius: 5,
                                      ),
                                      SizedBox(height: 8),
                                      _Bone(
                                        width: 140,
                                        height: 11,
                                        radius: 5,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 64 + bottomInset,
                    padding: EdgeInsets.only(bottom: bottomInset),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Color(0x1A000000),
                          blurRadius: 12,
                          offset: Offset(0, -4),
                        ),
                      ],
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 40),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          _Bone(width: 40, height: 40, radius: 12),
                          _Bone(width: 56, height: 56, radius: 28),
                          _Bone(width: 40, height: 40, radius: 12),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShimmerScope extends InheritedWidget {
  const _ShimmerScope({
    required this.t,
    required super.child,
  });

  final double t;

  static double of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_ShimmerScope>()!.t;
  }

  @override
  bool updateShouldNotify(_ShimmerScope oldWidget) => t != oldWidget.t;
}

class _Bone extends StatelessWidget {
  const _Bone({
    required this.width,
    required this.height,
    required this.radius,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final double t = _ShimmerScope.of(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment(-1.2 + 2.4 * t, 0),
          end: Alignment(-0.2 + 2.4 * t, 0),
          colors: const <Color>[
            Color(0xFFE4EAF2),
            Color(0xFFF5F8FC),
            Color(0xFFE4EAF2),
          ],
          stops: const <double>[0.25, 0.5, 0.75],
        ),
      ),
    );
  }
}

class _StatBone extends StatelessWidget {
  const _StatBone();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: <Widget>[
        _Bone(width: 36, height: 22, radius: 6),
        SizedBox(height: 8),
        _Bone(width: 52, height: 10, radius: 4),
      ],
    );
  }
}

class _MapPlaceholder extends StatelessWidget {
  const _MapPlaceholder();

  @override
  Widget build(BuildContext context) {
    final double t = _ShimmerScope.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment(-1 + 2 * t, -0.4),
          end: Alignment(0 + 2 * t, 0.6),
          colors: const <Color>[
            Color(0x99A8C8F0),
            Color(0xBBD6E7FA),
            Color(0x9990B6E4),
          ],
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x1A1B3A5C),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: const Center(
        child: _Bone(width: 120, height: 14, radius: 7),
      ),
    );
  }
}
