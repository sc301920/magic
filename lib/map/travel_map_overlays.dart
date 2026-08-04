import 'package:amap_map/amap_map.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'city_fill.dart';
import 'china_geo.dart';
import 'geo_coord.dart';

/// 旅行路线 + 按 adcode 点亮城市多边形。
class TravelMapRouteOverlayBuilder {
  const TravelMapRouteOverlayBuilder({
    required this.routePoints,
    required this.showRoute,
    this.litPolygons = const <ChinaGeoRegion>[],
  });

  final List<LatLng> routePoints;
  final bool showRoute;
  final List<ChinaGeoRegion> litPolygons;

  TravelMapOverlayBundle build() {
    final Set<Polyline> polylines = <Polyline>{};
    if (showRoute && routePoints.length >= 2) {
      polylines.add(
        Polyline(
          points: GeoCoord.toAmapList(routePoints),
          width: 7,
          color: const Color(0x332196F3),
        ),
      );
      polylines.add(
        Polyline(
          points: GeoCoord.toAmapList(routePoints),
          width: 4,
          color: const Color(0xFF1E88E5),
        ),
      );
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
