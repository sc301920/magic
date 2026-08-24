import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../data/hot_city_pool.dart';
import '../map/china_geo.dart';
import 'app_dialogs.dart';

/// 地图首次加载过渡：代码绘制中国轮廓 + 主题色加载点。
class MapLoadingTransition extends StatefulWidget {
  const MapLoadingTransition({
    super.key,
    this.backgroundColor = Colors.white,
  });

  final Color backgroundColor;

  @override
  State<MapLoadingTransition> createState() => _MapLoadingTransitionState();
}

class _MapLoadingTransitionState extends State<MapLoadingTransition>
    with TickerProviderStateMixin {
  late final AnimationController _pulse;
  late final AnimationController _dots;
  List<ChinaGeoRegion>? _outline;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _loadOutline();
  }

  void _loadOutline() {
    ChinaGeoRepository.ensureLoaded().then((List<ChinaGeoRegion> all) {
      final List<ChinaGeoRegion> outline = all
          .where((ChinaGeoRegion region) {
            if (region.points.length < 3) {
              return false;
            }
            if (region.level == 'city') {
              return true;
            }
            if (region.level == 'district' &&
                region.adcode != null &&
                region.adcode!.length >= 2) {
              return kSpecialMainCityNames
                  .containsKey(region.adcode!.substring(0, 2));
            }
            return false;
          })
          .toList(growable: false);
      if (mounted) {
        setState(() => _outline = outline);
      }
    }).catchError((_) {
      // 无 geojson 时仍显示加载点与文案。
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    final double cardW = (size.width * 0.88).clamp(300.0, 480.0);
    final double mapH = cardW * 0.72;

    return ColoredBox(
      color: widget.backgroundColor,
      child: SafeArea(
        child: Center(
          child: AnimatedBuilder(
            animation: Listenable.merge(<Listenable>[_pulse, _dots]),
            builder: (BuildContext context, Widget? child) {
              final double breathe = _pulse.value;
              return Transform.translate(
                offset: Offset(0, (0.5 - breathe) * 3),
                child: child,
              );
            },
            child: SizedBox(
              width: cardW,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    height: mapH,
                    width: double.infinity,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Positioned(
                          top: 4,
                          right: 8,
                          child: Icon(
                            Icons.cloud_outlined,
                            size: 26,
                            color: AppTheme.subtitle.withValues(alpha: 0.35),
                          ),
                        ),
                        Positioned(
                          left: 6,
                          bottom: 18,
                          child: Icon(
                            Icons.auto_awesome_outlined,
                            size: 16,
                            color: AppTheme.accent.withValues(alpha: 0.28),
                          ),
                        ),
                        AnimatedOpacity(
                          opacity: _outline == null ? 0 : 1,
                          duration: const Duration(milliseconds: 420),
                          curve: Curves.easeOut,
                          child: CustomPaint(
                            size: Size(cardW, mapH),
                            painter: _ChinaLoadingOutlinePainter(
                              regions: _outline ?? const <ChinaGeoRegion>[],
                              pulse: _pulse.value,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _LoadingDots(activeIndex: (_dots.value * 3).floor() % 3),
                  const SizedBox(height: 12),
                  Text(
                    '地图加载中...',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.subtitle.withValues(alpha: 0.92),
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingDots extends StatelessWidget {
  const _LoadingDots({required this.activeIndex});

  final int activeIndex;

  static const Color _idle = Color(0xFFD5DADF);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List<Widget>.generate(3, (int index) {
        final bool active = index == activeIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: EdgeInsets.only(left: index == 0 ? 0 : 8),
          width: active ? 9 : 7,
          height: active ? 9 : 7,
          decoration: BoxDecoration(
            color: active ? AppTheme.accent : _idle,
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }
}

class _ChinaLoadingOutlinePainter extends CustomPainter {
  _ChinaLoadingOutlinePainter({
    required this.regions,
    required this.pulse,
  });

  final List<ChinaGeoRegion> regions;
  final double pulse;

  static const double _minLng = 73.0;
  static const double _maxLng = 135.0;
  static const double _minLat = 18.0;
  static const double _maxLat = 54.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (regions.isEmpty) {
      return;
    }

    const double pad = 6;
    final Rect plot = Rect.fromLTWH(
      pad,
      pad,
      size.width - pad * 2,
      size.height - pad * 2,
    );

    final double lngSpan = _maxLng - _minLng;
    final double latSpan = _maxLat - _minLat;
    final double midLat = (_minLat + _maxLat) / 2;
    final double cosRef = math.cos(midLat * math.pi / 180);
    final double geoW = lngSpan * cosRef;
    final double geoH = latSpan;
    final double scale = math.min(plot.width / geoW, plot.height / geoH);
    final double drawW = geoW * scale;
    final double drawH = geoH * scale;
    final double offsetX = plot.left + (plot.width - drawW) / 2;
    final double offsetY = plot.top + (plot.height - drawH) / 2;

    Offset project(LatLng point) {
      final double x = offsetX + (point.longitude - _minLng) * cosRef * scale;
      final double y = offsetY + (_maxLat - point.latitude) * scale;
      return Offset(x, y);
    }

    final Color fill = AppTheme.accent.withValues(alpha: 0.10 + pulse * 0.06);
    final Color stroke = AppTheme.accent.withValues(alpha: 0.32);
    final Paint fillPaint = Paint()..color = fill;
    final Paint strokePaint = Paint()
      ..color = stroke
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..strokeJoin = StrokeJoin.round;

    for (final ChinaGeoRegion region in regions) {
      if (region.points.length < 3) {
        continue;
      }
      final ui.Path path = ui.Path();
      final Offset first = project(region.points.first);
      path.moveTo(first.dx, first.dy);
      for (int i = 1; i < region.points.length; i++) {
        final Offset point = project(region.points[i]);
        path.lineTo(point.dx, point.dy);
      }
      path.close();
      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ChinaLoadingOutlinePainter oldDelegate) {
    return oldDelegate.regions != regions || oldDelegate.pulse != pulse;
  }
}
