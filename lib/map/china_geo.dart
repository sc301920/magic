import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

/// 中国行政区划 GeoJSON 解析后的一条多边形环（与首页 `PolygonLayer` 数据源一致）。
class ChinaGeoRegion {
  const ChinaGeoRegion({
    required this.points,
    this.adcode,
    this.level,
    this.name,
    this.center,
  });

  final List<LatLng> points;
  final String? adcode;
  final String? level;
  final String? name;
  final LatLng? center;
}

/// 全量 GeoJSON 只解析一次，供首页地图与分享海报共用。
class ChinaGeoRepository {
  ChinaGeoRepository._();

  static List<ChinaGeoRegion>? _cache;

  static Future<List<ChinaGeoRegion>> ensureLoaded() async {
    if (_cache != null) {
      return _cache!;
    }
    final String raw = await rootBundle.loadString('assets/china.geojson');
    final dynamic decoded = jsonDecode(raw);
    _cache = parseChinaGeoJson(decoded);
    return _cache!;
  }
}

List<ChinaGeoRegion> parseChinaGeoJson(dynamic geoJson) {
  if (geoJson is! Map<String, dynamic>) {
    return <ChinaGeoRegion>[];
  }
  final String? type = geoJson['type'] as String?;
  final List<ChinaGeoRegion> output = <ChinaGeoRegion>[];

  void parseGeometry(
    Map<String, dynamic> geometry, {
    String? adcode,
    String? level,
    String? name,
    LatLng? center,
  }) {
    final String? geometryType = geometry['type'] as String?;
    final dynamic coordinates = geometry['coordinates'];
    if (geometryType == 'Polygon' && coordinates is List) {
      output.addAll(_polygonCoordinatesToLatLng(
        coordinates,
        adcode: adcode,
        level: level,
        name: name,
        center: center,
      ));
    } else if (geometryType == 'MultiPolygon' && coordinates is List) {
      for (final dynamic polygon in coordinates) {
        if (polygon is List) {
          output.addAll(_polygonCoordinatesToLatLng(
            polygon,
            adcode: adcode,
            level: level,
            name: name,
            center: center,
          ));
        }
      }
    }
  }

  if (type == 'FeatureCollection') {
    final dynamic features = geoJson['features'];
    if (features is List) {
      for (final dynamic feature in features) {
        if (feature is Map<String, dynamic>) {
          final dynamic geometry = feature['geometry'];
          final dynamic properties = feature['properties'];
          final String? adcode = properties is Map<String, dynamic>
              ? properties['adcode']?.toString()
              : null;
          final String? level = properties is Map<String, dynamic>
              ? properties['level']?.toString()
              : null;
          final String? name = properties is Map<String, dynamic>
              ? properties['name']?.toString()
              : null;
          final LatLng? center = properties is Map<String, dynamic>
              ? _labelAnchorFromProperties(properties)
              : null;
          if (geometry is Map<String, dynamic>) {
            parseGeometry(
              geometry,
              adcode: adcode,
              level: level,
              name: name,
              center: center,
            );
          }
        }
      }
    }
  } else if (type == 'Feature') {
    final dynamic geometry = geoJson['geometry'];
    final dynamic properties = geoJson['properties'];
    final String? adcode = properties is Map<String, dynamic>
        ? properties['adcode']?.toString()
        : null;
    final String? level = properties is Map<String, dynamic>
        ? properties['level']?.toString()
        : null;
    final String? name = properties is Map<String, dynamic>
        ? properties['name']?.toString()
        : null;
    final LatLng? center = properties is Map<String, dynamic>
        ? _labelAnchorFromProperties(properties)
        : null;
    if (geometry is Map<String, dynamic>) {
      parseGeometry(
        geometry,
        adcode: adcode,
        level: level,
        name: name,
        center: center,
      );
    }
  } else {
    parseGeometry(geoJson);
  }

  return output;
}

List<ChinaGeoRegion> _polygonCoordinatesToLatLng(
  List<dynamic> rings, {
  String? adcode,
  String? level,
  String? name,
  LatLng? center,
}) {
  final List<ChinaGeoRegion> polygons = <ChinaGeoRegion>[];
  for (final dynamic ring in rings) {
    if (ring is! List) {
      continue;
    }
    final List<LatLng> points = <LatLng>[];
    for (final dynamic coordinate in ring) {
      if (coordinate is List && coordinate.length >= 2) {
        final double? lng = (coordinate[0] as num?)?.toDouble();
        final double? lat = (coordinate[1] as num?)?.toDouble();
        if (lat != null && lng != null) {
          points.add(LatLng(lat, lng));
        }
      }
    }
    if (points.length >= 3) {
      polygons.add(
        ChinaGeoRegion(
          points: points,
          adcode: adcode,
          level: level,
          name: name,
          center: center,
        ),
      );
    }
  }
  return polygons;
}

LatLng? _extractCenter(dynamic center) {
  if (center is List && center.length >= 2) {
    final double? lng = (center[0] as num?)?.toDouble();
    final double? lat = (center[1] as num?)?.toDouble();
    if (lat != null && lng != null) {
      return LatLng(lat, lng);
    }
  }
  return null;
}

LatLng? _labelAnchorFromProperties(Map<String, dynamic> properties) {
  return _extractCenter(properties['centroid']) ??
      _extractCenter(properties['center']);
}

/// 平面多边形面积（经纬度近似，仅用于比较「哪块更小」）。
double geoPolygonAreaSq(List<LatLng> ring) {
  if (ring.length < 3) {
    return double.infinity;
  }
  double sum = 0;
  for (int i = 0; i < ring.length; i++) {
    final LatLng a = ring[i];
    final LatLng b = ring[(i + 1) % ring.length];
    sum += a.longitude * b.latitude - b.longitude * a.latitude;
  }
  return (sum * 0.5).abs();
}

bool geoPointInRing(LatLng point, List<LatLng> ring) {
  if (ring.length < 3) {
    return false;
  }
  final double x = point.longitude;
  final double y = point.latitude;
  bool inside = false;
  for (int i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final LatLng a = ring[i];
    final LatLng b = ring[j];
    if (((a.latitude > y) != (b.latitude > y)) &&
        (x <
            (b.longitude - a.longitude) * (y - a.latitude) /
                    (b.latitude - a.latitude) +
                a.longitude)) {
      inside = !inside;
    }
  }
  return inside;
}

String _stripAdminSuffix(String raw) {
  return raw
      .trim()
      .replaceAll(RegExp(r'(市|省|自治区|壮族自治区|回族自治区|维吾尔自治区|特别行政区)$'), '');
}

bool _namesMatchCity(String? regionName, String cityName) {
  if (regionName == null || regionName.isEmpty) {
    return false;
  }
  final String a = regionName.trim();
  final String t = cityName.trim();
  if (a == t) {
    return true;
  }
  final String a0 = _stripAdminSuffix(a);
  final String t0 = _stripAdminSuffix(t);
  if (a0 == t0) {
    return true;
  }
  if (a == '$t市' || '$a市' == t) {
    return true;
  }
  return false;
}

List<ChinaGeoRegion> _allWithAdcode(
  List<ChinaGeoRegion> all,
  String adcode,
) {
  return all.where((ChinaGeoRegion r) => r.adcode == adcode).toList();
}

/// 为分享海报选取「当前城市」对应的全部多边形（同一 `adcode` 的多个环）。
List<ChinaGeoRegion> pickChinaGeoRegionsForCityPoster({
  required List<ChinaGeoRegion> all,
  required String cityName,
  required LatLng coordinate,
}) {
  if (all.isEmpty) {
    return <ChinaGeoRegion>[];
  }

  final List<ChinaGeoRegion> cityNameMatches = all
      .where(
        (ChinaGeoRegion r) =>
            r.level == 'city' && _namesMatchCity(r.name, cityName),
      )
      .toList();
  if (cityNameMatches.isNotEmpty) {
    final Set<String> adcodes = cityNameMatches
        .map((ChinaGeoRegion r) => r.adcode)
        .whereType<String>()
        .toSet();
    if (adcodes.length == 1) {
      return _allWithAdcode(all, adcodes.first);
    }
    String? best;
    double bestScore = double.infinity;
    for (final String ad in adcodes) {
      final List<ChinaGeoRegion> group = _allWithAdcode(all, ad);
      bool contains = false;
      double minArea = double.infinity;
      for (final ChinaGeoRegion r in group) {
        if (geoPointInRing(coordinate, r.points)) {
          contains = true;
        }
        minArea = math.min(minArea, geoPolygonAreaSq(r.points));
      }
      final double score =
          contains ? minArea : minArea + 1e12; // 不含点则劣后
      if (score < bestScore) {
        bestScore = score;
        best = ad;
      }
    }
    if (best != null) {
      return _allWithAdcode(all, best);
    }
  }

  // 名称未命中：用坐标落在的 city / district，再尽量回到市级 adcode。
  final List<ChinaGeoRegion> hitCity = all
      .where(
        (ChinaGeoRegion r) =>
            r.level == 'city' &&
            r.adcode != null &&
            geoPointInRing(coordinate, r.points),
      )
      .toList();
  if (hitCity.isNotEmpty) {
    hitCity.sort(
      (ChinaGeoRegion a, ChinaGeoRegion b) => geoPolygonAreaSq(a.points)
          .compareTo(geoPolygonAreaSq(b.points)),
    );
    final String? ad = hitCity.first.adcode;
    if (ad != null) {
      return _allWithAdcode(all, ad);
    }
  }

  final List<ChinaGeoRegion> hitDistrict = all
      .where(
        (ChinaGeoRegion r) =>
            r.level == 'district' &&
            r.adcode != null &&
            r.adcode!.length >= 6 &&
            geoPointInRing(coordinate, r.points),
      )
      .toList();
  if (hitDistrict.isNotEmpty) {
    hitDistrict.sort(
      (ChinaGeoRegion a, ChinaGeoRegion b) => geoPolygonAreaSq(a.points)
          .compareTo(geoPolygonAreaSq(b.points)),
    );
    final String dAd = hitDistrict.first.adcode!;
    final String guessCity = '${dAd.substring(0, 4)}00';
    if (_allWithAdcode(all, guessCity).isNotEmpty) {
      return _allWithAdcode(all, guessCity);
    }
    return _allWithAdcode(all, dAd);
  }

  // 直辖市省级：name 可能为「北京市」等
  final List<ChinaGeoRegion> prov = all
      .where(
        (ChinaGeoRegion r) =>
            r.level == 'province' && _namesMatchCity(r.name, cityName),
      )
      .toList();
  if (prov.isNotEmpty && prov.first.adcode != null) {
    return _allWithAdcode(all, prov.first.adcode!);
  }

  return <ChinaGeoRegion>[];
}

/// 计算一组多边形与标记点的包络盒，并留出边距（经纬度）。
({double minLng, double maxLng, double minLat, double maxLat}) posterGeoBounds({
  required List<ChinaGeoRegion> regions,
  required LatLng marker,
  double paddingFraction = 0.12,
}) {
  double minLng = marker.longitude;
  double maxLng = marker.longitude;
  double minLat = marker.latitude;
  double maxLat = marker.latitude;
  for (final ChinaGeoRegion r in regions) {
    for (final LatLng p in r.points) {
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
    }
  }
  final double w = (maxLng - minLng).clamp(0.02, 180.0);
  final double h = (maxLat - minLat).clamp(0.02, 90.0);
  final double px = w * paddingFraction;
  final double py = h * paddingFraction;
  return (
    minLng: minLng - px,
    maxLng: maxLng + px,
    minLat: minLat - py,
    maxLat: maxLat + py,
  );
}

Offset geoToScreen(
  LatLng p, {
  required Size size,
  required double minLng,
  required double maxLng,
  required double minLat,
  required double maxLat,
}) {
  final double dataW = maxLng - minLng;
  final double dataH = maxLat - minLat;
  final double sx = size.width / dataW;
  final double sy = size.height / dataH;
  final double scale = math.min(sx, sy);
  final double drawW = dataW * scale;
  final double drawH = dataH * scale;
  final double padX = (size.width - drawW) / 2;
  final double padY = (size.height - drawH) / 2;
  final double x = (p.longitude - minLng) * scale + padX;
  final double y = size.height - ((p.latitude - minLat) * scale + padY);
  return Offset(x, y);
}
