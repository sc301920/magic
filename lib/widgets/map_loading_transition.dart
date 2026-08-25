import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'app_dialogs.dart';

/// 地图加载过渡：代码绘制中国轮廓（不读 geojson / PNG）。
class MapLoadingTransition extends StatefulWidget {
  const MapLoadingTransition({
    super.key,
    this.backgroundColor = const Color(0xFFF7F8FA),
  });

  final Color backgroundColor;

  @override
  State<MapLoadingTransition> createState() => _MapLoadingTransitionState();
}

class _MapLoadingTransitionState extends State<MapLoadingTransition>
    with TickerProviderStateMixin {
  late final AnimationController _pulse;
  late final AnimationController _dots;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _pulse.dispose();
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 底部 Dock / 总览条会盖住地图下半区，加载提示放在屏幕视觉中心偏上。
    return ColoredBox(
      color: widget.backgroundColor,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double w = constraints.maxWidth;
          final double h = constraints.maxHeight;
          final double cardW = (w * 0.78).clamp(240.0, 360.0);
          final double mapH = cardW * 0.78;

          return Align(
            alignment: const Alignment(0, -0.18),
            child: SizedBox(
              width: cardW,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    width: cardW,
                    height: mapH.clamp(160.0, h * 0.42),
                    child: AnimatedBuilder(
                      animation: _pulse,
                      builder: (BuildContext context, Widget? child) {
                        return CustomPaint(
                          painter: _ChinaLoadingOutlinePainter(
                            pulse: _pulse.value,
                            showChrome: false,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '地图加载中...',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.subtitle.withOpacity(0.88),
                      letterSpacing: 0.35,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AnimatedBuilder(
                    animation: _dots,
                    builder: (BuildContext context, Widget? child) {
                      final int active = (_dots.value * 3).floor() % 3;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List<Widget>.generate(3, (int i) {
                          final bool on = i == active;
                          return Container(
                            margin: EdgeInsets.only(left: i == 0 ? 0 : 8),
                            width: on ? 8 : 6,
                            height: on ? 8 : 6,
                            decoration: BoxDecoration(
                              color: on
                                  ? AppTheme.accent
                                  : const Color(0xFFD5DADF),
                              shape: BoxShape.circle,
                            ),
                          );
                        }),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 由地级市面合并简化得到的中国轮廓（约 190 点），仅用于加载态视觉。
abstract final class _ChinaOutlinePoints {
  static const List<List<double>> mainland = <List<double>>[
    <double>[101.6780, 22.4772],
    <double>[101.7647, 21.1479],
    <double>[101.2222, 21.2344],
    <double>[101.1234, 21.7719],
    <double>[100.1687, 21.4830],
    <double>[99.9724, 22.0530],
    <double>[99.1584, 22.1656],
    <double>[99.5633, 22.9256],
    <double>[98.8904, 23.1764],
    <double>[98.8768, 24.1515],
    <double>[97.5287, 23.9263],
    <double>[97.5473, 24.7389],
    <double>[98.7062, 25.8563],
    <double>[98.7811, 26.6010],
    <double>[98.7038, 27.5609],
    <double>[98.3175, 27.5196],
    <double>[97.6639, 28.5309],
    <double>[97.0935, 27.7378],
    <double>[95.7402, 28.2753],
    <double>[93.5678, 26.9380],
    <double>[92.1091, 26.8548],
    <double>[91.4653, 28.0027],
    <double>[89.8219, 28.2404],
    <double>[88.9881, 27.2094],
    <double>[88.7641, 28.0683],
    <double>[86.0024, 27.9074],
    <double>[82.1048, 30.3464],
    <double>[81.4185, 30.4203],
    <double>[81.1322, 30.0160],
    <double>[79.0101, 31.0442],
    <double>[78.3955, 32.5305],
    <double>[79.3083, 32.5969],
    <double>[78.6850, 33.6545],
    <double>[79.0488, 34.3482],
    <double>[78.2808, 34.6231],
    <double>[78.1405, 35.4948],
    <double>[76.1471, 35.8335],
    <double>[75.8715, 36.6665],
    <double>[74.4990, 37.0724],
    <double>[75.1532, 37.4141],
    <double>[74.8628, 38.4840],
    <double>[73.7992, 38.6110],
    <double>[73.5065, 39.3805],
    <double>[74.8445, 40.5213],
    <double>[76.3333, 40.3437],
    <double>[76.8858, 41.0274],
    <double>[77.7805, 41.0230],
    <double>[80.1422, 42.0347],
    <double>[80.3786, 43.0314],
    <double>[80.8044, 43.1784],
    <double>[80.4131, 44.6109],
    <double>[79.8879, 44.9092],
    <double>[82.5828, 45.2191],
    <double>[82.2667, 45.6202],
    <double>[83.0274, 47.2155],
    <double>[85.5401, 47.0574],
    <double>[85.5922, 48.1964],
    <double>[86.5856, 48.5422],
    <double>[86.8820, 49.1295],
    <double>[87.8209, 49.1738],
    <double>[87.9731, 48.5760],
    <double>[90.3848, 47.6443],
    <double>[91.0540, 46.7174],
    <double>[90.8819, 45.1918],
    <double>[93.5094, 44.9683],
    <double>[95.4136, 44.2986],
    <double>[96.3862, 42.7278],
    <double>[100.8628, 42.6712],
    <double>[105.0096, 41.5832],
    <double>[107.4663, 42.4588],
    <double>[110.4373, 42.7814],
    <double>[111.9509, 43.6931],
    <double>[111.4159, 44.3571],
    <double>[112.0027, 45.0907],
    <double>[113.6311, 44.7454],
    <double>[114.5510, 45.3877],
    <double>[116.1742, 45.6886],
    <double>[117.4200, 46.5820],
    <double>[119.9117, 46.6698],
    <double>[118.5680, 47.9921],
    <double>[115.9390, 47.6831],
    <double>[115.5294, 48.1553],
    <double>[116.7179, 49.8473],
    <double>[117.8096, 49.5213],
    <double>[119.3342, 50.1629],
    <double>[119.2825, 50.6048],
    <double>[120.7857, 52.1655],
    <double>[120.0314, 52.7728],
    <double>[120.8227, 53.2701],
    <double>[123.5174, 53.5584],
    <double>[125.6138, 53.0834],
    <double>[126.5602, 52.1339],
    <double>[127.5640, 49.7934],
    <double>[130.6805, 48.8810],
    <double>[131.0301, 47.6948],
    <double>[135.0946, 48.4407],
    <double>[134.6794, 48.2564],
    <double>[134.7797, 47.7160],
    <double>[134.1776, 47.3264],
    <double>[133.1388, 45.1270],
    <double>[131.8876, 45.3423],
    <double>[130.9681, 44.8546],
    <double>[131.3106, 44.0466],
    <double>[131.3176, 43.3974],
    <double>[131.1456, 42.9366],
    <double>[130.4021, 42.7294],
    <double>[130.5921, 42.6717],
    <double>[130.6402, 42.4227],
    <double>[129.9397, 43.0123],
    <double>[128.9305, 42.0141],
    <double>[128.0341, 42.0003],
    <double>[128.3174, 41.5927],
    <double>[128.1142, 41.3645],
    <double>[126.6966, 41.7517],
    <double>[126.0275, 40.9019],
    <double>[124.1508, 39.7458],
    <double>[123.2468, 39.7493],
    <double>[121.1991, 38.7215],
    <double>[121.7237, 39.3674],
    <double>[121.2266, 39.5551],
    <double>[122.2767, 40.4752],
    <double>[121.8161, 40.8948],
    <double>[120.9799, 40.8204],
    <double>[118.5397, 38.9098],
    <double>[118.0328, 39.2199],
    <double>[117.6461, 38.8291],
    <double>[117.9976, 38.2119],
    <double>[119.2922, 37.8696],
    <double>[118.9396, 37.5271],
    <double>[119.3296, 37.1157],
    <double>[120.7542, 37.8375],
    <double>[122.7158, 37.3961],
    <double>[122.5164, 36.8903],
    <double>[120.1816, 36.2039],
    <double>[119.2114, 34.9817],
    <double>[120.3116, 34.3070],
    <double>[120.9617, 32.6122],
    <double>[121.8560, 31.9552],
    <double>[121.9752, 31.6170],
    <double>[121.8178, 31.6520],
    <double>[121.7153, 31.6738],
    <double>[121.6426, 31.6975],
    <double>[121.6229, 31.6996],
    <double>[121.9818, 31.4641],
    <double>[121.3435, 31.5121],
    <double>[121.9697, 30.7892],
    <double>[121.0584, 30.5640],
    <double>[122.1431, 29.8777],
    <double>[121.9661, 29.0529],
    <double>[121.6085, 29.1691],
    <double>[121.6343, 28.2595],
    <double>[121.0709, 28.1105],
    <double>[120.1381, 26.6380],
    <double>[119.5779, 26.6223],
    <double>[119.9624, 26.3735],
    <double>[119.4783, 25.6315],
    <double>[119.8666, 25.4550],
    <double>[119.1687, 25.4387],
    <double>[119.3851, 25.2757],
    <double>[119.1278, 25.0126],
    <double>[119.0744, 25.2114],
    <double>[118.9155, 25.2569],
    <double>[118.6575, 24.5545],
    <double>[118.1213, 24.5699],
    <double>[116.5056, 22.9309],
    <double>[114.6955, 22.7842],
    <double>[114.2193, 22.1907],
    <double>[113.8494, 22.1912],
    <double>[114.0317, 22.5041],
    <double>[113.6977, 22.7374],
    <double>[113.6037, 22.1324],
    <double>[113.2668, 21.8716],
    <double>[113.0872, 22.1261],
    <double>[110.4224, 21.1907],
    <double>[110.2857, 20.2383],
    <double>[109.9135, 20.2194],
    <double>[109.6648, 20.8623],
    <double>[109.8944, 21.4423],
    <double>[107.3648, 21.5985],
    <double>[106.6859, 21.9772],
    <double>[106.8222, 22.8166],
    <double>[105.8789, 22.9169],
    <double>[105.3255, 23.3901],
    <double>[103.9642, 22.5028],
    <double>[103.3233, 22.8079],
    <double>[103.0720, 22.4453],
    <double>[102.4981, 22.7778],
    <double>[101.6780, 22.4772],
  ];

  static const List<List<double>> hainan = <List<double>>[
    <double>[109.5617, 18.1436],
    <double>[108.6583, 18.4627],
    <double>[108.5932, 18.8094],
    <double>[108.6448, 19.3493],
    <double>[109.0486, 19.6201],
    <double>[109.3081, 19.9178],
    <double>[109.4987, 19.8733],
    <double>[109.5853, 19.9883],
    <double>[109.9976, 19.9799],
    <double>[110.1444, 20.0744],
    <double>[110.5266, 20.0752],
    <double>[110.6871, 20.1635],
    <double>[110.8087, 20.0357],
    <double>[110.9696, 20.0102],
    <double>[111.0713, 19.6289],
    <double>[110.7300, 19.3789],
    <double>[110.4953, 18.6500],
    <double>[110.2462, 18.6096],
    <double>[110.0708, 18.3762],
    <double>[109.7834, 18.3375],
    <double>[109.7262, 18.1778],
    <double>[109.5617, 18.1436],
  ];

  static const List<List<double>> taiwan = <List<double>>[
    <double>[121.00, 25.30],
    <double>[121.55, 25.28],
    <double>[121.95, 25.05],
    <double>[121.85, 24.40],
    <double>[121.55, 23.50],
    <double>[121.20, 22.70],
    <double>[120.85, 22.00],
    <double>[120.55, 21.95],
    <double>[120.25, 22.40],
    <double>[120.10, 22.95],
    <double>[120.20, 23.70],
    <double>[120.45, 24.40],
    <double>[120.75, 24.95],
    <double>[121.00, 25.30],
  ];
}

class _ChinaLoadingOutlinePainter extends CustomPainter {
  _ChinaLoadingOutlinePainter({
    required this.pulse,
    this.showChrome = true,
  });

  final double pulse;
  final bool showChrome;

  static const double _minLng = 73.0;
  static const double _maxLng = 135.0;
  static const double _minLat = 17.5;
  static const double _maxLat = 54.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    const double pad = 6;
    final Rect plot = Rect.fromLTWH(
      pad,
      pad,
      size.width - pad * 2,
      size.height - pad * 2,
    );
    if (plot.width <= 0 || plot.height <= 0) {
      return;
    }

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

    Offset project(List<double> p) {
      final double x = offsetX + (p[0] - _minLng) * cosRef * scale;
      final double y = offsetY + (_maxLat - p[1]) * scale;
      return Offset(x, y);
    }

    ui.Path pathFrom(List<List<double>> ring) {
      final ui.Path path = ui.Path();
      final Offset first = project(ring.first);
      path.moveTo(first.dx, first.dy);
      for (int i = 1; i < ring.length; i++) {
        path.lineTo(project(ring[i]).dx, project(ring[i]).dy);
      }
      path.close();
      return path;
    }

    final ui.Path mainland = pathFrom(_ChinaOutlinePoints.mainland);
    final ui.Path hainan = pathFrom(_ChinaOutlinePoints.hainan);
    final ui.Path taiwan = pathFrom(_ChinaOutlinePoints.taiwan);

    final double a = 0.05 + pulse * 0.04;
    final Color fill = Color.lerp(
      const Color(0xFFE8ECEF),
      AppTheme.accent,
      0.12 + pulse * 0.08,
    )!
        .withOpacity(0.55);
    final Color stroke = Color.lerp(
      const Color(0xFFC5CCD3),
      AppTheme.accent,
      0.25 + pulse * 0.15,
    )!
        .withOpacity(0.55 + a);

    canvas.drawPath(
      mainland.shift(Offset(2.5, 3.5 + pulse)),
      Paint()..color = const Color(0x0A000000),
    );

    final Paint fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = fill;
    final Paint strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeJoin = StrokeJoin.round
      ..color = stroke;

    canvas.drawPath(mainland, fillPaint);
    canvas.drawPath(mainland, strokePaint);
    canvas.drawPath(hainan, fillPaint);
    canvas.drawPath(hainan, strokePaint);
    canvas.drawPath(taiwan, fillPaint);
    canvas.drawPath(taiwan, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _ChinaLoadingOutlinePainter oldDelegate) {
    return oldDelegate.pulse != pulse || oldDelegate.showChrome != showChrome;
  }
}
