import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:latlong2/latlong.dart';

import '../analytics/analytics_events.dart';
import '../analytics/analytics_service.dart';
import '../config/api_config.dart';
import '../map/china_geo.dart';
import '../models/city_achievement.dart';
import '../models/subscription_plan.dart';
import '../models/travel_city.dart';
import '../services/achievement_service.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/subscription_service.dart';
import '../utils/poster_export.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/ai_postcard_poster_panel.dart';
import '../widgets/magazine_travel_poster.dart';
import '../widgets/membership_badge.dart';
import '../widgets/polaroid_photo_card.dart';
import '../widgets/profile_avatar.dart';

/// 分享海报模板。
enum PosterTemplate {
  /// 杂志风（按照片数布局，默认推荐 5 张主图+四宫格）。
  magazine,

  /// 软木板记忆板（中央地图 + 宝丽来散落）。
  corkboard,

  /// AI 明信片（VIP 配额：原片 + 抽象记忆面板）。
  postcard,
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
  final GlobalKey<AiPostcardPosterPanelState> _postcardKey =
      GlobalKey<AiPostcardPosterPanelState>();
  bool _saving = false;
  late PosterTemplate _template;
  String? _coverPhotoId;

  @override
  void initState() {
    super.initState();
    _template = widget.initialTemplate;
    _coverPhotoId = _defaultCoverPhotoId(widget.photos);
  }

  static String? _defaultCoverPhotoId(List<LocationPhoto> photos) {
    if (photos.isEmpty) {
      return null;
    }
    final List<LocationPhoto> sorted = List<LocationPhoto>.of(photos)
      ..sort((LocationPhoto a, LocationPhoto b) =>
          a.sortOrder.compareTo(b.sortOrder));
    return sorted.first.id;
  }

  List<LocationPhoto> get _sortedPhotos {
    final List<LocationPhoto> sorted = List<LocationPhoto>.of(widget.photos)
      ..sort((LocationPhoto a, LocationPhoto b) =>
          a.sortOrder.compareTo(b.sortOrder));
    return sorted;
  }

  Future<void> _openCoverPhotoPicker() async {
    if (widget.photos.isEmpty) {
      return;
    }
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return _CoverPhotoSheet(
          photos: _sortedPhotos,
          selectedId: _coverPhotoId,
          imageHeaders: _imageHeaders,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _coverPhotoId = picked);
    }
  }

  Map<String, String> get _imageHeaders => <String, String>{
        if (widget.accessToken != null && widget.accessToken!.isNotEmpty)
          'Authorization': 'Bearer ${widget.accessToken}',
      };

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

  SubscriptionTier get _membershipTier =>
      SubscriptionService.instance.currentTier;

  Future<void> _savePoster() async {
    if (_saving) {
      return;
    }
    if (_template == PosterTemplate.postcard) {
      final AiPostcardPosterPanelState? panel = _postcardKey.currentState;
      if (panel == null || !panel.hasResult) {
        AppDialogs.tip(context, '请先生成明信片');
        return;
      }
      setState(() => _saving = true);
      try {
        await panel.saveResult();
        trackEvent(AnalyticsEvents.posterExport, <String, Object?>{
          'city': widget.cityName,
          'template': _template.name,
        });
      } finally {
        if (mounted) {
          setState(() => _saving = false);
        }
      }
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

  Future<void> _onPrimaryAction() async {
    if (_template == PosterTemplate.postcard) {
      final AiPostcardPosterPanelState? panel = _postcardKey.currentState;
      if (panel == null) {
        return;
      }
      if (panel.hasResult) {
        await _savePoster();
      } else {
        await panel.regenerate();
        if (mounted) {
          setState(() {});
        }
      }
      return;
    }
    await _savePoster();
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
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              _template == PosterTemplate.postcard ? 10 : 8,
            ),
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
                padding: EdgeInsets.fromLTRB(
                  16,
                  _template == PosterTemplate.postcard ? 4 : 0,
                  16,
                  16,
                ),
                child: SizedBox(
                  width: maxW,
                  child: _template == PosterTemplate.postcard
                      ? AiPostcardPosterPanel(
                          key: _postcardKey,
                          cityName: widget.cityName,
                          photos: _sortedPhotos,
                          imageHeaders: _imageHeaders,
                          maxWidth: maxW,
                          onStateChanged: () {
                            if (mounted) {
                              setState(() {});
                            }
                          },
                        )
                      : Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            RepaintBoundary(
                              key: _posterKey,
                              child: Container(
                                width: maxW,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  color: Colors.white,
                                  boxShadow: <BoxShadow>[
                                    BoxShadow(
                                      color: const Color(0xFF2D3436)
                                          .withOpacity(0.04),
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
                                        coverPhotoId: _coverPhotoId,
                                        companions: widget.companions,
                                        visitDate: widget.visitDate,
                                        imageHeaders: _imageHeaders,
                                        displayName: _displayName,
                                        avatarUrl:
                                            AuthService.instance.user?.avatarUrl,
                                        avatarBytes:
                                            AuthService.instance.avatarBytes,
                                        membershipTier: _membershipTier,
                                        achievementTitle: _achievement.shareTitle,
                                        achievementEyebrow:
                                            _achievement.shareEyebrow,
                                      )
                                    : _CorkboardPosterBody(
                                        cityName: widget.cityName,
                                        cityCoordinate: widget.cityCoordinate,
                                        dateRangeLabel: widget.dateRangeLabel,
                                        thought: widget.thought,
                                        photos: widget.photos,
                                        companions: widget.companions,
                                        imageHeaders: _imageHeaders,
                                        photoColors: photoColors,
                                        displayName: _displayName,
                                        avatarUrl:
                                            AuthService.instance.user?.avatarUrl,
                                        avatarBytes:
                                            AuthService.instance.avatarBytes,
                                        membershipTier: _membershipTier,
                                        achievementTitle: _achievement.shareTitle,
                                        achievementEyebrow:
                                            _achievement.shareEyebrow,
                                      ),
                              ),
                            ),
                            if (_template == PosterTemplate.magazine &&
                                widget.photos.isNotEmpty)
                              Positioned(
                                left: 12,
                                top: 12,
                                child: _CoverPhotoIconButton(
                                  onPressed: _openCoverPhotoPicker,
                                ),
                              ),
                          ],
                        ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saving ||
                          (_template == PosterTemplate.postcard &&
                              (_postcardKey.currentState?.isBusy ?? false))
                      ? null
                      : _onPrimaryAction,
                  style: AppDialogs.primaryButtonStyle.copyWith(
                    minimumSize: const WidgetStatePropertyAll<Size>(
                      Size.fromHeight(48),
                    ),
                  ),
                  icon: _saving ||
                          (_postcardKey.currentState?.isBusy ?? false)
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          _template == PosterTemplate.postcard &&
                                  !(_postcardKey.currentState?.hasResult ??
                                      false)
                              ? Icons.auto_awesome
                              : Icons.download_rounded,
                        ),
                  label: Text(
                    _saving
                        ? '处理中…'
                        : _template == PosterTemplate.postcard
                            ? (_postcardKey.currentState?.primaryLabel ??
                                '生成明信片')
                            : '保存到相册',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverPhotoIconButton extends StatelessWidget {
  const _CoverPhotoIconButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: const SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            Icons.photo_library_outlined,
            size: 20,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _CoverPhotoSheet extends StatelessWidget {
  const _CoverPhotoSheet({
    required this.photos,
    required this.selectedId,
    required this.imageHeaders,
  });

  final List<LocationPhoto> photos;
  final String? selectedId;
  final Map<String, String> imageHeaders;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD8DDE3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              '选择主图',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: TravelPosterPage._pOnBg,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '选中的照片将作为杂志风海报封面',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (BuildContext context, int index) {
                  final LocationPhoto photo = photos[index];
                  final bool selected = photo.id == selectedId;
                  final String url = ApiConfig.uri(photo.url).toString();
                  return GestureDetector(
                    onTap: () => Navigator.of(context).pop(photo.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 96,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? AppTheme.accent
                              : const Color(0xFFE0E4E8),
                          width: selected ? 2.5 : 1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          Image.network(
                            url,
                            headers: imageHeaders,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: Color(0xFFE8EAED),
                              child: Icon(Icons.image_outlined, size: 22),
                            ),
                          ),
                          if (selected)
                            const Align(
                              alignment: Alignment.bottomRight,
                              child: Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(
                                  Icons.check_circle,
                                  size: 18,
                                  color: AppTheme.accent,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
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
          Expanded(
            child: _TemplateChip(
              label: '明信片',
              selected: value == PosterTemplate.postcard,
              onTap: () => onChanged(PosterTemplate.postcard),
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

/// 软木板记忆板海报内容。
class _CorkboardPosterBody extends StatelessWidget {
  const _CorkboardPosterBody({
    required this.cityName,
    required this.cityCoordinate,
    required this.dateRangeLabel,
    required this.thought,
    required this.photos,
    required this.imageHeaders,
    required this.photoColors,
    this.companions = const <String>[],
    this.displayName = '旅人',
    this.avatarUrl,
    this.avatarBytes,
    this.membershipTier = SubscriptionTier.free,
    this.achievementTitle = '还在家里',
    this.achievementEyebrow = 'Lv.0',
  });

  final String cityName;
  final LatLng cityCoordinate;
  final String dateRangeLabel;
  final String thought;
  final List<LocationPhoto> photos;
  final Map<String, String> imageHeaders;
  final List<Color> photoColors;
  final List<String> companions;
  final String displayName;
  final String? avatarUrl;
  final Uint8List? avatarBytes;
  final SubscriptionTier membershipTier;
  final String achievementTitle;
  final String achievementEyebrow;

  @override
  Widget build(BuildContext context) {
    final String companionsLabel =
        companions.isEmpty ? '独行' : companions.join('、');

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
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.people_outline_rounded,
                      size: 15,
                      color: TravelPosterPage._pOutline,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        '同行人：$companionsLabel',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: TravelPosterPage._pOutline,
                        ),
                      ),
                    ),
                  ],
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
            padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
            child: Column(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 2,
                  color: TravelPosterPage._pPrimaryContainer,
                ),
                const SizedBox(height: 20),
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
                const SizedBox(height: 22),
                Row(
                  children: <Widget>[
                    Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        ProfileAvatar(
                          avatarUrl: avatarUrl,
                          displayName: displayName,
                          radius: 22,
                          imageBytes: avatarBytes,
                        ),
                        if (MembershipBadge.shouldShow(membershipTier))
                          Positioned(
                            bottom: -2,
                            right: -6,
                            child: MembershipBadge(
                              tier: membershipTier,
                              size: MembershipBadgeSize.small,
                            ),
                          ),
                      ],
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
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: TravelPosterPage._pOnBg,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$achievementEyebrow · $achievementTitle',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: TravelPosterPage._pOutline,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          '自游记',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: TravelPosterPage._pOnBg,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Travel Life Map',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: TravelPosterPage._pOutline,
                          ),
                        ),
                      ],
                    ),
                  ],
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

  @override
  Widget build(BuildContext context) {
    final List<LocationPhoto> journeyPhotos = List<LocationPhoto>.of(photos)
      ..sort((LocationPhoto a, LocationPhoto b) =>
          a.sortOrder.compareTo(b.sortOrder));
    final int shown = math.min(journeyPhotos.length, _photoSpecs.length);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        final Size s = Size(c.maxWidth, c.maxHeight);
        final Offset mapCenter = _mapCenter(s);
        final List<Offset> anchors = <Offset>[
          for (int i = 0; i < shown; i++)
            Offset(
              (_photoSpecs[i].l + _photoSpecs[i].wf / 2) * s.width,
              (_photoSpecs[i].t + _photoSpecs[i].hf / 2) * s.height,
            ),
        ];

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
              if (anchors.isNotEmpty)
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
              for (int i = 0; i < shown; i++)
                _boardPhoto(
                  s: s,
                  spec: _photoSpecs[i],
                  index: i,
                  photo: journeyPhotos[i],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _boardPhoto({
    required Size s,
    required ({double l, double t, double wf, double hf, int ci, double rotDeg})
        spec,
    required int index,
    required LocationPhoto photo,
  }) {
    final Color color = photoColors[spec.ci % photoColors.length];
    final String imageUrl = ApiConfig.uri(photo.url).toString();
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
    return ClipRRect(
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
    final Paint stroke = Paint()
      ..color = const Color(0xFF7A9AB8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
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
