import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Web Mercator 投影：经纬度 → 相对地图视口的屏幕坐标。
///
/// 与高德 / OSM 常用缩放定义一致（zoom 0 时世界宽 256px），
/// 用于在 WebView / 原生地图之上叠放 Flutter 标记。
class MapProjection {
  MapProjection._();

  static const double _tileSize = 256;

  static Offset project(LatLng point, double zoom) {
    final double scale = _tileSize * math.pow(2.0, zoom).toDouble();
    final double x = (point.longitude + 180.0) / 360.0 * scale;
    final double latRad = point.latitude * math.pi / 180.0;
    final double sinLat = math.sin(latRad).clamp(-0.9999, 0.9999);
    final double y =
        (0.5 - math.log((1 + sinLat) / (1 - sinLat)) / (4 * math.pi)) * scale;
    return Offset(x, y);
  }

  /// 将 [point] 投影到以 [mapCenter] 为中心、尺寸为 [mapSize] 的视口。
  static Offset latLngToScreen({
    required LatLng point,
    required LatLng mapCenter,
    required double zoom,
    required Size mapSize,
  }) {
    final Offset centerPx = project(mapCenter, zoom);
    final Offset pointPx = project(point, zoom);
    return Offset(
      mapSize.width / 2 + (pointPx.dx - centerPx.dx),
      mapSize.height / 2 + (pointPx.dy - centerPx.dy),
    );
  }

  static LatLng unproject(Offset pixel, double zoom) {
    final double scale = _tileSize * math.pow(2.0, zoom).toDouble();
    final double lng = pixel.dx / scale * 360.0 - 180.0;
    final double n = math.pi - 2.0 * math.pi * pixel.dy / scale;
    final double lat =
        180.0 / math.pi * math.atan(0.5 * (math.exp(n) - math.exp(-n)));
    return LatLng(lat, lng);
  }

  /// 计算相机中心：使 [anchor] 在屏幕上相对视口中心偏移 [screenOffset] 像素。
  ///
  /// [screenOffset.dy] 为正时，锚点出现在屏幕中心偏上（适合照片下方挂卡片）。
  static LatLng cameraCenterForAnchor({
    required LatLng anchor,
    required double zoom,
    Offset screenOffset = Offset.zero,
  }) {
    final Offset anchorPx = project(anchor, zoom);
    return unproject(
      Offset(anchorPx.dx - screenOffset.dx, anchorPx.dy - screenOffset.dy),
      zoom,
    );
  }
}
