import 'package:flutter/material.dart';

import '../data/city_icon_assets.dart';
import '../data/city_recommend_catalog.dart';
import '../models/travel_city.dart';
import '../services/ai_city_recommend_api.dart';
import '../services/city_recommend_service.dart';
import '../services/location_service.dart';
import '../utils/auth_gate.dart';
import '../widgets/app_dialogs.dart';

/// AI 推荐详情：推荐理由 / 概览 / 最佳季节。
class AiCityRecommendDetailPage extends StatefulWidget {
  const AiCityRecommendDetailPage({
    super.key,
    required this.recommendation,
    required this.visited,
    required this.wishlist,
    this.siblings = const <CityRecommendation>[],
  });

  final CityRecommendation recommendation;
  final List<TravelCity> visited;
  final List<TravelCity> wishlist;
  final List<CityRecommendation> siblings;

  static const Color navy = AppTheme.primary;
  static const Color primary = AppTheme.primary;
  static const Color muted = Color(0xFF8A94A0);
  static const Color pageBg = Color(0xFFF5F7FA);
  static const Color tagBg = AppTheme.primarySoft;

  @override
  State<AiCityRecommendDetailPage> createState() =>
      _AiCityRecommendDetailPageState();
}

class _AiCityRecommendDetailPageState extends State<AiCityRecommendDetailPage> {
  late CityRecommendation _item;
  bool _saving = false;
  bool _swapping = false;
  bool _added = false;

  @override
  void initState() {
    super.initState();
    _item = widget.recommendation;
    _added = _isInWishlist(_item.cityName) || _item.fromWishlist;
  }

  bool _isInWishlist(String cityName) {
    final TravelCity? existing = LocationService.instance.findByName(
      cityName,
      status: 'wishlist',
    );
    return existing != null;
  }

  Future<void> _swap() async {
    if (_swapping) {
      return;
    }
    setState(() => _swapping = true);
    try {
      final CityRecommendation? next =
          await AiCityRecommendApi.instance.replaceSlot(
        slot: _item.slot,
        current: <CityRecommendation>[
          ...widget.siblings
              .where((CityRecommendation e) => e.cityName != _item.cityName),
          _item,
        ],
        visited: widget.visited,
        wishlist: widget.wishlist,
      );
      if (!mounted) {
        return;
      }
      if (next == null) {
        AppDialogs.tip(context, '暂时没有更多可替换的城市');
        return;
      }
      setState(() {
        _item = next;
        _added = _isInWishlist(next.cityName) || next.fromWishlist;
      });
    } finally {
      if (mounted) {
        setState(() => _swapping = false);
      }
    }
  }

  CityRecommendation get _resultItem {
    if (!_added || _item.fromWishlist) {
      return _item;
    }
    return CityRecommendation(
      profile: _item.profile,
      slot: _item.slot,
      matchPercent: _item.matchPercent,
      headline: _item.headline,
      subtitle: _item.subtitle,
      bottomTag: _item.bottomTag,
      reasonSpans: _item.reasonSpans,
      fromWishlist: true,
      matchedThemes: _item.matchedThemes,
      visitedRefs: _item.visitedRefs,
    );
  }

  Future<void> _addToPlan() async {
    if (_saving || _added) {
      return;
    }
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    setState(() => _saving = true);
    try {
      if (_isInWishlist(_item.profile.name)) {
        if (!mounted) {
          return;
        }
        setState(() => _added = true);
        AppDialogs.tip(context, '「${_item.profile.name}」已在想去清单');
        return;
      }
      await LocationService.instance.create(
        name: _item.profile.name,
        coordinate: _item.profile.coordinate,
        status: 'wishlist',
        adcodePrefix: _item.profile.adcodePrefix,
      );
      if (!mounted) {
        return;
      }
      setState(() => _added = true);
      AppDialogs.tip(context, '已成功加入想去清单');
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, e.message);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final RecommendCityProfile p = _item.profile;
    final String? icon = cityIconAssetPathForName(_item.cityName);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          return;
        }
        Navigator.of(context).pop(_resultItem);
      },
      child: Scaffold(
      backgroundColor: AiCityRecommendDetailPage.pageBg,
      body: Column(
        children: <Widget>[
          Expanded(
            child: CustomScrollView(
              slivers: <Widget>[
                SliverAppBar(
                  pinned: true,
                  backgroundColor: AiCityRecommendDetailPage.pageBg,
                  surfaceTintColor: Colors.transparent,
                  leading: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Center(
                      child: Material(
                        color: Colors.white,
                        shape: const CircleBorder(),
                        elevation: 0.5,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.of(context).pop(_resultItem),
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  title: const Text(
                    'AI 推荐',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AiCityRecommendDetailPage.navy,
                    ),
                  ),
                  centerTitle: true,
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    child: Column(
                      children: <Widget>[
                        _HeroCard(
                          cityName: _item.cityName,
                          tagline: p.tagline,
                          matchPercent: _item.matchPercent,
                          themes: p.themes.take(2).toList(),
                          imageAsset: icon,
                        ),
                        const SizedBox(height: 14),
                        _SectionCard(
                          title: '推荐理由',
                          titleIcon: Icons.auto_awesome,
                          child: _ReasonText(spans: _item.reasonSpans),
                        ),
                        const SizedBox(height: 12),
                        _SectionCard(
                          title: '旅行概览',
                          child: Column(
                            children: <Widget>[
                              _OverviewRow(
                                icon: Icons.schedule_rounded,
                                value: '${p.minDays}-${p.maxDays} 天',
                                desc: '建议深度体验的游玩时长',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _SectionCard(
                          title: '最佳季节',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text.rich(
                                TextSpan(
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF1A1C1E),
                                  ),
                                  children: <InlineSpan>[
                                    TextSpan(text: _seasonStartLabel(p.bestMonths)),
                                    const TextSpan(
                                      text: ' 至 ',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                        color: AiCityRecommendDetailPage.muted,
                                      ),
                                    ),
                                    TextSpan(
                                      text: _seasonEndLabel(p.bestMonths),
                                      style: const TextStyle(fontSize: 18),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                p.seasonNote ?? '该时段气候与人流更友好，体验更舒适。',
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.45,
                                  color: AiCityRecommendDetailPage.muted,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: <Widget>[
                                  for (final String tag in (p.seasonTags.isEmpty
                                      ? const <String>['气候适宜', '出行友好']
                                      : p.seasonTags))
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AiCityRecommendDetailPage.tagBg,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        tag,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color:
                                              AiCityRecommendDetailPage.primary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _swapping ? null : _swap,
                      icon: _swapping
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded),
                      label: Text(_swapping ? '更换中…' : '换一个'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AiCityRecommendDetailPage.primary,
                        side: const BorderSide(
                          color: AiCityRecommendDetailPage.primary,
                        ),
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: (_saving || _added) ? null : _addToPlan,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              _added
                                  ? Icons.check_rounded
                                  : Icons.add_location_alt_outlined,
                            ),
                      label: Text(
                        _saving
                            ? '加入中…'
                            : (_added ? '已添加' : '加入想去'),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: _added
                            ? const Color(0xFF8A94A0)
                            : AiCityRecommendDetailPage.primary,
                        disabledBackgroundColor: _added
                            ? const Color(0xFFB0B8C0)
                            : null,
                        foregroundColor: Colors.white,
                        disabledForegroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
    );
  }

  String _seasonStartLabel(List<int> months) {
    if (months.isEmpty) {
      return '全年';
    }
    final List<int> sorted = List<int>.of(months)..sort();
    if (sorted.first <= 4 && sorted.last >= 10) {
      return '${sorted.where((int m) => m >= 7).first}月';
    }
    return '${sorted.first}月';
  }

  String _seasonEndLabel(List<int> months) {
    if (months.isEmpty) {
      return '全年';
    }
    final List<int> sorted = List<int>.of(months)..sort();
    if (sorted.first <= 4 && sorted.last >= 10) {
      return '次年 ${sorted.where((int m) => m <= 6).last}月';
    }
    return '${sorted.last}月';
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.cityName,
    required this.tagline,
    required this.matchPercent,
    required this.themes,
    this.imageAsset,
  });

  final String cityName;
  final String tagline;
  final int matchPercent;
  final List<String> themes;
  final String? imageAsset;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        height: 260,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (imageAsset != null)
              Image.asset(imageAsset!, fit: BoxFit.cover)
            else
              const ColoredBox(color: Color(0xFF4B5563)),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0x33000000),
                    Color(0x00000000),
                    Color(0x99000000),
                  ],
                  stops: <double>[0, 0.4, 1],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AiCityRecommendDetailPage.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$matchPercent% 契合度',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final String t in themes)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            t,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    cityName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      tagline,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
    this.titleIcon,
  });

  final String title;
  final Widget child;
  final IconData? titleIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (titleIcon != null) ...<Widget>[
                Icon(titleIcon, size: 18, color: AiCityRecommendDetailPage.primary),
                const SizedBox(width: 6),
              ],
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1A1C1E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _OverviewRow extends StatelessWidget {
  const _OverviewRow({
    required this.icon,
    required this.value,
    required this.desc,
  });

  final IconData icon;
  final String value;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, color: AiCityRecommendDetailPage.primary, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1A1C1E),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                desc,
                style: const TextStyle(
                  fontSize: 13,
                  color: AiCityRecommendDetailPage.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReasonText extends StatelessWidget {
  const _ReasonText({required this.spans});

  final List<RecommendReasonSpan> spans;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: const TextStyle(
          fontSize: 14,
          height: 1.55,
          color: Color(0xFF2A2F35),
        ),
        children: <InlineSpan>[
          for (final RecommendReasonSpan s in spans)
            TextSpan(
              text: s.text,
              style: s.emphasis
                  ? const TextStyle(
                      color: AiCityRecommendDetailPage.primary,
                      fontWeight: FontWeight.w700,
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}
