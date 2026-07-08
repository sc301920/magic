import 'package:latlong2/latlong.dart';

List<LatLng> buildCurvedRoute(List<LatLng> cities) {
  if (cities.length < 2) {
    return cities;
  }

  final List<LatLng> output = <LatLng>[];
  for (int i = 0; i < cities.length - 1; i++) {
    final LatLng start = cities[i];
    final LatLng end = cities[i + 1];
    final double controlLat =
        (start.latitude + end.latitude) / 2 + (i.isEven ? 2.2 : -2.2);
    final double controlLng =
        (start.longitude + end.longitude) / 2 + (i.isEven ? 2.6 : -2.6);
    for (int step = 0; step <= 24; step++) {
      final double t = step / 24;
      final double lat =
          quadraticBezier(start.latitude, controlLat, end.latitude, t);
      final double lng =
          quadraticBezier(start.longitude, controlLng, end.longitude, t);
      output.add(LatLng(lat, lng));
    }
  }
  return output;
}

double quadraticBezier(double p0, double p1, double p2, double t) {
  final double oneMinusT = 1 - t;
  return oneMinusT * oneMinusT * p0 + 2 * oneMinusT * t * p1 + t * t * p2;
}
