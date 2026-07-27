import 'package:latlong2/latlong.dart';

/// 地图点击事件。
class MapTapEvent {
  const MapTapEvent({
    required this.point,
    this.zoom,
    this.hotspotName,
    this.regeocodeDistrict,
    this.regeocodeCity,
    this.regeocodeProvince,
  });

  final LatLng point;
  final double? zoom;

  /// 高德 `hotspotclick` 返回的名称（多为 POI，城市名标注通常不触发）。
  final String? hotspotName;

  /// 逆地理编码返回的区/县。
  final String? regeocodeDistrict;

  /// 逆地理编码返回的地级市。
  final String? regeocodeCity;

  /// 逆地理编码返回的省/直辖市（地级市字段为空时使用）。
  final String? regeocodeProvince;

  static MapTapEvent fromPoint(LatLng point) => MapTapEvent(point: point);

  static MapTapEvent fromHotspot({
    required LatLng point,
    required String name,
    double? zoom,
  }) =>
      MapTapEvent(point: point, zoom: zoom, hotspotName: name);

  static MapTapEvent fromMapClick({
    required LatLng point,
    required double zoom,
    String? district,
    String? city,
    String? province,
  }) =>
      MapTapEvent(
        point: point,
        zoom: zoom,
        regeocodeDistrict: district,
        regeocodeCity: city,
        regeocodeProvince: province,
      );
}
