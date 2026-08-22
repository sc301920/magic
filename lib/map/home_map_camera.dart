import 'package:amap_map/amap_map.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'amap_web/amap_web_bridge.dart';
import 'geo_coord.dart';

/// 统一 flutter_map / 高德原生 / WebView 高德的相机控制。
class HomeMapCameraController {
  /// 全国视图中心：西安（中国几何大致中心，便于看全国足迹）。
  static const LatLng initialCenter = LatLng(34.3416, 108.9398);
  static const double initialZoom = 4.5;
  static const double minZoom = 4.0;
  static const double maxZoom = 10.0;

  /// 聚焦到地级市/县级标注时，高德底图通常需 zoom ≥ 7 才显示地名。
  static const double cityFocusZoom = 7.0;

  /// 聚焦到 POI / 景区时建议更高 zoom（岛屿等需更近）。
  static const double placeFocusZoom = 10.0;

  MapController? _flutterMap;
  AMapController? _amap;
  AmapWebBridge? _webBridge;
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

  void attachWeb(AmapWebBridge bridge) {
    _webBridge = bridge;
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
    if (_webBridge != null) {
      await _webBridge!.setCamera(center, targetZoom);
      return;
    }
    _flutterMap?.move(center, targetZoom);
  }

  Future<void> resetView() => move(initialCenter, initialZoom);

  Future<void> changeZoom(double delta) async {
    await move(_center, (_zoom + delta).clamp(minZoom, maxZoom));
  }
}
