import 'dart:math' as math;

import 'package:amap_map/amap_map.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../map/china_geo.dart';
import '../models/travel_city.dart';
import 'geo_coord.dart';

/// 高德地图覆盖物集合及 Marker 点击回调表。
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

typedef RegionPredicate = bool Function(ChinaGeoRegion region);

class TravelMapOverlayBuilder {
  const TravelMapOverlayBuilder({
    required this.visiblePolygons,
    required this.provinceCapitals,
    required this.cityRegions,
    required this.districtRegions,
    required this.specialMainCityAnchors,
    required this.specialMainCityNames,
    required this.specialRegionNameMarkers,
    required this.visitedCities,
    required this.routePoints,
    required this.showRoute,
    required this.showProvinceCapitals,
    required this.showCityNames,
    required this.showDistrictNames,
    required this.selectedCityAdcode,
    required this.currentZoom,
    required this.isSelectedRegion,
    required this.isFocusedProvinceRegion,
    required this.isVisitedRegion,
    required this.isSelectedCity,
    required this.isSpecialMunicipalityOrSar,
    required this.onProvinceCapitalTap,
    required this.onCityRegionTap,
    required this.onVisitedCityTap,
  });

  final List<ChinaGeoRegion> visiblePolygons;
  final List<ChinaGeoRegion> provinceCapitals;
  final List<ChinaGeoRegion> cityRegions;
  final List<ChinaGeoRegion> districtRegions;
  final Map<String, ChinaGeoRegion> specialMainCityAnchors;
  final Map<String, String> specialMainCityNames;
  final List<ChinaGeoRegion> specialRegionNameMarkers;
  final List<TravelCity> visitedCities;
  final List<LatLng> routePoints;
  final bool showRoute;
  final bool showProvinceCapitals;
  final bool showCityNames;
  final bool showDistrictNames;
  final String? selectedCityAdcode;
  final double currentZoom;
  final RegionPredicate isSelectedRegion;
  final RegionPredicate isFocusedProvinceRegion;
  final RegionPredicate isVisitedRegion;
  final RegionPredicate isSelectedCity;
  final bool Function(String? adcode) isSpecialMunicipalityOrSar;
  final ValueChanged<ChinaGeoRegion> onProvinceCapitalTap;
  final ValueChanged<ChinaGeoRegion> onCityRegionTap;
  final ValueChanged<TravelCity> onVisitedCityTap;

  TravelMapOverlayBundle build() {
    final Set<Marker> markers = <Marker>{};
    final Set<Polyline> polylines = <Polyline>{};
    final Set<Polygon> polygons = <Polygon>{};
    final Map<String, VoidCallback> markerTapHandlers =
        <String, VoidCallback>{};

    for (final ChinaGeoRegion region in visiblePolygons) {
      if (region.points.length < 3) {
        continue;
      }
      polygons.add(
        Polygon(
          points: GeoCoord.toAmapList(region.points),
          fillColor: _polygonFillColor(region),
          strokeColor: _polygonStrokeColor(region),
          strokeWidth: _polygonStrokeWidth(region),
        ),
      );
    }

    if (showProvinceCapitals) {
      for (final ChinaGeoRegion region in provinceCapitals) {
        if (region.center == null) {
          continue;
        }
        final Marker marker = Marker(
          position: GeoCoord.toAmap(region.center!),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange,
          ),
          infoWindow: InfoWindow(title: region.name ?? '省会'),
          onTap: (String id) => markerTapHandlers[id]?.call(),
        );
        markerTapHandlers[marker.id] = () => onProvinceCapitalTap(region);
        markers.add(marker);
      }
    }

    for (final ChinaGeoRegion region in cityRegions) {
      if (region.center == null) {
        continue;
      }
      if (!showCityNames && !isSelectedCity(region)) {
        continue;
      }
      final Marker marker = Marker(
        position: GeoCoord.toAmap(region.center!),
        icon: BitmapDescriptor.defaultMarkerWithHue(
          isSelectedCity(region)
              ? BitmapDescriptor.hueAzure
              : BitmapDescriptor.hueRose,
        ),
        infoWindow: InfoWindow(title: region.name ?? ''),
        onTap: (String id) => markerTapHandlers[id]?.call(),
      );
      markerTapHandlers[marker.id] = () => onCityRegionTap(region);
      markers.add(marker);
    }

    if (showDistrictNames) {
      for (final ChinaGeoRegion region in districtRegions) {
        if (region.center == null) {
          continue;
        }
        final Marker marker = Marker(
          position: GeoCoord.toAmap(region.center!),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueViolet,
          ),
          alpha: 0.85,
          infoWindow: InfoWindow(title: region.name ?? ''),
          onTap: (String id) => markerTapHandlers[id]?.call(),
        );
        markerTapHandlers[marker.id] = () => onCityRegionTap(region);
        markers.add(marker);
      }
    }

    for (final MapEntry<String, ChinaGeoRegion> entry
        in specialMainCityAnchors.entries) {
      final ChinaGeoRegion region = entry.value;
      if (region.center == null) {
        continue;
      }
      final String name = specialMainCityNames[entry.key] ?? '';
      final Marker marker = Marker(
        position: GeoCoord.toAmap(region.center!),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        infoWindow: InfoWindow(title: name),
        onTap: (String id) => markerTapHandlers[id]?.call(),
      );
      markerTapHandlers[marker.id] = () => onCityRegionTap(region);
      markers.add(marker);
    }

    for (final ChinaGeoRegion region in specialRegionNameMarkers) {
      if (region.center == null) {
        continue;
      }
      final String name =
          region.adcode == '710000' ? '台湾' : '南海诸岛';
      final Marker marker = Marker(
        position: GeoCoord.toAmap(region.center!),
        infoWindow: InfoWindow(title: name),
        onTap: (String id) => markerTapHandlers[id]?.call(),
      );
      markerTapHandlers[marker.id] = () => onCityRegionTap(region);
      markers.add(marker);
    }

    for (final TravelCity city in visitedCities) {
      final Marker marker = Marker(
        position: GeoCoord.toAmap(city.coordinate),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        infoWindow: InfoWindow(title: city.name),
        onTap: (String id) => markerTapHandlers[id]?.call(),
      );
      markerTapHandlers[marker.id] = () => onVisitedCityTap(city);
      markers.add(marker);
    }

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

    return TravelMapOverlayBundle(
      markers: markers,
      polylines: polylines,
      polygons: polygons,
      markerTapHandlers: markerTapHandlers,
    );
  }

  Color _polygonFillColor(ChinaGeoRegion region) {
    if (isSelectedRegion(region)) {
      return const Color(0xFFFFD666);
    }
    if (isFocusedProvinceRegion(region) && currentZoom >= 6) {
      return const Color(0xFFE8F1FF);
    }
    if (isVisitedRegion(region)) {
      return const Color(0xFFFFF4A3);
    }
    return const Color(0xCCFFFFFF);
  }

  Color _polygonStrokeColor(ChinaGeoRegion region) {
    if (isSelectedRegion(region)) {
      return const Color(0xFFF5A623);
    }
    if (isFocusedProvinceRegion(region) && currentZoom >= 6) {
      return const Color(0xFF4B74A6);
    }
    return const Color(0xFFDEEBF7);
  }

  double _polygonStrokeWidth(ChinaGeoRegion region) {
    if (isSelectedRegion(region)) {
      return 1.4;
    }
    if (isFocusedProvinceRegion(region) && currentZoom >= 6) {
      return 1.6;
    }
    return 0.9;
  }

  static List<LatLng> visibleRoutePoints(
    List<LatLng> points,
    double animationValue,
  ) {
    if (points.length < 2) {
      return points;
    }
    final int visibleCount = math.min(
      points.length,
      math.max(2, (points.length * animationValue).floor()),
    );
    return points.take(visibleCount).toList(growable: false);
  }
}
