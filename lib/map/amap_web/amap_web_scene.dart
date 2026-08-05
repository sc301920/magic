import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../city_fill.dart';
import '../china_geo.dart';
import '../travel_map_overlays.dart';

/// WebView 场景：清晰底图 + 已点亮城市多边形 + 旅行路线。
class AmapWebLightSceneBuilder {
  const AmapWebLightSceneBuilder({
    required this.routeSegments,
    required this.showRoute,
    required this.litAdcodes,
    this.litPolygons = const <ChinaGeoRegion>[],
  });

  final List<List<LatLng>> routeSegments;
  final bool showRoute;
  final Set<String> litAdcodes;
  final List<ChinaGeoRegion> litPolygons;

  AmapWebScene build() {
    final List<String> adcodes = litAdcodes.toList()..sort();
    final List<Map<String, dynamic>> polylines = <Map<String, dynamic>>[];
    if (showRoute) {
      for (final List<LatLng> routePoints in routeSegments) {
        if (routePoints.length < 2) {
          continue;
        }
        final List<List<double>> path = routePoints
            .map((LatLng p) => <double>[p.longitude, p.latitude])
            .toList(growable: false);
        polylines.add(<String, dynamic>{
          'path': path,
          'strokeColor': TravelRouteStyle.hexLine,
          'strokeWeight': TravelRouteStyle.glowWidth,
          'strokeOpacity': TravelRouteStyle.webGlowOpacity,
          'zIndex': 110,
        });
        polylines.add(<String, dynamic>{
          'path': path,
          'strokeColor': TravelRouteStyle.hexLine,
          'strokeWeight': TravelRouteStyle.lineWidth,
          'strokeOpacity': TravelRouteStyle.webLineOpacity,
          'showDir': false,
          'zIndex': 120,
        });
      }
    }

    final List<Map<String, dynamic>> polygons = litPolygons
        .where((ChinaGeoRegion r) => r.points.length >= 3)
        .map(
          (ChinaGeoRegion region) => <String, dynamic>{
            'path': region.points
                .map((LatLng p) => <double>[p.longitude, p.latitude])
                .toList(growable: false),
            'fillColor': kLitCityFillColor,
            'fillOpacity': kLitCityFillOpacity,
            'strokeColor': kLitCityStrokeColor,
            'strokeWeight': kLitCityStrokeWeight,
            'adcode': region.adcode,
          },
        )
        .toList(growable: false);

    return AmapWebScene(
      payload: <String, dynamic>{
        'litAdcodes': adcodes,
        'polygons': polygons,
        'markers': const <Map<String, dynamic>>[],
        'polylines': polylines,
      },
      markerTapHandlers: const <String, VoidCallback>{},
    );
  }
}

/// 高德 JS API 场景数据（Dart → WebView）。
class AmapWebScene {
  const AmapWebScene({
    required this.payload,
    required this.markerTapHandlers,
  });

  final Map<String, dynamic> payload;
  final Map<String, VoidCallback> markerTapHandlers;

  String get signature => payload.toString();
}
