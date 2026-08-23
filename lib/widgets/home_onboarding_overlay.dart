import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_dialogs.dart';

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

  /// 按新用户真实路径带一遍：先点亮，再打卡，再搜索，最后认识总览和底栏。
  static const List<_GuideStep> _steps = <_GuideStep>[
    _GuideStep(
      title: '先点亮一座去过的城市',
      body: '在地图上点你去过的地方，就能记下足迹、照片和随感。这是打开自游记后最值得做的第一步。',
      hint: '动手：点地图上任意一座城市',
      anchor: _GuideAnchor.mapCenter,
      icon: Icons.touch_app_outlined,
    ),
    _GuideStep(
      title: '一次记下整段旅程',
      body: '一次去了好几座城？点底部中间的「打卡」，用语音或文字说说行程，小游会帮你点亮城市并补上游记。',
      hint: '适合：周末出游、一次走多个地方',
      anchor: _GuideAnchor.addButton,
      icon: Icons.add_circle_outline,
    ),
    _GuideStep(
      title: '找不到就搜',
      body: '小岛、县城或地图上不好点的位置，用顶部搜索框输入城市或地点，地图会立刻定位过去。',
      hint: '例如：平潭、涠洲岛、杭州',
      anchor: _GuideAnchor.searchHeader,
      icon: Icons.search_rounded,
    ),
    _GuideStep(
      title: '看看你走了多远',
      body: '底部卡片会汇总已点亮的城市、照片和出行天数。想去下一站，点「AI 推荐下一站」。',
      hint: '想专心看地图时，可用右侧按钮打开专注模式',
      anchor: _GuideAnchor.overviewCard,
      icon: Icons.auto_awesome,
    ),
    _GuideStep(
      title: '足迹、心愿、我的',
      body: '「足迹」回看时间线和成就；「心愿」收藏想去的城市；「我的」里可以登录、再看本指引和设置。',
      hint: '准备好了就去点亮第一座城市吧',
      anchor: _GuideAnchor.bottomNav,
      icon: Icons.explore_outlined,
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
    // 与 _HomeBottomNavBar 尺寸大致对齐。
    const double barHeight = 64;
    const double fabRise = 30;
    final double navStackH = barHeight + padding.bottom + fabRise;

    switch (anchor) {
      case _GuideAnchor.center:
        return Rect.fromCenter(
          center: Offset(size.width / 2, size.height * 0.42),
          width: math.min(size.width * 0.72, 320),
          height: 160,
        );
      case _GuideAnchor.mapCenter:
        return Rect.fromCenter(
          center: Offset(size.width / 2, size.height * 0.36),
          width: size.width * 0.55,
          height: size.height * 0.26,
        );
      case _GuideAnchor.searchHeader:
        return Rect.fromLTWH(
          12,
          padding.top + 6,
          size.width - 24,
          112,
        );
      case _GuideAnchor.addButton:
        final double bottom = padding.bottom + 52;
        return Rect.fromCenter(
          center: Offset(size.width / 2, size.height - bottom - 8),
          width: 88,
          height: 88,
        );
      case _GuideAnchor.overviewCard:
        const double cardH = 148;
        return Rect.fromLTWH(
          14,
          size.height - navStackH - cardH - 10,
          size.width - 28,
          cardH,
        );
      case _GuideAnchor.bottomNav:
        final double h = barHeight + padding.bottom;
        return Rect.fromLTWH(
          12,
          size.height - h - 6,
          size.width - 24,
          h + 4,
        );
      case _GuideAnchor.toolsRail:
        // 复位 / 专注 / 路线 / 定位
        return Rect.fromLTWH(
          size.width - 16 - 54,
          size.height * 0.42 - 118,
          54,
          236,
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
      case _GuideAnchor.searchHeader:
        return Rect.fromLTRB(
          side,
          hole.bottom + 16,
          size.width - side,
          size.height - safe.bottom - 16,
        );
      case _GuideAnchor.addButton:
      case _GuideAnchor.bottomNav:
      case _GuideAnchor.overviewCard:
        return Rect.fromLTRB(
          side,
          safe.top + 20,
          size.width - side,
          hole.top - 16,
        );
      case _GuideAnchor.toolsRail:
        final double right = hole.left - 14;
        final double left = math.max(side, right - maxCardW);
        final double top = (hole.center.dy - 150).clamp(
          safe.top + 12,
          size.height - 320,
        );
        return Rect.fromLTRB(left, top, right, size.height - safe.bottom - 12);
    }
  }

  Alignment _cardAlign(_GuideAnchor anchor) {
    switch (anchor) {
      case _GuideAnchor.toolsRail:
        return Alignment.centerLeft;
      case _GuideAnchor.searchHeader:
        return Alignment.topCenter;
      case _GuideAnchor.addButton:
      case _GuideAnchor.bottomNav:
      case _GuideAnchor.overviewCard:
        return Alignment.topCenter;
      case _GuideAnchor.center:
      case _GuideAnchor.mapCenter:
        return Alignment.topCenter;
    }
  }

  double _holeRadius(_GuideAnchor anchor) {
    switch (anchor) {
      case _GuideAnchor.addButton:
        return 40;
      case _GuideAnchor.searchHeader:
      case _GuideAnchor.overviewCard:
        return 20;
      default:
        return 18;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final _GuideStep step = _steps[_step];
    final Rect hole = _spotlightRect(size, padding, step.anchor);
    final Rect cardSlot = _cardSlot(size, padding, hole, step.anchor);
    final double radius = _holeRadius(step.anchor);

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
                  holeRadius: radius,
                  dimOpacity: 0.62,
                ),
                size: size,
              ),
              Positioned.fromRect(
                rect: hole.inflate(6),
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius),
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
  searchHeader,
  addButton,
  overviewCard,
  bottomNav,
  toolsRail,
}

class _GuideStep {
  const _GuideStep({
    required this.title,
    required this.body,
    required this.anchor,
    required this.icon,
    this.hint,
  });

  final String title;
  final String body;
  final String? hint;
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
                  '带你走一遍  ${stepIndex + 1}/$stepCount',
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
          if (step.hint != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F1D8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.tips_and_updates_outlined,
                    size: 16,
                    color: AppTheme.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      step.hint!,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF5C4E22),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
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
                  style: TextButton.styleFrom(foregroundColor: AppTheme.accent),
                  child: const Text('上一步'),
                ),
              const Spacer(),
              FilledButton(
                onPressed: onNext,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 12,
                  ),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  isLast
                      ? '去点亮第一座城市'
                      : (stepIndex == 0 ? '好，带我看看' : '下一步'),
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
