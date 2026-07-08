import 'package:latlong2/latlong.dart' as ll;
import 'package:x_amap_base/x_amap_base.dart' as amap;

/// latlong2 与高德 SDK 坐标互转。
abstract final class GeoCoord {
  static amap.LatLng toAmap(ll.LatLng point) =>
      amap.LatLng(point.latitude, point.longitude);

  static ll.LatLng fromAmap(amap.LatLng point) =>
      ll.LatLng(point.latitude, point.longitude);

  static List<amap.LatLng> toAmapList(List<ll.LatLng> points) =>
      points.map(toAmap).toList(growable: false);
}
