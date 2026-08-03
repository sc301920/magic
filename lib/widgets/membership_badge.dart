import 'package:flutter/material.dart';

import '../models/subscription_plan.dart';

/// Pro / Max 会员标识：仿 VIP 金箔金属字效果。
class MembershipBadge extends StatelessWidget {
  const MembershipBadge({
    super.key,
    required this.tier,
    this.size = MembershipBadgeSize.medium,
    this.showChip = true,
  });

  final SubscriptionTier tier;
  final MembershipBadgeSize size;
  final bool showChip;

  static bool shouldShow(SubscriptionTier tier) =>
      tier == SubscriptionTier.pro || tier == SubscriptionTier.max;

  String get _label {
    switch (tier) {
      case SubscriptionTier.pro:
        return 'PRO';
      case SubscriptionTier.max:
        return 'MAX';
      case SubscriptionTier.free:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!shouldShow(tier)) {
      return const SizedBox.shrink();
    }

    final _BadgeMetrics metrics = _BadgeMetrics.forSize(size);
    final Widget label = ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (Rect bounds) {
        return const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFFFFF6DE),
            Color(0xFFE8C872),
            Color(0xFFC9A227),
            Color(0xFFF3E2A8),
            Color(0xFFB8860B),
            Color(0xFFEAD9A0),
          ],
          stops: <double>[0.0, 0.22, 0.45, 0.58, 0.78, 1.0],
        ).createShader(bounds);
      },
      child: Text(
        _label,
        style: TextStyle(
          fontSize: metrics.fontSize,
          fontWeight: FontWeight.w800,
          height: 1,
          letterSpacing: metrics.letterSpacing,
          fontFamily: 'serif',
          fontFamilyFallback: const <String>[
            'Times New Roman',
            'Georgia',
            'Noto Serif',
            'Songti SC',
          ],
          shadows: const <Shadow>[
            Shadow(
              color: Color(0x66A67C00),
              blurRadius: 1.2,
              offset: Offset(0, 0.6),
            ),
          ],
        ),
      ),
    );

    if (!showChip) {
      return label;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: metrics.horizontalPadding,
        vertical: metrics.verticalPadding,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFFFFFBF0),
            Color(0xFFF7E8C3),
          ],
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: const Color(0xFFE0C06A),
          width: metrics.borderWidth,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x33C9A227),
            blurRadius: 5,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: label,
    );
  }
}

enum MembershipBadgeSize {
  small,
  medium,
  large,
}

class _BadgeMetrics {
  const _BadgeMetrics({
    required this.fontSize,
    required this.letterSpacing,
    required this.horizontalPadding,
    required this.verticalPadding,
    required this.borderWidth,
  });

  final double fontSize;
  final double letterSpacing;
  final double horizontalPadding;
  final double verticalPadding;
  final double borderWidth;

  factory _BadgeMetrics.forSize(MembershipBadgeSize size) {
    switch (size) {
      case MembershipBadgeSize.small:
        return const _BadgeMetrics(
          fontSize: 8.5,
          letterSpacing: 0.6,
          horizontalPadding: 5,
          verticalPadding: 2,
          borderWidth: 1,
        );
      case MembershipBadgeSize.medium:
        return const _BadgeMetrics(
          fontSize: 11,
          letterSpacing: 0.8,
          horizontalPadding: 7,
          verticalPadding: 3,
          borderWidth: 1.2,
        );
      case MembershipBadgeSize.large:
        return const _BadgeMetrics(
          fontSize: 14,
          letterSpacing: 1.0,
          horizontalPadding: 9,
          verticalPadding: 4,
          borderWidth: 1.4,
        );
    }
  }
}
