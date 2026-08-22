import 'package:flutter/material.dart';

import '../data/city_icon_assets.dart';
import '../data/city_name_utils.dart';
import '../data/city_recommend_catalog.dart';
import '../models/travel_city.dart';
import '../services/amap_city_guide_service.dart';
import '../widgets/app_dialogs.dart';

/// 地图点选城市后的城市详情页（介绍 + 景点 + 打卡/想去）。
class CityInfoPage extends StatefulWidget {
  const CityInfoPage({
    super.key,
    required this.city,
    required this.isVisited,
    required this.inWishlist,
    required this.onPrimary,
    required this.onWishlist,
  });

  final TravelCity city;
  final bool isVisited;
  final bool inWishlist;
  final Future<void> Function() onPrimary;
  final Future<bool> Function() onWishlist;

  static Future<void> open(
    BuildContext context, {
    required TravelCity city,
    required bool isVisited,
    required bool inWishlist,
    required Future<void> Function() onPrimary,
    required Future<bool> Function() onWishlist,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CityInfoPage(
          city: city,
          isVisited: isVisited,
          inWishlist: inWishlist,
          onPrimary: onPrimary,
          onWishlist: onWishlist,
        ),
      ),
    );
  }

  @override
  State<CityInfoPage> createState() => _CityInfoPageState();
}

class _CityInfoPageState extends State<CityInfoPage> {
  static const Color _pageBg = Color(0xFFFFFBF2);

  late final Future<CityGuide> _guideFuture;
  late bool _inWishlist;
  bool _wishlistBusy = false;
  bool _primaryBusy = false;

  @override
  void initState() {
    super.initState();
    _inWishlist = widget.inWishlist;
    _guideFuture = isPlacePoiRecord(widget.city)
        ? AmapCityGuideService.fetchPlaceGuide(
            placeName: widget.city.name,
            location: widget.city.coordinate,
          )
        : AmapCityGuideService.fetchGuide(
            cityName: widget.city.name,
            location: widget.city.coordinate,
          );
  }

  Future<void> _handlePrimary() async {
    if (_primaryBusy) {
      return;
    }
    setState(() => _primaryBusy = true);
    try {
      Navigator.of(context).pop();
      await widget.onPrimary();
    } finally {
      if (mounted) {
        setState(() => _primaryBusy = false);
      }
    }
  }

  Future<void> _handleWishlist() async {
    if (_wishlistBusy) {
      return;
    }
    setState(() => _wishlistBusy = true);
    try {
      final bool ok = await widget.onWishlist();
      if (mounted && ok) {
        setState(() => _inWishlist = !_inWishlist);
      }
    } finally {
      if (mounted) {
        setState(() => _wishlistBusy = false);
      }
    }
  }

  String _subtitleFor(CityGuide guide) {
    for (final RecommendCityProfile p in kRecommendCityCatalog) {
      if (p.name == widget.city.name) {
        final String tag = p.tagline.trim();
        if (tag.isNotEmpty) {
          return tag.length > 18 ? '${tag.substring(0, 18)}…' : tag;
        }
      }
    }
    final String intro = guide.intro.trim();
    if (intro.isEmpty) {
      return '值得慢慢探索的下一站';
    }
    final int cut = intro.indexOf('。');
    final String first = cut > 0 ? intro.substring(0, cut) : intro;
    if (first.length <= 18) {
      return first;
    }
    return '${first.substring(0, 18)}…';
  }

  String? _heroNetworkUrl(CityGuide guide) {
    for (final CityAttraction a in guide.attractions) {
      final String? url = a.photoUrl;
      if (url != null && url.isNotEmpty) {
        return url;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final String? localHero = cityIconAssetPathForName(widget.city.name);

    return Scaffold(
      backgroundColor: _pageBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        ),
        title: Text(
          widget.city.name,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppTheme.title,
          ),
        ),
        centerTitle: true,
      ),
      body: FutureBuilder<CityGuide>(
        future: _guideFuture,
        builder: (BuildContext context, AsyncSnapshot<CityGuide> snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.accent),
            );
          }
          final CityGuide guide = snap.data ??
              CityGuide(
                cityName: widget.city.name,
                intro: isPlacePoiRecord(widget.city)
                    ? '${widget.city.name}是一处值得探索的目的地。'
                    : '${widget.city.name}是一座值得探索的城市。',
                attractions: const <CityAttraction>[],
              );
          final String subtitle = _subtitleFor(guide);
          final String? networkHero = _heroNetworkUrl(guide);
          final bool placeMode = isPlacePoiRecord(widget.city);

          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: <Widget>[
              _HeroBanner(
                cityName: widget.city.name,
                subtitle: subtitle,
                localAsset: localHero,
                networkUrl: networkHero,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _CityIntroCard(intro: guide.intro),
                    const SizedBox(height: 22),
                    Text(
                      placeMode ? '周边推荐' : '主要景点',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1A1C1E),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (guide.attractions.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          '暂时没有获取到景点信息，请检查网络或 Web 服务 Key。',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.subtitle,
                          ),
                        ),
                      )
                    else
                      _AttractionGrid(attractions: guide.attractions),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: Material(
        color: Colors.white,
        elevation: 10,
        shadowColor: const Color(0x1A000000),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottomInset),
          child: Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _wishlistBusy ? null : _handleWishlist,
                  icon: Icon(
                    _inWishlist
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 18,
                  ),
                  label: Text(_inWishlist ? '移出想去' : '加入想去'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.accent,
                    side: const BorderSide(color: AppTheme.accent, width: 1.4),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    minimumSize: const Size(0, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _primaryBusy ? null : _handlePrimary,
                  icon: Icon(
                    widget.isVisited
                        ? Icons.menu_book_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 18,
                  ),
                  label: Text(widget.isVisited ? '查看游记' : '打卡'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accent,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor:
                        AppTheme.accent.withValues(alpha: 0.5),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    minimumSize: const Size(0, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CityIntroCard extends StatelessWidget {
  const _CityIntroCard({required this.intro});

  final String intro;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '城市介绍',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1A1C1E),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            intro,
            style: const TextStyle(
              fontSize: 14,
              height: 1.65,
              color: Color(0xFF4B5563),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttractionGrid extends StatelessWidget {
  const _AttractionGrid({required this.attractions});

  final List<CityAttraction> attractions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double gap = 12;
        final double cardW = (constraints.maxWidth - gap) / 2;
        final List<Widget> left = <Widget>[];
        final List<Widget> right = <Widget>[];
        for (int i = 0; i < attractions.length; i++) {
          final Widget card = SizedBox(
            width: cardW,
            child: _AttractionCard(attractions[i]),
          );
          if (i.isEven) {
            left.add(card);
            if (i + 2 < attractions.length || i + 1 < attractions.length) {
              left.add(const SizedBox(height: gap));
            }
          } else {
            right.add(card);
            if (i + 2 < attractions.length) {
              right.add(const SizedBox(height: gap));
            }
          }
        }
        // 去掉末尾多余间距
        if (left.isNotEmpty && left.last is SizedBox) {
          left.removeLast();
        }
        if (right.isNotEmpty && right.last is SizedBox) {
          right.removeLast();
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: Column(children: left)),
            const SizedBox(width: gap),
            Expanded(child: Column(children: right)),
          ],
        );
      },
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({
    required this.cityName,
    required this.subtitle,
    this.localAsset,
    this.networkUrl,
  });

  final String cityName;
  final String subtitle;
  final String? localAsset;
  final String? networkUrl;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 10,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          _heroImage(),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0x00000000),
                  Color(0x66000000),
                ],
                stops: <double>[0.45, 1],
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  cityName,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroImage() {
    if (localAsset != null) {
      return Image.asset(
        localAsset!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _networkOrFallback(),
      );
    }
    return _networkOrFallback();
  }

  Widget _networkOrFallback() {
    if (networkUrl != null) {
      return Image.network(
        networkUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }
    return _fallback();
  }

  Widget _fallback() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFFE8D5A3),
            Color(0xFFC9A84C),
          ],
        ),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.landscape_rounded,
        size: 56,
        color: Colors.white70,
      ),
    );
  }
}

class _AttractionCard extends StatelessWidget {
  const _AttractionCard(this.attraction);

  final CityAttraction attraction;

  @override
  Widget build(BuildContext context) {
    final List<String> meta = <String>[
      if (attraction.districtName != null &&
          attraction.districtName!.trim().isNotEmpty)
        attraction.districtName!.trim(),
      if (attraction.type != null && attraction.type!.trim().isNotEmpty)
        attraction.type!.trim(),
    ];
    final String? rating = attraction.rating?.trim();
    final bool hasRating = rating != null && rating.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8E4DC)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                _thumb(),
                if (hasRating)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            Icons.star_rounded,
                            size: 13,
                            color: AppTheme.accent,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            rating,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1A1C1E),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  attraction.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.title,
                    height: 1.25,
                  ),
                ),
                if (meta.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 5),
                  Text(
                    meta.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ],
                if (attraction.address != null &&
                    attraction.address!.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    attraction.address!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.35,
                      color: Color(0xFF9AA3AD),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _thumb() {
    if (attraction.photoUrl == null || attraction.photoUrl!.isEmpty) {
      return Container(
        color: const Color(0xFFF0E6D2),
        alignment: Alignment.center,
        child: const Icon(
          Icons.photo_outlined,
          color: AppTheme.subtitle,
          size: 28,
        ),
      );
    }
    return Image.network(
      attraction.photoUrl!,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) {
        return Container(
          color: const Color(0xFFF0E6D2),
          alignment: Alignment.center,
          child: const Icon(
            Icons.broken_image_outlined,
            color: AppTheme.subtitle,
            size: 26,
          ),
        );
      },
      loadingBuilder: (
        BuildContext context,
        Widget child,
        ImageChunkEvent? progress,
      ) {
        if (progress == null) {
          return child;
        }
        return Container(
          color: const Color(0xFFF0E6D2),
          alignment: Alignment.center,
          child: const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppTheme.accent,
            ),
          ),
        );
      },
    );
  }
}
