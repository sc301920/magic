import 'package:flutter/material.dart';

import '../data/city_icon_assets.dart';
import '../data/city_recommend_catalog.dart';
import '../models/travel_city.dart';
import '../services/ai_city_recommend_api.dart';
import '../services/city_recommend_service.dart';
import '../services/location_service.dart';
import '../utils/auth_gate.dart';
import '../widgets/app_dialogs.dart';

/// AI 推荐详情轮播：左右滑动切换，一次 3 个，不足时再拉不重复的一批。
class AiCityRecommendDetailPage extends StatefulWidget {
  const AiCityRecommendDetailPage({
    super.key,
    required this.recommendations,
    required this.visited,
    required this.wishlist,
  });

  final List<CityRecommendation> recommendations;
  final List<TravelCity> visited;
  final List<TravelCity> wishlist;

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
  late final PageController _pageController;
  late List<CityRecommendation> _items;
  late final Set<String> _addedNames;
  int _index = 0;
  bool _saving = false;
  bool _swapping = false;

  @override
  void initState() {
    super.initState();
    _items = List<CityRecommendation>.of(widget.recommendations);
    _pageController = PageController();
    _addedNames = <String>{
      for (final CityRecommendation item in _items)
        if (item.fromWishlist || _isInWishlist(item.cityName)) item.cityName,
    };
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  CityRecommendation get _current => _items[_index];

  bool get _currentAdded => _addedNames.contains(_current.cityName);

  bool _isInWishlist(String cityName) {
    final TravelCity? existing = LocationService.instance.findByName(
      cityName,
      status: 'wishlist',
    );
    return existing != null;
  }

  Future<void> _goPrev() async {
    if (_swapping || _index <= 0) {
      return;
    }
    await _pageController.animateToPage(
      _index - 1,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _goNext() async {
    if (_swapping || _items.isEmpty) {
      return;
    }
    if (_index < _items.length - 1) {
      await _pageController.animateToPage(
        _index + 1,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    setState(() => _swapping = true);
    try {
      final Set<String> exclude = _items
          .map((CityRecommendation e) => e.cityName)
          .toSet();
      final AiRecommendResult result =
          await AiCityRecommendApi.instance.recommend(
        visited: widget.visited,
        wishlist: widget.wishlist,
        excludeNames: exclude,
      );
      if (!mounted) {
        return;
      }
      final List<CityRecommendation> fresh = result.items
          .where((CityRecommendation e) => !exclude.contains(e.cityName))
          .take(3)
          .toList();
      if (fresh.isEmpty) {
        AppDialogs.tip(context, '暂时没有更多可推荐的城市');
        return;
      }
      setState(() {
        _items = <CityRecommendation>[..._items, ...fresh];
        for (final CityRecommendation item in fresh) {
          if (item.fromWishlist || _isInWishlist(item.cityName)) {
            _addedNames.add(item.cityName);
          }
        }
      });
      await Future<void>.delayed(const Duration(milliseconds: 16));
      if (!mounted) {
        return;
      }
      await _pageController.animateToPage(
        _index + 1,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } finally {
      if (mounted) {
        setState(() => _swapping = false);
      }
    }
  }

  Future<void> _addToPlan() async {
    if (_saving || _currentAdded) {
      return;
    }
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    final CityRecommendation item = _current;
    setState(() => _saving = true);
    try {
      if (_isInWishlist(item.profile.name)) {
        if (!mounted) {
          return;
        }
        setState(() => _addedNames.add(item.cityName));
        AppDialogs.tip(context, '「${item.profile.name}」已在想去清单');
        return;
      }
      await LocationService.instance.create(
        name: item.profile.name,
        coordinate: item.profile.coordinate,
        status: 'wishlist',
        adcodePrefix: item.profile.adcodePrefix,
      );
      if (!mounted) {
        return;
      }
      setState(() => _addedNames.add(item.cityName));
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
    return Scaffold(
      backgroundColor: AiCityRecommendDetailPage.pageBg,
      body: Column(
        children: <Widget>[
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _items.length,
              onPageChanged: (int i) {
                setState(() => _index = i);
              },
              itemBuilder: (BuildContext context, int index) {
                return _RecommendDetailScroll(
                  item: _items[index],
                  onBack: () => Navigator.of(context).maybePop(),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: <Widget>[
                  _NavArrowButton(
                    icon: Icons.chevron_left_rounded,
                    enabled: !_swapping && _index > 0,
                    onPressed: _goPrev,
                  ),
                  const SizedBox(width: 8),
                  _NavArrowButton(
                    icon: Icons.chevron_right_rounded,
                    enabled: !_swapping,
                    loading: _swapping,
                    onPressed: _goNext,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed:
                          (_saving || _currentAdded) ? null : _addToPlan,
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
                              _currentAdded
                                  ? Icons.check_rounded
                                  : Icons.add_location_alt_outlined,
                            ),
                      label: Text(
                        _saving
                            ? '加入中…'
                            : (_currentAdded ? '已添加' : '加入想去'),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: _currentAdded
                            ? const Color(0xFF8A94A0)
                            : AppTheme.accent,
                        disabledBackgroundColor: _currentAdded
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
    );
  }
}

class _NavArrowButton extends StatelessWidget {
  const _NavArrowButton({
    required this.icon,
    required this.enabled,
    required this.onPressed,
    this.loading = false,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 50,
      height: 50,
      child: OutlinedButton(
        onPressed: enabled ? onPressed : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.accent,
          disabledForegroundColor: const Color(0xFFB0B8C0),
          side: BorderSide(
            color: enabled ? AppTheme.accent : const Color(0xFFD0D5DB),
          ),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
        child: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, size: 28),
      ),
    );
  }
}

class _RecommendDetailScroll extends StatelessWidget {
  const _RecommendDetailScroll({
    required this.item,
    required this.onBack,
  });

  final CityRecommendation item;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final RecommendCityProfile p = item.profile;
    final String? icon = cityIconAssetPathForName(item.cityName);

    return CustomScrollView(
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
                  onTap: onBack,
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
                  cityName: item.cityName,
                  tagline: p.tagline,
                  matchPercent: item.matchPercent,
                  themes: p.themes.take(2).toList(),
                  imageAsset: icon,
                ),
                const SizedBox(height: 14),
                _SectionCard(
                  title: '推荐理由',
                  titleIcon: Icons.auto_awesome,
                  child: _ReasonText(spans: item.reasonSpans),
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
                                  color: AiCityRecommendDetailPage.primary,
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
