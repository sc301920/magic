import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../data/hot_city_pool.dart';
import '../map/china_geo.dart';
import '../map/city_fill.dart';
import '../models/travel_city.dart';

/// 年度旅程用：中国地图点亮块 + 覆盖面积占比预览（简略，不交互）。
class LitChinaMapPreview extends StatefulWidget {
  const LitChinaMapPreview({
    super.key,
    required this.cities,
  });

  final List<TravelCity> cities;

  @override
  State<LitChinaMapPreview> createState() => _LitChinaMapPreviewState();
}

class _LitChinaMapPreviewState extends State<LitChinaMapPreview> {
  late final Future<_MapPreviewData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant LitChinaMapPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    // cities 通常整页重建，不在此重载
  }

  Future<_MapPreviewData> _load() async {
    final List<ChinaGeoRegion> all = await ChinaGeoRepository.ensureLoaded();
    final Set<String> litAdcodes =
        litAdcodesFromVisitedCities(widget.cities);
    final List<ChinaGeoRegion> lit = litCityPolygons(
      all: all,
      litAdcodes: litAdcodes,
    );

    // china.geojson 几乎无省级面（仅 1 条），不能用 province 作底图。
    // 用地级市 + 直辖市区拼出完整中国轮廓。
    final List<ChinaGeoRegion> base = all
        .where((ChinaGeoRegion r) {
          if (r.points.length < 3) {
            return false;
          }
          if (r.level == 'city') {
            return true;
          }
          // 直辖市 / 特区在数据里多为 district
          if (r.level == 'district' && r.adcode != null && r.adcode!.length >= 2) {
            return kSpecialMainCityNames.containsKey(r.adcode!.substring(0, 2));
          }
          return false;
        })
        .toList(growable: false);

    // 全国可点亮底面积：地级市面 + 直辖市区面（近似）
    double totalArea = 0;
    for (final ChinaGeoRegion r in base) {
      totalArea += geoPolygonAreaSq(r.points);
    }
    double litArea = 0;
    for (final ChinaGeoRegion r in lit) {
      litArea += geoPolygonAreaSq(r.points);
    }
    final double ratio =
        totalArea <= 0 ? 0 : (litArea / totalArea).clamp(0.0, 1.0);

    return _MapPreviewData(
      outline: base,
      lit: lit,
      litCityCount: widget.cities.length,
      coverageRatio: ratio,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_MapPreviewData>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<_MapPreviewData> snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox(
            height: 220,
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final _MapPreviewData? data = snap.data;
        if (data == null) {
          return const SizedBox.shrink();
        }

        return SizedBox(
          height: 230,
          width: double.infinity,
          child: CustomPaint(
            painter: _LitChinaPreviewPainter(
              outline: data.outline,
              lit: data.lit,
            ),
          ),
        );
      },
    );
  }
}

class _MapPreviewData {
  const _MapPreviewData({
    required this.outline,
    required this.lit,
    required this.litCityCount,
    required this.coverageRatio,
  });

  final List<ChinaGeoRegion> outline;
  final List<ChinaGeoRegion> lit;
  final int litCityCount;
  final double coverageRatio;
}

class _LitChinaPreviewPainter extends CustomPainter {
  _LitChinaPreviewPainter({
    required this.outline,
    required this.lit,
  });

  final List<ChinaGeoRegion> outline;
  final List<ChinaGeoRegion> lit;

  // 中国大致范围（含南海留白略少，突出陆地）
  static const double _minLng = 73.0;
  static const double _maxLng = 135.0;
  static const double _minLat = 18.0;
  static const double _maxLat = 54.0;

  @override
  void paint(Canvas canvas, Size size) {
    const double pad = 12;
    final Rect plot = Rect.fromLTWH(
      pad,
      pad,
      size.width - pad * 2,
      size.height - pad * 2,
    );

    final double lngSpan = _maxLng - _minLng;
    final double latSpan = _maxLat - _minLat;
    final double midLat = (_minLat + _maxLat) / 2;
    // 经度在较高纬度会收缩，不校正会把中国地图横向拉扁。
    final double cosRef = math.cos(midLat * math.pi / 180);
    final double geoW = lngSpan * cosRef;
    final double geoH = latSpan;
    final double scale = math.min(plot.width / geoW, plot.height / geoH);
    final double drawW = geoW * scale;
    final double drawH = geoH * scale;
    final double offsetX = plot.left + (plot.width - drawW) / 2;
    final double offsetY = plot.top + (plot.height - drawH) / 2;

    Offset project(LatLng p) {
      final double x = offsetX + (p.longitude - _minLng) * cosRef * scale;
      final double y = offsetY + (_maxLat - p.latitude) * scale;
      return Offset(x, y);
    }

    void drawRegion(
      ChinaGeoRegion region, {
      required Color fill,
      Color? stroke,
      double strokeWidth = 0.6,
    }) {
      if (region.points.length < 3) {
        return;
      }
      final ui.Path path = ui.Path();
      final Offset first = project(region.points.first);
      path.moveTo(first.dx, first.dy);
      for (int i = 1; i < region.points.length; i++) {
        final Offset o = project(region.points[i]);
        path.lineTo(o.dx, o.dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = fill);
      if (stroke != null) {
        canvas.drawPath(
          path,
          Paint()
            ..color = stroke
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth,
        );
      }
    }

    // 底图：浅蓝灰轮廓，贴近设计稿
    for (final ChinaGeoRegion r in outline) {
      drawRegion(
        r,
        fill: const Color(0xFFD7E6F2),
        stroke: const Color(0xFFF7FBFE),
        strokeWidth: 0.4,
      );
    }

    // 点亮块：橙色半透明
    for (final ChinaGeoRegion r in lit) {
      drawRegion(
        r,
        fill: const Color(0xB3FF9800),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LitChinaPreviewPainter oldDelegate) {
    return oldDelegate.outline != outline || oldDelegate.lit != lit;
  }
}
