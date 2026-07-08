import 'package:amap_map/amap_map.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'geo_coord.dart';

/// 统一 flutter_map / 高德地图的相机控制。
class HomeMapCameraController {
  static const LatLng initialCenter = LatLng(35.8617, 104.1954);
  static const double initialZoom = 4.5;
  static const double minZoom = 4.0;
  static const double maxZoom = 10.0;

  MapController? _flutterMap;
  AMapController? _amap;
  LatLng _center = initialCenter;
  double _zoom = initialZoom;

  LatLng get center => _center;
  double get zoom => _zoom;

  void attachFlutter(MapController controller) {
    _flutterMap = controller;
  }

  void attachAmap(AMapController controller) {
    _amap = controller;
  }

  void updateCamera(LatLng center, double zoom) {
    _center = center;
    _zoom = zoom.clamp(minZoom, maxZoom);
  }

  Future<void> move(LatLng center, double zoom) async {
    final double targetZoom = zoom.clamp(minZoom, maxZoom);
    _center = center;
    _zoom = targetZoom;
    if (_amap != null) {
      await _amap!.moveCamera(
        CameraUpdate.newLatLngZoom(GeoCoord.toAmap(center), targetZoom),
      );
      return;
    }
    _flutterMap?.move(center, targetZoom);
  }

  Future<void> resetView() => move(initialCenter, initialZoom);

  Future<void> changeZoom(double delta) async {
    await move(_center, (_zoom + delta).clamp(minZoom, maxZoom));
  }
}
