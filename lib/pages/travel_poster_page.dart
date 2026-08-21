import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';

import '../analytics/analytics_events.dart';
import '../analytics/analytics_service.dart';
import '../config/api_config.dart';
import '../map/china_geo.dart';
import '../models/city_achievement.dart';
import '../models/travel_city.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../utils/poster_export.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/magazine_travel_poster.dart';
import '../widgets/polaroid_photo_card.dart';

/// 分享海报模板。
enum PosterTemplate {
  /// 杂志风（按照片数布局，默认推荐 5 张主图+四宫格）。
  magazine,

  /// 软木板记忆板（中央地图 + 宝丽来散落）。
  corkboard,
}

/// 旅行分享海报：支持杂志风 / 记忆板两套模板切换。
class TravelPosterPage extends StatefulWidget {
  const TravelPosterPage({
    super.key,
    required this.cityName,
    required this.cityCoordinate,
    required this.dateRangeLabel,
    required this.thought,
    this.photos = const <LocationPhoto>[],
    this.companions = const <String>[],
    this.visitDate,
    this.accessToken,
    this.initialTemplate = PosterTemplate.magazine,
  });

  final String cityName;
  final LatLng cityCoordinate;
  final String dateRangeLabel;
  final String thought;
  final List<LocationPhoto> photos;
  final List<String> companions;
  final DateTime? visitDate;
  final String? accessToken;
  final PosterTemplate initialTemplate;

  static const Color _pPrimary = AppTheme.primary;
  static const Color _pOnBg = Color(0xFF191C1D);
  static const Color _pOutline = Color(0xFF71787F);
  static const Color _pOnSurfaceVariant = Color(0xFF41474E);
  static const Color _pPrimaryContainer = AppTheme.primarySoft;
  static const Color _pSurfaceLow = Color(0xFFF3F4F5);

  @override
  State<TravelPosterPage> createState() => _TravelPosterPageState();
}

class _TravelPosterPageState extends State<TravelPosterPage> {
  final GlobalKey _posterKey = GlobalKey();
  bool _saving = false;
  late PosterTemplate _template;

  @override
  void initState() {
    super.initState();
    _template = widget.initialTemplate;
  }

  Map<String, String> get _imageHeaders => <String, String>{
        if (widget.accessToken != null && widget.accessToken!.isNotEmpty)
          'Authorization': 'Bearer ${widget.accessToken}',
      };

  String get _shareUrl {
    final String userId = AuthService.instance.user?.id ?? 'guest';
    return 'https://travel-album.example.com/share?ref=$userId&from=poster'
        '&city=${Uri.encodeComponent(widget.cityName)}';
  }

  CityAchievementProgress get _achievement {
    final int count = LocationService.instance.displayVisited.length;
    return resolveCityAchievement(count);
  }

  String get _displayName {
    final user = AuthService.instance.user;
    if (user == null) {
      return '旅人';
    }
    final String name = user.displayName.trim();
    return name.isEmpty ? '旅人' : name;
  }

  Future<void> _savePoster() async {
    if (_saving) {
      return;
    }
    setState(() {
      _saving = true;
    });
    try {
      final RenderRepaintBoundary? boundary = _posterKey.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('海报尚未渲染完成');
      }
      final ui.Image image = await boundary.toImage(pixelRatio: 3);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('无法生成图片数据');
      }
      final String message = await PosterExport.savePng(byteData.buffer.asUint8List());
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, message);
      trackEvent(AnalyticsEvents.posterExport, <String, Object?>{
        'city': widget.cityName,
        'template': _template.name,
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, '保存失败：$e');
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _sharePoster() async {
    if (_saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      final RenderRepaintBoundary? boundary = _posterKey.currentContext
          ?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('海报尚未渲染完成');
      }
      final ui.Image image = await boundary.toImage(pixelRatio: 3);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('无法生成图片数据');
      }
      final String userId = AuthService.instance.user?.id ?? 'guest';
      final String shareUrl = _shareUrl;
      await Share.shareXFiles(
        <XFile>[
          XFile.fromData(
            byteData.buffer.asUint8List(),
            name: 'travel_poster.png',
            mimeType: 'image/png',
          ),
        ],
        text: '我的旅行记忆 · $shareUrl',
        subject: '${widget.cityName} 旅行海报',
      );
      trackEvent(AnalyticsEvents.posterShare, <String, Object?>{
        'city': widget.cityName,
        'ref': userId,
        'template': _template.name,
      });
    } catch (e) {
      if (mounted) {
        AppDialogs.tip(context, '分享失败：$e');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double maxW = math.min(450, MediaQuery.sizeOf(context).width - 32);
    const List<Color> photoColors = <Color>[
      Color(0xFF7A9EB5),
      Color(0xFF9BB89C),
      Color(0xFFC9B8D9),
      Color(0xFFE8B4A0),
      Color(0xFFB8A9D4),
      Color(0xFF8DB8C4),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F9FA),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          '分享海报',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: TravelPosterPage._pOnBg,
          ),
        ),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _TemplateSwitcher(
              value: _template,
              onChanged: (PosterTemplate t) {
                setState(() => _template = t);
              },
            ),
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: RepaintBoundary(
                  key: _posterKey,
                  child: Container(
                    width: maxW,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      color: Colors.white,
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: const Color(0xFF2D3436).withOpacity(0.04),
                          blurRadius: 20,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _template == PosterTemplate.magazine
                        ? MagazineTravelPoster(
                            cityName: widget.cityName,
                            cityCoordinate: widget.cityCoordinate,
                            dateRangeLabel: widget.dateRangeLabel,
                            thought: widget.thought,
                            photos: widget.photos,
                            companions: widget.companions,
                            visitDate: widget.visitDate,
                            imageHeaders: _imageHeaders,
                            displayName: _displayName,
                            avatarUrl: AuthService.instance.user?.avatarUrl,
                            avatarBytes: AuthService.instance.avatarBytes,
                            achievementTitle: _achievement.shareTitle,
                            achievementEyebrow: _achievement.shareEyebrow,
                          )
                        : _CorkboardPosterBody(
                            cityName: widget.cityName,
                            cityCoordinate: widget.cityCoordinate,
                            dateRangeLabel: widget.dateRangeLabel,
                            thought: widget.thought,
                            photos: widget.photos,
                            imageHeaders: _imageHeaders,
                            photoColors: photoColors,
                          ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _saving ? null : _sharePoster,
                          icon: const Icon(Icons.share_rounded),
                          label: const Text('分享'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _savePoster,
                          style: AppDialogs.primaryButtonStyle.copyWith(
                            minimumSize: const WidgetStatePropertyAll<Size>(
                              Size.fromHeight(48),
                            ),
                          ),
                          icon: _saving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.download_rounded),
                          label: Text(_saving ? '处理中…' : '保存到相册'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TemplateSwitcher extends StatelessWidget {
  const _TemplateSwitcher({
    required this.value,
    required this.onChanged,
  });

  final PosterTemplate value;
  final ValueChanged<PosterTemplate> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF1F4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _TemplateChip(
              label: '杂志风',
              selected: value == PosterTemplate.magazine,
              onTap: () => onChanged(PosterTemplate.magazine),
            ),
          ),
          Expanded(
            child: _TemplateChip(
              label: '记忆板',
              selected: value == PosterTemplate.corkboard,
              onTap: () => onChanged(PosterTemplate.corkboard),
            ),
          ),
        ],
      ),
    );
  }
}

class _TemplateChip extends StatelessWidget {
  const _TemplateChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      elevation: selected ? 0.5 : 0,
      shadowColor: const Color(0x22000000),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? TravelPosterPage._pPrimary
                  : TravelPosterPage._pOutline,
            ),
          ),
        ),
      ),
    );
  }
}

/// 旧版软木板记忆板海报内容。
class _CorkboardPosterBody extends StatelessWidget {
  const _CorkboardPosterBody({
    required this.cityName,
    required this.cityCoordinate,
    required this.dateRangeLabel,
    required this.thought,
    required this.photos,
    required this.imageHeaders,
    required this.photoColors,
  });

  final String cityName;
  final LatLng cityCoordinate;
  final String dateRangeLabel;
  final String thought;
  final List<LocationPhoto> photos;
  final Map<String, String> imageHeaders;
  final List<Color> photoColors;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFFF8F9FA),
            Color(0xFFFFFFFF),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
            child: Column(
              children: <Widget>[
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.location_on_outlined,
                      size: 20,
                      color: TravelPosterPage._pPrimary,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'TRAVEL JOURNAL',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 2,
                        color: TravelPosterPage._pOutline,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '$cityName 之旅',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    letterSpacing: -0.5,
                    color: TravelPosterPage._pOnBg,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  dateRangeLabel,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: TravelPosterPage._pOutline,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: AspectRatio(
              aspectRatio: 1.05,
              child: _TravelMemoryBoard(
                cityName: cityName,
                cityCoordinate: cityCoordinate,
                photoColors: photoColors,
                photos: photos,
                imageHeaders: imageHeaders,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(40, 8, 40, 36),
            child: Column(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 2,
                  color: TravelPosterPage._pPrimaryContainer,
                ),
                const SizedBox(height: 24),
                Text(
                  thought.trim().isEmpty
                      ? '写下你的旅行随感…'
                      : '“${thought.trim().replaceAll('"', '')}”',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    height: 1.6,
                    color: TravelPosterPage._pOnSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 40),
                Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: TravelPosterPage._pSurfaceLow,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.auto_stories_outlined,
                            size: 14,
                            color: TravelPosterPage._pPrimary,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'TRAVEL NOTES',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: TravelPosterPage._pOutline,
                            ),
                          ),
                        ],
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

class _TravelMemoryBoard extends StatelessWidget {
  const _TravelMemoryBoard({
    required this.cityName,
    required this.cityCoordinate,
    required this.photoColors,
    required this.photos,
    required this.imageHeaders,
  });

  final String cityName;
  final LatLng cityCoordinate;
  final List<Color> photoColors;
  final List<LocationPhoto> photos;
  final Map<String, String> imageHeaders;

  /// 相对画布的分数位置：left、top、宽比例、高比例、颜色下标、旋转角。
  static const List<({double l, double t, double wf, double hf, int ci, double rotDeg})> _photoSpecs =
      <({double l, double t, double wf, double hf, int ci, double rotDeg})>[
    (l: 0.02, t: 0.05, wf: 0.20, hf: 0.24, ci: 0, rotDeg: -5),
    (l: 0.76, t: 0.04, wf: 0.21, hf: 0.25, ci: 1, rotDeg: 6),
    (l: 0.06, t: 0.64, wf: 0.19, hf: 0.23, ci: 2, rotDeg: 4),
    (l: 0.76, t: 0.58, wf: 0.19, hf: 0.23, ci: 3, rotDeg: -7),
    (l: 0.20, t: 0.02, wf: 0.17, hf: 0.21, ci: 4, rotDeg: 3),
    (l: 0.68, t: 0.74, wf: 0.18, hf: 0.22, ci: 5, rotDeg: -4),
    (l: 0.01, t: 0.36, wf: 0.17, hf: 0.21, ci: 0, rotDeg: 8),
    (l: 0.83, t: 0.30, wf: 0.18, hf: 0.21, ci: 1, rotDeg: -3),
  ];

  /// 中央地图区域（分数）
  static const double _mapL = 0.26;
  static const double _mapT = 0.20;
  static const double _mapWf = 0.48;
  static const double _mapHf = 0.52;

  static Offset _mapCenter(Size s) {
    return Offset(
      (_mapL + _mapWf / 2) * s.width,
      (_mapT + _mapHf / 2) * s.height,
    );
  }

  static List<Offset> _photoCenters(Size s) {
    return _photoSpecs
        .map(
          (({double l, double t, double wf, double hf, int ci, double rotDeg}) e) =>
              Offset(
            (e.l + e.wf / 2) * s.width,
            (e.t + e.hf / 2) * s.height,
          ),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final Size s = Size(c.maxWidth, c.maxHeight);
        final Offset mapCenter = _mapCenter(s);
        final List<Offset> anchors = _photoCenters(s);

        return ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: <Widget>[
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      Color(0xFFD4BC94),
                      Color(0xFFC4A574),
                      Color(0xFFA88960),
                      Color(0xFF8F7352),
                    ],
                    stops: <double>[0.0, 0.35, 0.72, 1.0],
                  ),
                ),
              ),
              CustomPaint(
                painter: _BoardStringsPainter(
                  mapCenter: mapCenter,
                  photoAnchors: anchors,
                ),
                size: s,
              ),
              Positioned(
                left: _mapL * s.width,
                top: _mapT * s.height,
                width: _mapWf * s.width,
                height: _mapHf * s.height,
                child: _PosterCityGeoMap(
                  cityName: cityName,
                  cityCoordinate: cityCoordinate,
                ),
              ),
              for (int i = 0; i < _photoSpecs.length; i++)
                _boardPhoto(
                  s: s,
                  spec: _photoSpecs[i],
                  index: i,
                  photo: i < photos.length ? photos[i] : null,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _boardPhoto({
    required Size s,
    required ({double l, double t, double wf, double hf, int ci, double rotDeg}) spec,
    required int index,
    required LocationPhoto? photo,
  }) {
    final Color color = photoColors[spec.ci % photoColors.length];
    final String? imageUrl = photo == null
        ? null
        : ApiConfig.uri(photo.url).toString();
    return Positioned(
      left: spec.l * s.width,
      top: spec.t * s.height,
      width: spec.wf * s.width,
      height: spec.hf * s.height,
      child: Transform.rotate(
        angle: spec.rotDeg * math.pi / 180,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: <Widget>[
            Positioned(
              top: -3,
              child: _PushPin(seed: index),
            ),
            Positioned.fill(
              top: 6,
              child: PolaroidPhotoCard(
                color: color,
                imageUrl: imageUrl,
                imageHeaders: imageHeaders,
                iconSize: math.min(26, spec.wf * s.width * 0.35),
                rotationSeed: color.value ^ (index * 97),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PushPin extends StatelessWidget {
  const _PushPin({required this.seed});

  final int seed;

  static const List<Color> _colors = <Color>[
    Color(0xFFE53935),
    Color(0xFF1E88E5),
    Color(0xFF43A047),
    Color(0xFFFDD835),
  ];

  @override
  Widget build(BuildContext context) {
    final Color c = _colors[seed.abs() % _colors.length];
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c,
        border: Border.all(color: const Color(0xFF5D4037), width: 0.8),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x44000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
    );
  }
}

class _BoardStringsPainter extends CustomPainter {
  _BoardStringsPainter({
    required this.mapCenter,
    required this.photoAnchors,
  });

  final Offset mapCenter;
  final List<Offset> photoAnchors;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = const Color(0xFF5D4037).withOpacity(0.42)
      ..strokeWidth = 1.15
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final Offset end in photoAnchors) {
      final Offset mid = Offset(
        (mapCenter.dx + end.dx) / 2 + (end.dy - mapCenter.dy) * 0.08,
        (mapCenter.dy + end.dy) / 2 - (end.dx - mapCenter.dx) * 0.06,
      );
      final ui.Path path = ui.Path()
        ..moveTo(mapCenter.dx, mapCenter.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BoardStringsPainter oldDelegate) {
    return oldDelegate.mapCenter != mapCenter ||
        oldDelegate.photoAnchors.length != photoAnchors.length;
  }
}

class _PosterCityGeoMap extends StatefulWidget {
  const _PosterCityGeoMap({
    required this.cityName,
    required this.cityCoordinate,
  });

  final String cityName;
  final LatLng cityCoordinate;

  @override
  State<_PosterCityGeoMap> createState() => _PosterCityGeoMapState();
}

class _PosterCityGeoMapState extends State<_PosterCityGeoMap> {
  late final Future<List<ChinaGeoRegion>> _regionsFuture;

  @override
  void initState() {
    super.initState();
    _regionsFuture = _loadRegions();
  }

  Future<List<ChinaGeoRegion>> _loadRegions() async {
    final List<ChinaGeoRegion> all = await ChinaGeoRepository.ensureLoaded();
    return pickChinaGeoRegionsForCityPoster(
      all: all,
      cityName: widget.cityName,
      coordinate: widget.cityCoordinate,
    );
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF5F0E6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE0D8CC), width: 2),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: FutureBuilder<List<ChinaGeoRegion>>(
          future: _regionsFuture,
          builder: (BuildContext context, AsyncSnapshot<List<ChinaGeoRegion>> snap) {
            if (snap.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '本地地图数据加载失败',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.red.shade800),
                  ),
                ),
              );
            }
            if (snap.connectionState != ConnectionState.done) {
              return const Center(
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
              );
            }
            final List<ChinaGeoRegion> regions = snap.data ?? <ChinaGeoRegion>[];
            final ({
              double minLng,
              double maxLng,
              double minLat,
              double maxLat,
            }) b = regions.isEmpty
                ? (
                    minLng: widget.cityCoordinate.longitude - 0.28,
                    maxLng: widget.cityCoordinate.longitude + 0.28,
                    minLat: widget.cityCoordinate.latitude - 0.22,
                    maxLat: widget.cityCoordinate.latitude + 0.22,
                  )
                : posterGeoBounds(
                    regions: regions,
                    marker: widget.cityCoordinate,
                    paddingFraction: 0.1,
                  );

            return LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                final Size sz = Size(c.maxWidth, c.maxHeight);
                final Offset pin = geoToScreen(
                  widget.cityCoordinate,
                  size: sz,
                  minLng: b.minLng,
                  maxLng: b.maxLng,
                  minLat: b.minLat,
                  maxLat: b.maxLat,
                );
                final Offset f1 = geoToScreen(
                  LatLng(
                    widget.cityCoordinate.latitude + 0.028,
                    widget.cityCoordinate.longitude - 0.032,
                  ),
                  size: sz,
                  minLng: b.minLng,
                  maxLng: b.maxLng,
                  minLat: b.minLat,
                  maxLat: b.maxLat,
                );
                final Offset f2 = geoToScreen(
                  LatLng(
                    widget.cityCoordinate.latitude - 0.022,
                    widget.cityCoordinate.longitude + 0.036,
                  ),
                  size: sz,
                  minLng: b.minLng,
                  maxLng: b.maxLng,
                  minLat: b.minLat,
                  maxLat: b.maxLat,
                );

                return Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    CustomPaint(
                      painter: _PosterCityGeoPainter(
                        regions: regions,
                        minLng: b.minLng,
                        maxLng: b.maxLng,
                        minLat: b.minLat,
                        maxLat: b.maxLat,
                      ),
                      size: sz,
                    ),
                    if (regions.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            '未匹配到「${widget.cityName}」的矢量边界\n已按坐标显示示意范围',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              color: Colors.brown.shade700,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: pin.dx - 19,
                      top: pin.dy - 36,
                      child: Icon(
                        Icons.location_on,
                        size: 38,
                        color: Colors.red.shade600,
                        shadows: const <Shadow>[
                          Shadow(
                            blurRadius: 4,
                            color: Color(0x66000000),
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: f1.dx - 11,
                      top: f1.dy - 11,
                      child: Transform.rotate(
                        angle: -0.55,
                        child: Icon(
                          Icons.flight,
                          size: 22,
                          color: Colors.blueGrey.shade600,
                        ),
                      ),
                    ),
                    Positioned(
                      left: f2.dx - 10,
                      top: f2.dy - 10,
                      child: Transform.rotate(
                        angle: 0.75,
                        child: Icon(
                          Icons.flight,
                          size: 20,
                          color: Colors.blueGrey.shade500,
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _PosterCityGeoPainter extends CustomPainter {
  _PosterCityGeoPainter({
    required this.regions,
    required this.minLng,
    required this.maxLng,
    required this.minLat,
    required this.maxLat,
  });

  final List<ChinaGeoRegion> regions;
  final double minLng;
  final double maxLng;
  final double minLat;
  final double maxLat;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paper = Paint()..color = const Color(0xFFF2EBDD);
    canvas.drawRect(Offset.zero & size, paper);

    final Paint fill = Paint()
      ..color = const Color(0xFFFFF8EC)
      ..style = PaintingStyle.fill;
    final Paint stroke = Paint()
      ..color = const Color(0xFF7A9AB8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeJoin = StrokeJoin.round;

    for (final ChinaGeoRegion r in regions) {
      if (r.points.length < 3) {
        continue;
      }
      final ui.Path path = ui.Path();
      bool first = true;
      for (final LatLng p in r.points) {
        final Offset o = geoToScreen(
          p,
          size: size,
          minLng: minLng,
          maxLng: maxLng,
          minLat: minLat,
          maxLat: maxLat,
        );
        if (first) {
          path.moveTo(o.dx, o.dy);
          first = false;
        } else {
          path.lineTo(o.dx, o.dy);
        }
      }
      path.close();
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _PosterCityGeoPainter oldDelegate) {
    return oldDelegate.minLng != minLng ||
        oldDelegate.maxLng != maxLng ||
        oldDelegate.minLat != minLat ||
        oldDelegate.maxLat != maxLat ||
        oldDelegate.regions.length != regions.length;
  }
}
