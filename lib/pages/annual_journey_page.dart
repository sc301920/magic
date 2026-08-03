import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../data/city_display_aliases.dart';
import '../data/city_english_names.dart';
import '../models/city_achievement.dart';
import '../models/travel_city.dart';
import '../models/visited_records.dart';
import '../services/auth_service.dart';
import '../utils/poster_export.dart';
import '../widgets/lit_china_map_preview.dart';
import '../widgets/profile_avatar.dart';

/// 年度旅程分享页（对齐设计稿：成就卡 + 年度分布 + 经行地 + 品牌页脚）。
class AnnualJourneyPage extends StatefulWidget {
  const AnnualJourneyPage({
    super.key,
    required this.cities,
    this.overview,
    this.year,
  });

  final List<TravelCity> cities;
  final VisitedOverview? overview;
  final int? year;

  static const Color _bg = Color(0xFFF7F8FA);
  static const Color _title = Color(0xFF1A1C1E);
  static const Color _muted = Color(0xFF9AA3AD);
  static const Color _blue = Color(0xFF3D7EB5);
  static const Color _blueDeep = Color(0xFF21638D);
  static const Color _gold = Color(0xFFC9A227);
  static const Color _footerBg = Color(0xFFEEF5FB);

  @override
  State<AnnualJourneyPage> createState() => _AnnualJourneyPageState();
}

class _AnnualJourneyPageState extends State<AnnualJourneyPage> {
  final GlobalKey _captureKey = GlobalKey();
  bool _saving = false;

  Future<void> _saveToAlbum() async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final RenderRepaintBoundary? boundary = _captureKey.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('页面尚未渲染完成');
      }
      final ui.Image image = await boundary.toImage(pixelRatio: 3);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('无法生成图片数据');
      }
      final int reportYear = widget.year ?? DateTime.now().year;
      final String message = await PosterExport.savePng(
        byteData.buffer.asUint8List(),
        fileName:
            'annual_journey_${reportYear}_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message.replaceFirst('海报', '年度旅程'))),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('保存失败：$e')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final int reportYear = widget.year ?? DateTime.now().year;
    final List<TravelCity> uniqueCities = _uniqueCities(widget.cities);
    final VisitedOverview stats =
        widget.overview ?? VisitedOverview.fromCities(uniqueCities);
    final String displayName =
        AuthService.instance.user?.displayName?.trim().isNotEmpty == true
            ? AuthService.instance.user!.displayName!.trim()
            : '旅行者';
    final CityAchievementProgress achievement =
        resolveCityAchievement(uniqueCities.length);
    final List<_YearPoint> trend = _buildTrend(stats, reportYear);
    final double bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AnnualJourneyPage._bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
              child: Row(
                children: <Widget>[
                  IconButton(
                    tooltip: '返回',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                  ),
                  const Expanded(
                    child: Text(
                      '年度旅程',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AnnualJourneyPage._title,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.zero,
                child: RepaintBoundary(
                  key: _captureKey,
                  child: ColoredBox(
                    color: AnnualJourneyPage._bg,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                          child: Column(
                            children: <Widget>[
                              _Header(
                                displayName: displayName,
                                year: reportYear,
                                avatarUrl:
                                    AuthService.instance.user?.avatarUrl,
                              ),
                              const SizedBox(height: 18),
                              _AchievementCard(
                                progress: achievement,
                              ),
                              const SizedBox(height: 22),
                              LitChinaMapPreview(cities: uniqueCities),
                              const SizedBox(height: 22),
                              _YearTrendSection(
                                points: trend,
                                cityCount: uniqueCities.length,
                              ),
                              const SizedBox(height: 28),
                              _PlacesSection(cities: uniqueCities),
                              const SizedBox(height: 28),
                            ],
                          ),
                        ),
                        const _FooterBrand(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + bottomInset),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 12,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: FilledButton.icon(
                onPressed: _saving ? null : _saveToAlbum,
                style: FilledButton.styleFrom(
                  backgroundColor: AnnualJourneyPage._blueDeep,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.download_rounded, size: 20),
                label: Text(
                  _saving ? '保存中…' : '保存到本地相册',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<TravelCity> _uniqueCities(List<TravelCity> source) {
  final Map<String, TravelCity> map = <String, TravelCity>{};
  for (final TravelCity city in source) {
    final String key = city.name.trim();
    if (key.isEmpty) {
      continue;
    }
    map.putIfAbsent(key, () => city);
  }
  final List<TravelCity> list = map.values.toList()
    ..sort((TravelCity a, TravelCity b) {
      final DateTime? da = a.visitStartDate;
      final DateTime? db = b.visitStartDate;
      if (da == null && db == null) {
        return a.name.compareTo(b.name);
      }
      if (da == null) {
        return 1;
      }
      if (db == null) {
        return -1;
      }
      return da.compareTo(db);
    });
  return list;
}

List<_YearPoint> _buildTrend(VisitedOverview overview, int endYear) {
  final Map<int, int> byYear = <int, int>{
    for (final VisitedYearBreakdown y in overview.byYear) y.year: y.cityCount,
  };
  return <_YearPoint>[
    for (int y = endYear - 2; y <= endYear; y++)
      _YearPoint(year: y, count: byYear[y] ?? 0),
  ];
}

class _YearPoint {
  const _YearPoint({required this.year, required this.count});
  final int year;
  final int count;
}

class _Header extends StatelessWidget {
  const _Header({
    required this.displayName,
    required this.year,
    this.avatarUrl,
  });

  final String displayName;
  final int year;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        ProfileAvatar(
          avatarUrl: avatarUrl,
          displayName: displayName,
          radius: 26,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AnnualJourneyPage._title,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$year ANNUAL JOURNEY',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: AnnualJourneyPage._muted,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: Color(0xFFE8F2FB),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.explore_outlined,
            color: AnnualJourneyPage._blue,
            size: 24,
          ),
        ),
      ],
    );
  }
}

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({
    required this.progress,
  });

  final CityAchievementProgress progress;

  @override
  Widget build(BuildContext context) {
    final Color accent = _accentForLevel(progress.current.level);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8ECF0)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Text(
            '${progress.shareEyebrow}  ·  足迹成就',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: accent,
              fontFamily: 'serif',
              fontFamilyFallback: const <String>['Times New Roman', 'Georgia'],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            progress.shareTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: accent,
              height: 1.2,
              fontFamily: 'serif',
              fontFamilyFallback: const <String>[
                'Times New Roman',
                'Georgia',
                'Songti SC',
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 1.5,
            color: accent.withValues(alpha: 0.55),
          ),
          const SizedBox(height: 12),
          Text(
            progress.shareDescription,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
              color: Color(0xFF5C6570),
            ),
          ),
        ],
      ),
    );
  }

  /// 文档色彩成长：浅色 → 蓝绿 → 星空 → 金 → 星球。
  static Color _accentForLevel(int level) {
    switch (achievementColorFamily(level)) {
      case ColorFamily.planet:
        return const Color(0xFF5B4FC7);
      case ColorFamily.gold:
        return AnnualJourneyPage._gold;
      case ColorFamily.starry:
        return const Color(0xFF4A5FBF);
      case ColorFamily.teal:
        return const Color(0xFF2A8F8A);
      case ColorFamily.sky:
        return const Color(0xFF5B8FB8);
    }
  }
}

class _YearTrendSection extends StatelessWidget {
  const _YearTrendSection({
    required this.points,
    required this.cityCount,
  });

  final List<_YearPoint> points;
  final int cityCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Expanded(
              child: Text(
                '年度分布',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AnnualJourneyPage._title,
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                const Text(
                  '城市数量趋势',
                  style: TextStyle(
                    fontSize: 11,
                    color: AnnualJourneyPage._blue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$cityCount',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AnnualJourneyPage._blueDeep,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 160,
          width: double.infinity,
          child: CustomPaint(
            painter: _YearTrendPainter(points: points),
          ),
        ),
      ],
    );
  }
}

class _YearTrendPainter extends CustomPainter {
  _YearTrendPainter({required this.points});

  final List<_YearPoint> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) {
      return;
    }
    final double chartTop = 16;
    final double chartBottom = size.height - 28;
    final double chartLeft = 8;
    final double chartRight = size.width - 8;
    final double chartHeight = chartBottom - chartTop;
    final double chartWidth = chartRight - chartLeft;

    final int maxCount =
        points.map((_YearPoint p) => p.count).fold<int>(0, math.max);
    final double yMax = math.max(maxCount.toDouble(), 1) * 1.25;

    final List<Offset> offsets = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final double t =
          points.length == 1 ? 0.5 : i / (points.length - 1);
      final double x = chartLeft + chartWidth * t;
      final double y =
          chartBottom - (points[i].count / yMax) * chartHeight;
      offsets.add(Offset(x, y));
    }

    if (offsets.length >= 2) {
      final Path fill = Path()
        ..moveTo(offsets[offsets.length - 2].dx, chartBottom)
        ..lineTo(offsets[offsets.length - 2].dx, offsets[offsets.length - 2].dy)
        ..lineTo(offsets.last.dx, offsets.last.dy)
        ..lineTo(offsets.last.dx, chartBottom)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0x663D7EB5),
              Color(0x103D7EB5),
            ],
          ).createShader(Rect.fromLTRB(
            offsets[offsets.length - 2].dx,
            chartTop,
            offsets.last.dx,
            chartBottom,
          )),
      );
    }

    final Paint linePaint = Paint()
      ..color = const Color(0xFF21638D)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Path line = Path();
    for (int i = 0; i < offsets.length; i++) {
      if (i == 0) {
        line.moveTo(offsets[i].dx, offsets[i].dy);
      } else {
        line.lineTo(offsets[i].dx, offsets[i].dy);
      }
    }
    canvas.drawPath(line, linePaint);

    final TextPainter labelStyle = TextPainter(
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );

    for (int i = 0; i < points.length; i++) {
      final Offset p = offsets[i];
      canvas.drawCircle(p, 5, Paint()..color = Colors.white);
      canvas.drawCircle(
        p,
        4,
        Paint()..color = const Color(0xFF21638D),
      );

      labelStyle.text = TextSpan(
        text: '${points[i].count}',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Color(0xFF21638D),
        ),
      );
      labelStyle.layout();
      labelStyle.paint(
        canvas,
        Offset(p.dx - labelStyle.width / 2, p.dy - 20),
      );

      labelStyle.text = TextSpan(
        text: '${points[i].year}',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF9AA3AD),
        ),
      );
      labelStyle.layout();
      labelStyle.paint(
        canvas,
        Offset(p.dx - labelStyle.width / 2, chartBottom + 8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _YearTrendPainter oldDelegate) {
    return oldDelegate.points != points;
  }
}

class _PlacesSection extends StatelessWidget {
  const _PlacesSection({required this.cities});

  final List<TravelCity> cities;

  @override
  Widget build(BuildContext context) {
    final List<TravelCity> shown = cities.take(12).toList();
    final int mid = (shown.length / 2).ceil();
    final List<TravelCity> left = shown.take(mid).toList();
    final List<TravelCity> right = shown.skip(mid).toList();

    return Column(
      children: <Widget>[
        SizedBox(
          height: 28,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Container(height: 1, color: const Color(0xFFE0E4E8)),
              Container(
                color: AnnualJourneyPage._bg,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: const Text(
                  '经行地',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AnnualJourneyPage._title,
                    fontFamily: 'serif',
                    fontFamilyFallback: <String>[
                      'Times New Roman',
                      'Georgia',
                      'Songti SC',
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (shown.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              '暂无经行城市',
              style: TextStyle(color: AnnualJourneyPage._muted),
            ),
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: _CityColumn(cities: left, startIndex: 1)),
              const SizedBox(width: 12),
              Expanded(
                child: _CityColumn(cities: right, startIndex: left.length + 1),
              ),
            ],
          ),
      ],
    );
  }
}

class _CityColumn extends StatelessWidget {
  const _CityColumn({
    required this.cities,
    required this.startIndex,
  });

  final List<TravelCity> cities;
  final int startIndex;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < cities.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _CityRow(
              index: startIndex + i,
              city: cities[i],
            ),
          ),
      ],
    );
  }
}

class _CityRow extends StatelessWidget {
  const _CityRow({
    required this.index,
    required this.city,
  });

  final int index;
  final TravelCity city;

  @override
  Widget build(BuildContext context) {
    final String zh =
        kCityDisplayAliases[city.name] ?? city.name;
    final String en = cityEnglishName(zh);
    final String no = index.toString().padLeft(2, '0');

    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        children: <InlineSpan>[
          TextSpan(
            text: '$no  ',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFFB0B8C0),
            ),
          ),
          TextSpan(
            text: '$zh · $en',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AnnualJourneyPage._title,
            ),
          ),
        ],
      ),
    );
  }
}

class _FooterBrand extends StatelessWidget {
  const _FooterBrand();

  @override
  Widget build(BuildContext context) {
    final double bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      width: double.infinity,
      color: AnnualJourneyPage._footerBg,
      padding: EdgeInsets.fromLTRB(20, 22, 20, 22 + bottom),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '自游记',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AnnualJourneyPage._blueDeep,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  '让地图成为你的个人叙事。\n记录每一公里的风景。',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: Color(0xFF8A94A0),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 88,
            height: 88,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFD6E4F0)),
                  ),
                  padding: const EdgeInsets.all(8),
                  child: const CustomPaint(
                    size: Size.square(72),
                    painter: _QrPlaceholderPainter(),
                  ),
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AnnualJourneyPage._blueDeep,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'SCAN',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QrPlaceholderPainter extends CustomPainter {
  const _QrPlaceholderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = const Color(0xFF1A3A5C);
    const int cells = 11;
    final double cell = size.width / cells;
    final math.Random rng = math.Random(26);

    void drawFinder(double ox, double oy) {
      canvas.drawRect(Rect.fromLTWH(ox, oy, cell * 3, cell * 3), paint);
      canvas.drawRect(
        Rect.fromLTWH(ox + cell * 0.55, oy + cell * 0.55, cell * 1.9, cell * 1.9),
        Paint()..color = Colors.white,
      );
      canvas.drawRect(
        Rect.fromLTWH(ox + cell, oy + cell, cell, cell),
        paint,
      );
    }

    drawFinder(0, 0);
    drawFinder(size.width - cell * 3, 0);
    drawFinder(0, size.height - cell * 3);

    for (int y = 0; y < cells; y++) {
      for (int x = 0; x < cells; x++) {
        final bool inFinder = (x < 4 && y < 4) ||
            (x > cells - 5 && y < 4) ||
            (x < 4 && y > cells - 5);
        if (inFinder) {
          continue;
        }
        if (rng.nextBool()) {
          canvas.drawRect(
            Rect.fromLTWH(x * cell, y * cell, cell * 0.92, cell * 0.92),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
