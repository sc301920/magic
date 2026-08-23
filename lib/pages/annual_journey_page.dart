import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../data/city_display_aliases.dart';
import '../models/city_achievement.dart';
import '../models/travel_city.dart';
import '../services/achievement_service.dart';
import '../services/auth_service.dart';
import '../utils/poster_export.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/city_word_cloud.dart';
import '../widgets/lit_china_map_preview.dart';
import '../widgets/profile_avatar.dart';

/// 年度旅程经行地展示模板。
enum AnnualJourneyTemplate {
  /// 双列编号列表。
  list,

  /// 词云。
  wordCloud,
}

/// 年度旅程分享页（对齐设计稿：成就卡 + 经行地）。
class AnnualJourneyPage extends StatefulWidget {
  const AnnualJourneyPage({
    super.key,
    required this.cities,
    this.year,
  });

  final List<TravelCity> cities;
  final int? year;

  static const Color _bg = Colors.white;
  static const Color _title = AppTheme.title;
  static const Color _muted = Color(0xFF9AA3AD);
  static const Color _blue = AppTheme.primary;
  static const Color _blueDeep = AppTheme.primary;
  static const Color _gold = Color(0xFFC9A227);

  /// 与足迹「旅行等级」卡一致的悬浮阴影。
  static const List<BoxShadow> cardShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x14000000),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  @override
  State<AnnualJourneyPage> createState() => _AnnualJourneyPageState();
}

class _AnnualJourneyPageState extends State<AnnualJourneyPage> {
  final GlobalKey _captureKey = GlobalKey();
  bool _saving = false;
  AnnualJourneyTemplate _template = AnnualJourneyTemplate.list;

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
      AppDialogs.tip(context, message.replaceFirst('海报', '年度旅程'));
    } catch (e) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, '保存失败：$e');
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
    final String displayName =
        AuthService.instance.user?.displayName?.trim().isNotEmpty == true
            ? AuthService.instance.user!.displayName!.trim()
            : '旅行者';
    final CityAchievementProgress achievement =
        resolveCityAchievement(uniqueCities.length);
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: _TemplateSwitcher(
                value: _template,
                onChanged: (AnnualJourneyTemplate t) {
                  setState(() => _template = t);
                },
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.zero,
                child: RepaintBoundary(
                  key: _captureKey,
                  child: ColoredBox(
                    color: AnnualJourneyPage._bg,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                      child: Column(
                        children: <Widget>[
                          _Header(
                            displayName: displayName,
                            year: reportYear,
                            avatarUrl:
                                AuthService.instance.user?.avatarUrl,
                          ),
                          const SizedBox(height: 20),
                          _AchievementCard(
                            progress: achievement,
                          ),
                          const SizedBox(height: 20),
                          _MapCard(cities: uniqueCities),
                          const SizedBox(height: 28),
                          _PlacesSection(
                            cities: uniqueCities,
                            template: _template,
                          ),
                          const SizedBox(height: 28),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Image.asset(
                                    'assets/app_icon.png',
                                    width: 22,
                                    height: 22,
                                    fit: BoxFit.cover,
                                    errorBuilder: (
                                      BuildContext context,
                                      Object error,
                                      StackTrace? stackTrace,
                                    ) {
                                      return Container(
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          color: AppTheme.accent,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        alignment: Alignment.center,
                                        child: const Icon(
                                          Icons.explore_outlined,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  '自游记',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                    color: AnnualJourneyPage._title,
                                    height: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + bottomInset),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: AnnualJourneyPage.cardShadow,
                ),
                child: FilledButton.icon(
                  onPressed: _saving ? null : _saveToAlbum,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accent,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFFBDBDBD),
                    minimumSize: const Size.fromHeight(52),
                    elevation: 0,
                    shadowColor: Colors.transparent,
                    shape: const StadiumBorder(),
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
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: AnnualJourneyPage.cardShadow,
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
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: <Widget>[
          Text(
            '${progress.shareEyebrow} · 足迹成就',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: accent,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            progress.shareTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AnnualJourneyPage._title,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: 28,
            height: 1.5,
            color: const Color(0xFFD0D5DB),
          ),
          const SizedBox(height: 12),
          Text(
            progress.shareDescription,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Color(0xFF8A94A0),
            ),
          ),
        ],
      ),
    );
  }

  /// 按等级家族取成就强调色（对齐设计稿青绿系）。
  static Color _accentForLevel(int level) {
    switch (achievementColorFamily(level)) {
      case ColorFamily.planet:
        return const Color(0xFF5B4FC7);
      case ColorFamily.gold:
        return AnnualJourneyPage._gold;
      case ColorFamily.starry:
        return const Color(0xFF4A5FBF);
      case ColorFamily.teal:
        return const Color(0xFF2F8F8A);
      case ColorFamily.sky:
        return const Color(0xFF3D7A9E);
    }
  }
}

class _MapCard extends StatelessWidget {
  const _MapCard({required this.cities});

  final List<TravelCity> cities;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: LitChinaMapPreview(cities: cities),
      ),
    );
  }
}

class _TemplateSwitcher extends StatelessWidget {
  const _TemplateSwitcher({
    required this.value,
    required this.onChanged,
  });

  final AnnualJourneyTemplate value;
  final ValueChanged<AnnualJourneyTemplate> onChanged;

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
              label: '列表',
              selected: value == AnnualJourneyTemplate.list,
              onTap: () => onChanged(AnnualJourneyTemplate.list),
            ),
          ),
          Expanded(
            child: _TemplateChip(
              label: '词云',
              selected: value == AnnualJourneyTemplate.wordCloud,
              onTap: () => onChanged(AnnualJourneyTemplate.wordCloud),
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
                  ? AppTheme.primary
                  : const Color(0xFF71787F),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlacesSection extends StatelessWidget {
  const _PlacesSection({
    required this.cities,
    required this.template,
  });

  final List<TravelCity> cities;
  final AnnualJourneyTemplate template;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        if (cities.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              '暂无经行城市',
              style: TextStyle(color: AnnualJourneyPage._muted),
            ),
          )
        else if (template == AnnualJourneyTemplate.wordCloud)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: CityWordCloud(cities: cities),
          )
        else
          _PlacesList(cities: cities),
      ],
    );
  }
}

class _PlacesList extends StatelessWidget {
  const _PlacesList({required this.cities});

  final List<TravelCity> cities;

  @override
  Widget build(BuildContext context) {
    final List<TravelCity> shown = cities.take(12).toList();
    final int mid = (shown.length / 2).ceil();
    final List<TravelCity> left = shown.take(mid).toList();
    final List<TravelCity> right = shown.skip(mid).toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(child: _CityColumn(cities: left, startIndex: 1)),
        const SizedBox(width: 16),
        Expanded(
          child: _CityColumn(cities: right, startIndex: left.length + 1),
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
    final String zh = kCityDisplayAliases[city.name] ?? city.name;
    final String no = index.toString().padLeft(2, '0');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Text(
          no,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFFB0B8C0),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            zh,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AnnualJourneyPage._title,
            ),
          ),
        ),
      ],
    );
  }
}
