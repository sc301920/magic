import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../widgets/app_dialogs.dart';

/// 首页旅行路线配色：细线、低对比，不抢城市标注。
class TravelRouteStyle {
  TravelRouteStyle._();

  static Color get line => AppTheme.accent.withOpacity(0.78);
  static Color get glow => AppTheme.accent.withOpacity(0.14);
  static const double lineWidth = 2.4;
  static const double glowWidth = 4.6;
  static String get hexLine {
    final Color color = AppTheme.accent;
    return '#${color.red.toRadixString(16).padLeft(2, '0')}'
        '${color.green.toRadixString(16).padLeft(2, '0')}'
        '${color.blue.toRadixString(16).padLeft(2, '0')}'.toUpperCase();
  }
  static const double webLineOpacity = 0.78;
  static const double webGlowOpacity = 0.14;
}

/// 路线动画：按进度裁剪可见折线点。
class TravelMapRouteOverlayBuilder {
  const TravelMapRouteOverlayBuilder();

  static List<List<LatLng>> visibleRouteSegments(
    List<List<LatLng>> segments,
    double animationValue,
  ) {
    final double t = animationValue.clamp(0.0, 1.0);
    if (t >= 1) {
      return segments;
    }
    return segments
        .map((List<LatLng> s) => visibleRoutePoints(s, t))
        .where((List<LatLng> s) => s.length >= 2)
        .toList(growable: false);
  }

  static List<LatLng> visibleRoutePoints(
    List<LatLng> points,
    double animationValue,
  ) {
    if (points.length < 2) {
      return points;
    }
    final double t = animationValue.clamp(0.0, 1.0);
    if (t >= 1) {
      return points;
    }
    // 起点稍向前推一点，避免零长度折线不渲染
    final double progress = t <= 0 ? 0.04 : t;
    final double exact = (points.length - 1) * progress;
    final int index = exact.floor().clamp(0, points.length - 2);
    final double frac = (exact - index).clamp(0.0, 1.0);
    final List<LatLng> visible = points.take(index + 1).toList();
    final LatLng a = points[index];
    final LatLng b = points[index + 1];
    visible.add(
      LatLng(
        a.latitude + (b.latitude - a.latitude) * frac,
        a.longitude + (b.longitude - a.longitude) * frac,
      ),
    );
    return visible;
  }
}
