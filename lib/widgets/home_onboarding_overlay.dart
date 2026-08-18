import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 主页分步操作指引（聚光灯高亮关键区域）。
class HomeOnboardingOverlay extends StatefulWidget {
  const HomeOnboardingOverlay({super.key, required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  State<HomeOnboardingOverlay> createState() => _HomeOnboardingOverlayState();
}

class _HomeOnboardingOverlayState extends State<HomeOnboardingOverlay>
    with SingleTickerProviderStateMixin {
  static const Color _navy = Color(0xFF111111);
  static const Color _blue = Color(0xFF111111);

  int _step = 0;
  late final AnimationController _pulse;

  static const List<_GuideStep> _steps = <_GuideStep>[
    _GuideStep(
      title: '欢迎来到自游记',
      body: '在这里点亮去过的城市，记录旅行足迹与照片。接下来带你快速认识主页。',
      anchor: _GuideAnchor.center,
      icon: Icons.travel_explore_rounded,
    ),
    _GuideStep(
      title: '点击地图点亮城市',
      body: '在地图上点选城市，即可添加游记、上传照片，把足迹留在中国地图上。',
      anchor: _GuideAnchor.mapCenter,
      icon: Icons.touch_app_outlined,
    ),
    _GuideStep(
      title: '搜索快速点亮',
      body: '底部中间的「+」可以搜索城市名，适合快速补录已经去过的地方。',
      anchor: _GuideAnchor.addButton,
      icon: Icons.add_circle_outline,
    ),
    _GuideStep(
      title: '足迹与想去',
      body: '底部左侧「足迹」查看年度统计；右侧「想去」收藏心仪目的地。',
      anchor: _GuideAnchor.bottomNav,
      icon: Icons.bookmark_outline,
    ),
    _GuideStep(
      title: '地图工具',
      body: '右侧可回到全国视图、开关旅行路线，或定位到你当前所在位置。',
      anchor: _GuideAnchor.toolsRail,
      icon: Icons.my_location_rounded,
    ),
    _GuideStep(
      title: '个人中心',
      body: '右上角头像进入「我的」：登录账号、同步云端足迹、管理订阅与资料。',
      anchor: _GuideAnchor.profile,
      icon: Icons.person_outline_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  bool get _isLast => _step >= _steps.length - 1;

  void _next() {
    if (_isLast) {
      widget.onDismiss();
      return;
    }
    setState(() => _step++);
  }

  void _back() {
    if (_step <= 0) {
      return;
    }
    setState(() => _step--);
  }

  Rect _spotlightRect(Size size, EdgeInsets padding, _GuideAnchor anchor) {
    switch (anchor) {
      case _GuideAnchor.center:
        return Rect.fromCenter(
          center: Offset(size.width / 2, size.height * 0.42),
          width: math.min(size.width * 0.72, 320),
          height: 160,
        );
      case _GuideAnchor.mapCenter:
        return Rect.fromCenter(
          center: Offset(size.width / 2, size.height * 0.38),
          width: size.width * 0.55,
          height: size.height * 0.28,
        );
      case _GuideAnchor.addButton:
        final double bottom = padding.bottom + 64;
        return Rect.fromCenter(
          center: Offset(size.width / 2, size.height - bottom - 10),
          width: 88,
          height: 88,
        );
      case _GuideAnchor.bottomNav:
        final double h = 72 + padding.bottom;
        return Rect.fromLTWH(
          20,
          size.height - h - 8,
          size.width - 40,
          h,
        );
      case _GuideAnchor.toolsRail:
        // 右侧工具栏：复位 / 路线 / 定位
        return Rect.fromLTWH(
          size.width - 16 - 52,
          size.height * 0.5 - 86,
          52,
          172,
        );
      case _GuideAnchor.profile:
        // 右上角头像（54 + 边距）
        return Rect.fromLTWH(
          size.width - 14 - 58,
          padding.top + 12,
          58,
          58,
        );
    }
  }

  /// 说明卡片在屏幕上的摆放区域（避开高亮目标）。
  Rect _cardSlot(Size size, EdgeInsets safe, Rect hole, _GuideAnchor anchor) {
    const double side = 20;
    const double maxCardW = 360;
    switch (anchor) {
      case _GuideAnchor.center:
      case _GuideAnchor.mapCenter:
        return Rect.fromLTRB(
          side,
          hole.bottom + 18,
          size.width - side,
          size.height - safe.bottom - 16,
        );
      case _GuideAnchor.addButton:
      case _GuideAnchor.bottomNav:
        return Rect.fromLTRB(
          side,
          safe.top + 20,
          size.width - side,
          hole.top - 16,
        );
      case _GuideAnchor.toolsRail:
        // 整块放在工具栏左侧空白区
        final double right = hole.left - 14;
        final double left = math.max(side, right - maxCardW);
        final double top = (hole.center.dy - 150).clamp(
          safe.top + 12,
          size.height - 320,
        );
        return Rect.fromLTRB(left, top, right, size.height - safe.bottom - 12);
      case _GuideAnchor.profile:
        return Rect.fromLTRB(
          side,
          hole.bottom + 14,
          size.width - side,
          size.height - safe.bottom - 16,
        );
    }
  }

  Alignment _cardAlign(_GuideAnchor anchor) {
    switch (anchor) {
      case _GuideAnchor.toolsRail:
        return Alignment.centerLeft;
      case _GuideAnchor.profile:
        return Alignment.topRight;
      case _GuideAnchor.addButton:
      case _GuideAnchor.bottomNav:
        return Alignment.topCenter;
      case _GuideAnchor.center:
      case _GuideAnchor.mapCenter:
        return Alignment.topCenter;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final _GuideStep step = _steps[_step];
    final Rect hole = _spotlightRect(size, padding, step.anchor);
    final Rect cardSlot = _cardSlot(size, padding, hole, step.anchor);

    return Material(
      color: Colors.transparent,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (BuildContext context, Widget? child) {
          final double pulse = 0.55 + _pulse.value * 0.45;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              CustomPaint(
                painter: _SpotlightPainter(
                  hole: hole.inflate(4 + _pulse.value * 6),
                  holeRadius: step.anchor == _GuideAnchor.profile ? 40 : 18,
                  dimOpacity: 0.62,
                ),
                size: size,
              ),
              Positioned.fromRect(
                rect: hole.inflate(6),
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        step.anchor == _GuideAnchor.profile ? 40 : 18,
                      ),
                      border: Border.all(
                        color: _blue.withOpacity(0.35 + pulse * 0.45),
                        width: 2.5,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: _blue.withOpacity(0.25 * pulse),
                          blurRadius: 18,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: cardSlot,
                child: Align(
                  alignment: _cardAlign(step.anchor),
                  child: _GuideCard(
                    stepIndex: _step,
                    stepCount: _steps.length,
                    step: step,
                    navy: _navy,
                    blue: _blue,
                    onSkip: widget.onDismiss,
                    onBack: _step > 0 ? _back : null,
                    onNext: _next,
                    isLast: _isLast,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

enum _GuideAnchor {
  center,
  mapCenter,
  addButton,
  bottomNav,
  toolsRail,
  profile,
}

class _GuideStep {
  const _GuideStep({
    required this.title,
    required this.body,
    required this.anchor,
    required this.icon,
  });

  final String title;
  final String body;
  final _GuideAnchor anchor;
  final IconData icon;
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({
    required this.stepIndex,
    required this.stepCount,
    required this.step,
    required this.navy,
    required this.blue,
    required this.onSkip,
    required this.onBack,
    required this.onNext,
    required this.isLast,
  });

  final int stepIndex;
  final int stepCount;
  final _GuideStep step;
  final Color navy;
  final Color blue;
  final VoidCallback onSkip;
  final VoidCallback? onBack;
  final VoidCallback onNext;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 28,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: blue.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(step.icon, color: blue, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '新手指引 ${stepIndex + 1}/$stepCount',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey.shade600,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('跳过'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            step.title,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: navy,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            step.body,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.55,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: List<Widget>.generate(stepCount, (int i) {
              final bool active = i == stepIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.only(right: 6),
                width: active ? 18 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: active ? blue : const Color(0xFFD5DEE8),
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              if (onBack != null)
                TextButton(
                  onPressed: onBack,
                  style: TextButton.styleFrom(foregroundColor: navy),
                  child: const Text('上一步'),
                ),
              const Spacer(),
              FilledButton(
                onPressed: onNext,
                style: FilledButton.styleFrom(
                  backgroundColor: navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 12,
                  ),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  isLast ? '开始探索' : '下一步',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter({
    required this.hole,
    required this.dimOpacity,
    this.holeRadius = 18,
  });

  final Rect hole;
  final double dimOpacity;
  final double holeRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final Path overlay = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(
        RRect.fromRectAndRadius(hole, Radius.circular(holeRadius)),
      )
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      overlay,
      Paint()..color = Colors.black.withOpacity(dimOpacity),
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.hole != hole ||
        oldDelegate.dimOpacity != dimOpacity ||
        oldDelegate.holeRadius != holeRadius;
  }
}
