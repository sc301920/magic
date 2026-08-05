import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// 轻弧旅行轨迹：弯度随距离缩放，避免短途「大泡泡」叠在一起。
List<LatLng> buildCurvedRoute(List<LatLng> cities) {
  if (cities.length < 2) {
    return List<LatLng>.of(cities);
  }

  final List<LatLng> output = <LatLng>[];
  for (int i = 0; i < cities.length - 1; i++) {
    final LatLng start = cities[i];
    final LatLng end = cities[i + 1];
    final List<LatLng> segment = _curveSegment(start, end, index: i);
    if (output.isEmpty) {
      output.addAll(segment);
    } else {
      // 去掉下一段起点，避免重复点
      output.addAll(segment.skip(1));
    }
  }
  return output;
}

/// 按出行日期拆成多段轨迹；间隔过大则断开，减少跨程乱线。
List<List<LatLng>> buildCurvedRouteSegments(
  List<LatLng> cities, {
  List<DateTime?>? visitDates,
  Duration maxGap = const Duration(days: 40),
}) {
  if (cities.length < 2) {
    return cities.isEmpty
        ? const <List<LatLng>>[]
        : <List<LatLng>>[List<LatLng>.of(cities)];
  }

  final List<List<LatLng>> groups = <List<LatLng>>[<LatLng>[cities.first]];
  for (int i = 1; i < cities.length; i++) {
    final bool breakGap = visitDates != null &&
        i < visitDates.length &&
        visitDates[i] != null &&
        visitDates[i - 1] != null &&
        visitDates[i]!.difference(visitDates[i - 1]!).abs() > maxGap;
    if (breakGap) {
      groups.add(<LatLng>[cities[i]]);
    } else {
      groups.last.add(cities[i]);
    }
  }

  final List<List<LatLng>> curved = <List<LatLng>>[];
  for (final List<LatLng> group in groups) {
    if (group.length < 2) {
      continue;
    }
    curved.add(buildCurvedRoute(group));
  }
  return curved;
}

List<LatLng> _curveSegment(
  LatLng start,
  LatLng end, {
  required int index,
}) {
  final double dLat = end.latitude - start.latitude;
  final double dLng = end.longitude - start.longitude;
  final double dist = math.sqrt(dLat * dLat + dLng * dLng);

  // 短途几乎直线，长途才略拱起；弯度上限压得很低
  final double bend =
      dist <= 0.02 ? 0.0 : (dist * 0.08).clamp(0.02, 0.55);
  final double sign = index.isEven ? 1.0 : -1.0;

  double controlLat = (start.latitude + end.latitude) / 2;
  double controlLng = (start.longitude + end.longitude) / 2;
  if (bend > 0 && dist > 1e-9) {
    // 垂直于弦方向偏移，弧线更自然
    final double pLat = -dLng / dist;
    final double pLng = dLat / dist;
    controlLat += pLat * bend * sign;
    controlLng += pLng * bend * sign;
  }

  final int steps = dist < 0.5
      ? 12
      : dist < 2
          ? 16
          : 20;
  final List<LatLng> points = <LatLng>[];
  for (int step = 0; step <= steps; step++) {
    final double t = step / steps;
    points.add(
      LatLng(
        quadraticBezier(start.latitude, controlLat, end.latitude, t),
        quadraticBezier(start.longitude, controlLng, end.longitude, t),
      ),
    );
  }
  return points;
}

double quadraticBezier(double p0, double p1, double p2, double t) {
  final double oneMinusT = 1 - t;
  return oneMinusT * oneMinusT * p0 + 2 * oneMinusT * t * p1 + t * t * p2;
}
