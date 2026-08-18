import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_dialogs.dart';

/// AI 推荐页加载态：轻量雷达寻城动画。
class AiRecommendLoadingView extends StatefulWidget {
  const AiRecommendLoadingView({
    super.key,
    this.primary = AppTheme.primary,
    this.navy = AppTheme.primary,
    this.muted = const Color(0xFF8A94A0),
  });

  final Color primary;
  final Color navy;
  final Color muted;

  @override
  State<AiRecommendLoadingView> createState() => _AiRecommendLoadingViewState();
}

class _AiRecommendLoadingViewState extends State<AiRecommendLoadingView>
    with TickerProviderStateMixin {
  static const List<String> _hints = <String>[
    '正在回顾你的旅行足迹…',
    '匹配下一站的旅行气质…',
    'AI 助手正在为你挑选下一站…',
  ];

  late final AnimationController _spin;
  late final AnimationController _pulse;
  late final AnimationController _float;
  late final AnimationController _hint;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    )..repeat();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
    _float = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _hint = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 9000),
    )..repeat();
  }

  @override
  void dispose() {
    _spin.dispose();
    _pulse.dispose();
    _float.dispose();
    _hint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 168,
              height: 168,
              child: AnimatedBuilder(
                animation: Listenable.merge(
                  <Listenable>[_spin, _pulse, _float],
                ),
                builder: (BuildContext context, Widget? child) {
                  return CustomPaint(
                    painter: _AiRadarPainter(
                      spin: _spin.value,
                      pulse: _pulse.value,
                      float: _float.value,
                      primary: widget.primary,
                      navy: widget.navy,
                    ),
                    child: child,
                  );
                },
                child: Center(
                  child: AnimatedBuilder(
                    animation: _float,
                    builder: (BuildContext context, Widget? child) {
                      final double dy = -4 + _float.value * 8;
                      return Transform.translate(
                        offset: Offset(0, dy),
                        child: child,
                      );
                    },
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: widget.primary.withValues(alpha: 0.18),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.travel_explore_rounded,
                        color: widget.primary,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              '寻找下一站',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: widget.navy,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 10),
            AnimatedBuilder(
              animation: _hint,
              builder: (BuildContext context, Widget? child) {
                final int index =
                    (_hint.value * _hints.length).floor() % _hints.length;
                final double local =
                    (_hint.value * _hints.length) - index;
                // 中间段更清晰，两端淡入淡出
                final double opacity = local < 0.12
                    ? (local / 0.12)
                    : local > 0.88
                        ? (1 - local) / 0.12
                        : 1.0;
                return Opacity(
                  opacity: opacity.clamp(0.0, 1.0),
                  child: Text(
                    _hints[index],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: widget.muted,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            _ProgressDots(primary: widget.primary, animation: _spin),
          ],
        ),
      ),
    );
  }
}

class _ProgressDots extends StatelessWidget {
  const _ProgressDots({
    required this.primary,
    required this.animation,
  });

  final Color primary;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(3, (int i) {
            final double phase =
                (animation.value + i / 3.0) % 1.0;
            final double t = (math.sin(phase * math.pi * 2) + 1) / 2;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Container(
                width: 6 + t * 2,
                height: 6 + t * 2,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: primary.withValues(alpha: 0.35 + t * 0.55),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _AiRadarPainter extends CustomPainter {
  _AiRadarPainter({
    required this.spin,
    required this.pulse,
    required this.float,
    required this.primary,
    required this.navy,
  });

  final double spin;
  final double pulse;
  final double float;
  final Color primary;
  final Color navy;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final double r = size.shortestSide * 0.46;

    // 柔和底晕
    final Paint wash = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          primary.withValues(alpha: 0.10),
          primary.withValues(alpha: 0.02),
          Colors.transparent,
        ],
        stops: const <double>[0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: c, radius: r * 1.15));
    canvas.drawCircle(c, r * 1.15, wash);

    // 脉冲环
    for (int i = 0; i < 2; i++) {
      final double t = (pulse + i * 0.5) % 1.0;
      final double rr = r * (0.42 + t * 0.58);
      final double a = (1 - t) * 0.28;
      canvas.drawCircle(
        c,
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = primary.withValues(alpha: a),
      );
    }

    // 静态细环
    canvas.drawCircle(
      c,
      r * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = primary.withValues(alpha: 0.14),
    );

    // 外环旋转弧段
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(spin * math.pi * 2);
    canvas.translate(-c.dx, -c.dy);
    final Paint arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = primary.withValues(alpha: 0.55);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -0.35,
      0.95,
      false,
      arcPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      math.pi * 0.72,
      0.58,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = primary.withValues(alpha: 0.28),
    );
    canvas.restore();

    // 轨道上的「候选城市」小点
    for (int i = 0; i < 3; i++) {
      final double ang =
          spin * math.pi * 2 + i * (math.pi * 2 / 3) + float * 0.15;
      final double orbit = r * (0.78 + (i.isEven ? 0.04 : -0.02));
      final Offset p = Offset(
        c.dx + math.cos(ang) * orbit,
        c.dy + math.sin(ang) * orbit,
      );
      canvas.drawCircle(
        p,
        3.2,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        p,
        2.4,
        Paint()..color = i == 0 ? primary : navy.withValues(alpha: 0.75),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AiRadarPainter oldDelegate) {
    return oldDelegate.spin != spin ||
        oldDelegate.pulse != pulse ||
        oldDelegate.float != float ||
        oldDelegate.primary != primary ||
        oldDelegate.navy != navy;
  }
}
