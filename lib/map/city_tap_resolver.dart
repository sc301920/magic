import 'package:latlong2/latlong.dart';

import 'china_geo.dart';

/// 根据点击位置匹配最近的地级市（模拟点击高德底图城市地名标注）。
///
/// 县级点击由 WebView 逆地理 `district`（县/旗）在页面层优先处理；
/// 本解析器仍只负责市级 GeoJSON 匹配。
abstract final class CityTapResolver {
  static const Distance _distance = Distance();

  static ChinaGeoRegion? nearestRegion({
    required LatLng point,
    required double zoom,
    required List<ChinaGeoRegion> cityRegions,
    required List<ChinaGeoRegion> cityPolygons,
    required List<ChinaGeoRegion> specialMunicipalityPolygons,
    required Map<String, ChinaGeoRegion> specialMainCityAnchors,
  }) {
    if (zoom < 4.5) {
      return null;
    }

    final ChinaGeoRegion? specialMunicipality = _specialMunicipalityAtPoint(
      point: point,
      polygons: specialMunicipalityPolygons,
      anchors: specialMainCityAnchors,
    );
    if (specialMunicipality != null) {
      return specialMunicipality;
    }

    if (zoom >= 5.5) {
      final ChinaGeoRegion? cityByPolygon = _regionContainingPoint(
        point: point,
        polygons: cityPolygons,
        metadataByAdcode: _metadataByAdcode(cityRegions),
      );
      if (cityByPolygon != null) {
        return cityByPolygon;
      }
    }

    // 高 zoom 不用「离市中心的距离」兜底，避免小区域点击误吸附到上级市。
    if (zoom >= 8) {
      return null;
    }

    final List<ChinaGeoRegion> cityCandidates = <ChinaGeoRegion>[
      ...cityRegions.where((ChinaGeoRegion region) {
        final String? prefix = region.adcode?.length == 6
            ? region.adcode!.substring(0, 2)
            : null;
        return prefix == null || !specialMainCityAnchors.containsKey(prefix);
      }),
      ...specialMainCityAnchors.values,
    ];

    return _nearestFrom(
      point: point,
      regions: cityCandidates,
      thresholdMeters: _cityThresholdMeters(zoom),
    );
  }

  static ChinaGeoRegion? _specialMunicipalityAtPoint({
    required LatLng point,
    required List<ChinaGeoRegion> polygons,
    required Map<String, ChinaGeoRegion> anchors,
  }) {
    ChinaGeoRegion? best;
    double bestArea = double.infinity;

    for (final ChinaGeoRegion polygon in polygons) {
      if (polygon.points.length < 3) {
        continue;
      }
      if (!geoPointInRing(point, polygon.points)) {
        continue;
      }
      final String? adcode = polygon.adcode;
      if (adcode == null || adcode.length < 2) {
        continue;
      }
      final ChinaGeoRegion? anchor = anchors[adcode.substring(0, 2)];
      if (anchor == null) {
        continue;
      }
      final double area = geoPolygonAreaSq(polygon.points);
      if (area >= bestArea) {
        continue;
      }
      bestArea = area;
      best = anchor;
    }
    return best;
  }

  static Map<String, ChinaGeoRegion> _metadataByAdcode(
    List<ChinaGeoRegion> regions,
  ) {
    final Map<String, ChinaGeoRegion> output = <String, ChinaGeoRegion>{};
    for (final ChinaGeoRegion region in regions) {
      final String? adcode = region.adcode;
      if (adcode == null || adcode.isEmpty) {
        continue;
      }
      output.putIfAbsent(adcode, () => region);
    }
    return output;
  }

  static ChinaGeoRegion? _regionContainingPoint({
    required LatLng point,
    required List<ChinaGeoRegion> polygons,
    required Map<String, ChinaGeoRegion> metadataByAdcode,
  }) {
    ChinaGeoRegion? best;
    double bestArea = double.infinity;

    for (final ChinaGeoRegion polygon in polygons) {
      if (polygon.points.length < 3) {
        continue;
      }
      if (!geoPointInRing(point, polygon.points)) {
        continue;
      }
      final String? adcode = polygon.adcode;
      final ChinaGeoRegion? metadata =
          adcode == null ? null : metadataByAdcode[adcode];
      final double area = geoPolygonAreaSq(polygon.points);
      if (area >= bestArea) {
        continue;
      }
      bestArea = area;
      best = metadata ??
          ChinaGeoRegion(
            points: polygon.points,
            adcode: polygon.adcode,
            level: polygon.level,
            name: polygon.name,
            center: polygon.center,
          );
    }
    return best;
  }

  static ChinaGeoRegion? _nearestFrom({
    required LatLng point,
    required List<ChinaGeoRegion> regions,
    required double thresholdMeters,
  }) {
    ChinaGeoRegion? nearest;
    double nearestMeters = double.infinity;

    for (final ChinaGeoRegion region in regions) {
      final LatLng? center = region.center;
      if (center == null) {
        continue;
      }
      final double meters = _distance.as(LengthUnit.Meter, point, center);
      if (meters <= thresholdMeters && meters < nearestMeters) {
        nearestMeters = meters;
        nearest = region;
      }
    }
    return nearest;
  }

  static double _cityThresholdMeters(double zoom) {
    if (zoom >= 10) {
      return 35000;
    }
    if (zoom >= 8) {
      return 55000;
    }
    if (zoom >= 6) {
      return 90000;
    }
    return 120000;
  }
}
