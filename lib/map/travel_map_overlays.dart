import 'package:amap_map/amap_map.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../widgets/app_dialogs.dart';
import 'city_fill.dart';
import 'china_geo.dart';
import 'geo_coord.dart';

/// 首页旅行路线配色：细线、低对比，不抢城市标注。
class TravelRouteStyle {
  TravelRouteStyle._();

  static Color get line => AppTheme.accent.withValues(alpha: 0.78);
  static Color get glow => AppTheme.accent.withValues(alpha: 0.14);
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

/// 旅行路线 + 按 adcode 点亮城市多边形。
class TravelMapRouteOverlayBuilder {
  const TravelMapRouteOverlayBuilder({
    required this.routeSegments,
    required this.showRoute,
    this.litPolygons = const <ChinaGeoRegion>[],
  });

  final List<List<LatLng>> routeSegments;
  final bool showRoute;
  final List<ChinaGeoRegion> litPolygons;

  TravelMapOverlayBundle build() {
    final Set<Polyline> polylines = <Polyline>{};
    if (showRoute) {
      for (final List<LatLng> routePoints in routeSegments) {
        if (routePoints.length < 2) {
          continue;
        }
        polylines.add(
          Polyline(
            points: GeoCoord.toAmapList(routePoints),
            width: TravelRouteStyle.glowWidth,
            color: TravelRouteStyle.glow,
          ),
        );
        polylines.add(
          Polyline(
            points: GeoCoord.toAmapList(routePoints),
            width: TravelRouteStyle.lineWidth,
            color: TravelRouteStyle.line,
          ),
        );
      }
    }

    final Set<Polygon> polygons = <Polygon>{};
    for (final ChinaGeoRegion region in litPolygons) {
      if (region.points.length < 3) {
        continue;
      }
      polygons.add(
        Polygon(
          points: GeoCoord.toAmapList(region.points),
          fillColor: Color.fromRGBO(
            255,
            152,
            0,
            kLitCityFillOpacity,
          ),
          strokeColor: const Color(0x00EF6C00),
          strokeWidth: kLitCityStrokeWeight,
        ),
      );
    }

    return TravelMapOverlayBundle(
      markers: const <Marker>{},
      polylines: polylines,
      polygons: polygons,
      markerTapHandlers: const <String, VoidCallback>{},
    );
  }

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
    // 起点稍向前推一点，避免零长度折线在高德里不渲染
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

/// 高德地图覆盖物集合。
class TravelMapOverlayBundle {
  const TravelMapOverlayBundle({
    required this.markers,
    required this.polylines,
    required this.polygons,
    required this.markerTapHandlers,
  });

  static const TravelMapOverlayBundle empty = TravelMapOverlayBundle(
    markers: <Marker>{},
    polylines: <Polyline>{},
    polygons: <Polygon>{},
    markerTapHandlers: <String, VoidCallback>{},
  );

  final Set<Marker> markers;
  final Set<Polyline> polylines;
  final Set<Polygon> polygons;
  final Map<String, VoidCallback> markerTapHandlers;
}
