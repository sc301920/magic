import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/city_icon_assets.dart';
import '../models/travel_city.dart';
import '../services/ai_city_recommend_api.dart';
import '../services/city_recommend_service.dart';
import '../services/location_service.dart';
import '../utils/auth_gate.dart';
import '../widgets/ai_recommend_loading.dart';
import '../widgets/app_dialogs.dart';
import 'ai_city_recommend_detail_page.dart';

/// AI 推荐下一站：三推荐位列表（DeepSeek-V4-Flash）。
class AiCityRecommendPage extends StatefulWidget {
  const AiCityRecommendPage({
    super.key,
    required this.visited,
    required this.wishlist,
    this.onFocusCity,
  });

  final List<TravelCity> visited;
  final List<TravelCity> wishlist;
  final ValueChanged<TravelCity>? onFocusCity;

  static const Color navy = AppTheme.primary;
  static const Color primary = AppTheme.primary;
  static const Color muted = Color(0xFF8A94A0);
  static const Color pageBg = Color(0xFFF5F7FA);
  static const Color tagBg = AppTheme.primarySoft;
  static const Color matchBg = Color(0xFFFFE8E4);
  static const Color matchFg = Color(0xFFC45C4A);

  @override
  State<AiCityRecommendPage> createState() => _AiCityRecommendPageState();
}

class _AiCityRecommendPageState extends State<AiCityRecommendPage> {
  List<CityRecommendation> _items = <CityRecommendation>[];
  bool _loading = true;
  bool _usedFallback = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _usedFallback = false;
    });
    final List<CityRecommendation> localFallback =
        const CityRecommendService().recommend(
      visited: widget.visited,
      wishlist: widget.wishlist,
    );
    try {
      final AiRecommendResult result =
          await AiCityRecommendApi.instance.recommend(
        visited: widget.visited,
        wishlist: widget.wishlist,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _items = result.items;
        _loading = false;
        _usedFallback = !result.fromAi;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _items = localFallback;
        _loading = false;
        _usedFallback = true;
      });
    }
  }

  Future<void> _openDetail(CityRecommendation item, int index) async {
    final CityRecommendation? updated =
        await Navigator.of(context).push<CityRecommendation>(
      MaterialPageRoute<CityRecommendation>(
        builder: (_) => AiCityRecommendDetailPage(
          recommendation: item,
          visited: widget.visited,
          wishlist: widget.wishlist,
          siblings: _items,
        ),
      ),
    );
    if (!mounted) {
      return;
    }
    if (updated != null) {
      setState(() {
        _items = List<CityRecommendation>.of(_items)..[index] = updated;
      });
    }
  }

  Future<void> _addToPlan(CityRecommendation item) async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    final TravelCity? existing = LocationService.instance.findByName(
      item.profile.name,
      status: 'wishlist',
    );
    if (existing != null) {
      AppDialogs.tip(context, '「${item.profile.name}」已在想去清单');
      return;
    }
    try {
      await LocationService.instance.create(
        name: item.profile.name,
        coordinate: item.profile.coordinate,
        status: 'wishlist',
        adcodePrefix: item.profile.adcodePrefix,
      );
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, '已加入想去「${item.profile.name}」');
    } on LocationException catch (e) {
      if (!mounted) {
        return;
      }
      AppDialogs.tip(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AiCityRecommendPage.pageBg,
      appBar: AppBar(
        backgroundColor: AiCityRecommendPage.pageBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
        ),
        title: const Text(
          'AI 推荐',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AiCityRecommendPage.navy,
          ),
        ),
        centerTitle: true,
        actions: <Widget>[
          IconButton(
            tooltip: '重新推荐',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const AiRecommendLoadingView(
              primary: AiCityRecommendPage.primary,
              navy: AiCityRecommendPage.navy,
              muted: AiCityRecommendPage.muted,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.auto_awesome,
                      color: AiCityRecommendPage.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'AI 推荐下一站',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1A1C1E),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8EEF4),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${_items.length} 推荐',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AiCityRecommendPage.muted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  widget.visited.isEmpty
                      ? '先从热门风格里挑一座，开启你的下一站。'
                      : '根据你的 ${widget.visited.length} 座城市足迹，由 AI 助手为你发现下一段旅程。',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AiCityRecommendPage.muted,
                    height: 1.4,
                  ),
                ),
                if (kDebugMode && _usedFallback) ...<Widget>[
                  const SizedBox(height: 12),
                  const Text(
                    'AI 暂不可用，已使用本地规则推荐。',
                    style: TextStyle(
                      fontSize: 12,
                      color: AiCityRecommendPage.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                if (_items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 48),
                    child: Center(
                      child: Text(
                        '暂时没有可推荐的城市，去点亮更多足迹后再来看看吧。',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  for (int i = 0; i < _items.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(height: 12),
                    _RecommendCard(
                      item: _items[i],
                      onTap: () => _openDetail(_items[i], i),
                      onAdd: () => _addToPlan(_items[i]),
                    ),
                  ],
              ],
            ),
    );
  }
}

class _RecommendCard extends StatelessWidget {
  const _RecommendCard({
    required this.item,
    required this.onTap,
    required this.onAdd,
  });

  final CityRecommendation item;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final String? icon = cityIconAssetPathForName(item.cityName);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      if (icon != null)
                        Image.asset(icon, fit: BoxFit.cover)
                      else
                        ColoredBox(
                          color: AiCityRecommendPage.tagBg,
                          child: Center(
                            child: Text(
                              item.cityName.isEmpty
                                  ? '?'
                                  : item.cityName.substring(0, 1),
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: AiCityRecommendPage.primary,
                              ),
                            ),
                          ),
                        ),
                      if (item.fromWishlist)
                        const Positioned(
                          right: 6,
                          top: 6,
                          child: Icon(
                            Icons.bookmark_rounded,
                            size: 20,
                            color: AiCityRecommendPage.primary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            item.headline,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1A1C1E),
                              height: 1.25,
                            ),
                          ),
                        ),
                        if (item.slot == RecommendSlot.bestNow) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AiCityRecommendPage.matchBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${item.matchPercent}% 匹配',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AiCityRecommendPage.matchFg,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: AiCityRecommendPage.muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AiCityRecommendPage.tagBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            item.bottomTag,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AiCityRecommendPage.primary,
                            ),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: '加入想去',
                          onPressed: onAdd,
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.add_location_alt_outlined,
                            color: AiCityRecommendPage.primary,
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
    );
  }
}
