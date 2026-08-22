import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:latlong2/latlong.dart';

import '../data/city_icon_assets.dart';
import '../data/city_name_utils.dart';
import '../models/travel_city.dart';
import '../services/amap_city_guide_service.dart';
import '../services/location_service.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/city_name_autocomplete_field.dart';

/// 「想去清单」底部弹层 / 首页 Tab 页（探探式卡片滑动浏览）。
class WishlistSheet extends StatefulWidget {
  const WishlistSheet({
    super.key,
    required this.cityNameOptions,
    required this.onFocusCity,
    required this.onRemoveCity,
    required this.onAddCity,
    this.onAiRecommend,
    this.embedded = false,
  });

  final List<String> cityNameOptions;
  final ValueChanged<TravelCity> onFocusCity;
  final Future<void> Function(TravelCity city) onRemoveCity;
  final Future<void> Function(String cityName) onAddCity;
  final VoidCallback? onAiRecommend;

  /// 作为首页底部 Tab 嵌入时使用全页布局。
  final bool embedded;

  static Future<void> show(
    BuildContext context, {
    required List<String> cityNameOptions,
    required ValueChanged<TravelCity> onFocusCity,
    required Future<void> Function(TravelCity city) onRemoveCity,
    required Future<void> Function(String cityName) onAddCity,
    VoidCallback? onAiRecommend,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.25),
      builder: (BuildContext ctx) {
        return WishlistSheet(
          cityNameOptions: cityNameOptions,
          onFocusCity: onFocusCity,
          onRemoveCity: onRemoveCity,
          onAddCity: onAddCity,
          onAiRecommend: onAiRecommend,
        );
      },
    );
  }

  @override
  State<WishlistSheet> createState() => _WishlistSheetState();
}

class _WishlistSheetState extends State<WishlistSheet> {
  static const Color _primary = AppTheme.primary;
  static const Color _titleColor = AppTheme.title;
  static const Color _subtitleColor = Color(0xFF6C737A);
  static const List<Color> _thumbColors = <Color>[
    Color(0xFFBDBDBD),
    Color(0xFFFFD6B0),
    Color(0xFFC8E6C9),
    Color(0xFFD1C4E9),
    Color(0xFFE0E0E0),
    Color(0xFFFFCCBC),
  ];

  final LocationService _locations = LocationService.instance;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  int _cardIndex = 0;

  @override
  void initState() {
    super.initState();
    _locations.addListener(_onLocationsChanged);
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _locations.removeListener(_onLocationsChanged);
    super.dispose();
  }

  void _onLocationsChanged() {
    if (!mounted) {
      return;
    }
    final int len = _visibleCities.length;
    setState(() {
      if (len == 0) {
        _cardIndex = 0;
      } else if (_cardIndex >= len) {
        _cardIndex = len - 1;
      }
    });
  }

  void _onSearchChanged() {
    final String next = _searchController.text.trim();
    if (next == _searchQuery) {
      return;
    }
    setState(() {
      _searchQuery = next;
      _cardIndex = 0;
    });
  }

  List<TravelCity> get _visibleCities {
    final List<TravelCity> source =
        List<TravelCity>.from(_locations.displayWishlist);
    if (_searchQuery.isEmpty) {
      return source;
    }
    return source
        .where(
          (TravelCity city) =>
              city.name.contains(_searchQuery) ||
              _provinceLabel(city.adcodePrefix).contains(_searchQuery),
        )
        .toList(growable: false);
  }

  Future<void> _promptAddCity() async {
    final TextEditingController controller = TextEditingController();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('添加想去'),
          content: Form(
            key: formKey,
            child: CityNameAutocompleteField(
              controller: controller,
              cityNames: widget.cityNameOptions,
              validator: (String? value) {
                if (value == null || value.trim().isEmpty) {
                  return '请输入或选择城市、县或具体地点';
                }
                return null;
              },
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() == true) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('添加'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await widget.onAddCity(controller.text.trim());
  }

  void _viewCityOnMap(TravelCity city) {
    if (!widget.embedded) {
      Navigator.pop(context);
    }
    widget.onFocusCity(city);
  }

  Future<void> _confirmRemoveCity(TravelCity city) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('移出想去'),
          content: Text('确定将「${city.name}」移出想去清单吗？'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('移出'),
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) {
      await widget.onRemoveCity(city);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<TravelCity> cities = _visibleCities;
    final bool hasWishlist = cities.isNotEmpty;
    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            widget.embedded ? 16 : 4,
            16,
            0,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          widget.embedded ? '心愿' : '想去清单',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: _titleColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${_locations.displayWishlist.length}座',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '左右滑动，翻看下一站',
                      style: TextStyle(
                        fontSize: 13,
                        color: _subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (widget.onAiRecommend != null) ...<Widget>[
                    _HeaderActionChip(
                      icon: Icons.auto_awesome,
                      label: 'AI 推荐',
                      onTap: widget.onAiRecommend!,
                    ),
                    const SizedBox(width: 8),
                  ],
                  _HeaderActionChip(
                    icon: Icons.add,
                    label: '添加',
                    onTap: _promptAddCity,
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            style: const TextStyle(
              fontSize: 14,
              color: _titleColor,
            ),
            decoration: InputDecoration(
              hintText: '搜索想去的城市',
              hintStyle: const TextStyle(
                fontSize: 14,
                color: Color(0xFF9AA3AB),
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 22,
                color: Color(0xFF9AA3AB),
              ),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: Color(0xFF9AA3AB),
                      ),
                    ),
              filled: true,
              fillColor: const Color(0xFFFAFBFC),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(color: Color(0xFFE8ECF0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(color: Color(0xFFE8ECF0)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(
                  color: AppTheme.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: !hasWishlist
              ? _WishlistEmptyState(onAddCity: _promptAddCity)
              : cities.isEmpty
                  ? const Center(
                      child: Text(
                        '没有匹配的城市',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF8A939C),
                        ),
                      ),
                    )
                  : _WishlistSwipeDeck(
                      cities: cities,
                      index: _cardIndex,
                      thumbColors: _thumbColors,
                      subtitleBuilder: _citySubtitle,
                      onIndexChanged: (int next) {
                        setState(() => _cardIndex = next);
                      },
                      onView: _viewCityOnMap,
                      onRemove: _confirmRemoveCity,
                    ),
        ),
      ],
    );

    if (widget.embedded) {
      return ColoredBox(
        color: const Color(0xFFF2F4F7),
        child: SafeArea(
          bottom: false,
          child: content,
        ),
      );
    }

    final double sheetHeight = MediaQuery.sizeOf(context).height * 0.75;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        Expanded(
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            behavior: HitTestBehavior.opaque,
            child: Container(color: Colors.transparent),
          ),
        ),
        GestureDetector(
          onTap: () {},
          child: Container(
            height: sheetHeight,
            decoration: const BoxDecoration(
              color: Color(0xFFF2F4F7),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Color(0x26000000),
                  blurRadius: 24,
                  offset: Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD0D4DA),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(child: content),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _citySubtitle(TravelCity city, int index, int total) {
    final String province = _provinceLabel(city.adcodePrefix);
    final DateTime? added = city.visitStartDate;
    final String agoLabel;
    if (added != null) {
      final int days = math.max(
        1,
        DateTime.now().difference(added).inDays,
      );
      agoLabel = days < 7
          ? '$days天前添加'
          : days < 30
              ? '${(days / 7).ceil()}周前添加'
              : days < 365
                  ? '${(days / 30).ceil()}个月前添加'
                  : '1年前添加';
    } else {
      final int daysAgo = math.max(1, (total - index) * 3);
      agoLabel = daysAgo < 7
          ? '$daysAgo天前添加'
          : daysAgo < 30
              ? '${(daysAgo / 7).ceil()}周前添加'
              : '1个月前添加';
    }
    if (province.isEmpty) {
      return agoLabel;
    }
    return '$province · $agoLabel';
  }

  static String _provinceLabel(String? adcodePrefix) {
    if (adcodePrefix == null || adcodePrefix.length < 2) {
      return '';
    }
    const Map<String, String> names = <String, String>{
      '11': '北京市',
      '12': '天津市',
      '13': '河北省',
      '14': '山西省',
      '15': '内蒙古',
      '21': '辽宁省',
      '22': '吉林省',
      '23': '黑龙江',
      '31': '上海市',
      '32': '江苏省',
      '33': '浙江省',
      '34': '安徽省',
      '35': '福建省',
      '36': '江西省',
      '37': '山东省',
      '41': '河南省',
      '42': '湖北省',
      '43': '湖南省',
      '44': '广东省',
      '45': '广西',
      '46': '海南省',
      '50': '重庆市',
      '51': '四川省',
      '52': '贵州省',
      '53': '云南省',
      '54': '西藏',
      '61': '陕西省',
      '62': '甘肃省',
      '63': '青海省',
      '64': '宁夏',
      '65': '新疆',
    };
    return names[adcodePrefix.substring(0, 2)] ?? '';
  }
}

class _HeaderActionChip extends StatelessWidget {
  const _HeaderActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(999),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 18,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 18, color: AppTheme.accent),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WishlistEmptyState extends StatelessWidget {
  const _WishlistEmptyState({
    required this.onAddCity,
  });

  final VoidCallback onAddCity;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.favorite_border_rounded,
                size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              '还没有想去城市',
              style: TextStyle(fontSize: 15, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAddCity,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('添加城市'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 探探式卡片堆：上图下文，左右滑动切换。
class _WishlistSwipeDeck extends StatefulWidget {
  const _WishlistSwipeDeck({
    required this.cities,
    required this.index,
    required this.thumbColors,
    required this.subtitleBuilder,
    required this.onIndexChanged,
    required this.onView,
    required this.onRemove,
  });

  final List<TravelCity> cities;
  final int index;
  final List<Color> thumbColors;
  final String Function(TravelCity city, int index, int total) subtitleBuilder;
  final ValueChanged<int> onIndexChanged;
  final ValueChanged<TravelCity> onView;
  final ValueChanged<TravelCity> onRemove;

  @override
  State<_WishlistSwipeDeck> createState() => _WishlistSwipeDeckState();
}

class _WishlistSwipeDeckState extends State<_WishlistSwipeDeck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Offset _dragOffset = Offset.zero;
  int? _pendingIndex;

  static const double _swipeThreshold = 110;
  static const double _maxRotation = 0.18;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        setState(() {
          _dragOffset = Offset(_controller.value, _dragOffset.dy * 0.92);
        });
      });
  }

  @override
  void didUpdateWidget(covariant _WishlistSwipeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index ||
        oldWidget.cities.length != widget.cities.length) {
      _dragOffset = Offset.zero;
      _controller.stop();
      _controller.value = 0;
      _pendingIndex = null;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPanStart(DragStartDetails details) {
    _controller.stop();
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      _dragOffset += details.delta;
    });
  }

  void _onPanEnd(DragEndDetails details) {
    final double vx = details.velocity.pixelsPerSecond.dx;
    final bool goNext =
        _dragOffset.dx <= -_swipeThreshold || vx <= -700;
    final bool goPrev = _dragOffset.dx >= _swipeThreshold || vx >= 700;

    if (!goNext && !goPrev) {
      _springBack();
      return;
    }

    final int len = widget.cities.length;
    final int nextIndex = goNext
        ? (widget.index + 1) % len
        : (widget.index - 1 + len) % len;
    final double direction = goNext ? -1.0 : 1.0;
    _flyOut(direction, nextIndex);
  }

  void _springBack() {
    _controller.value = _dragOffset.dx;
    final SpringSimulation sim = SpringSimulation(
      const SpringDescription(mass: 1, stiffness: 280, damping: 22),
      _dragOffset.dx,
      0,
      0,
    );
    _controller.animateWith(sim);
  }

  Future<void> _flyOut(double direction, int nextIndex) async {
    _pendingIndex = nextIndex;
    final double width = MediaQuery.sizeOf(context).width;
    final double endX = direction * (width * 1.35);
    final double startX = _dragOffset.dx;
    _controller.value = startX;
    await _controller.animateTo(
      endX,
      duration: Duration(
        milliseconds: (220 + (endX - startX).abs() / 8).clamp(180, 320).toInt(),
      ),
      curve: Curves.easeOutCubic,
    );
    if (!mounted) {
      return;
    }
    _dragOffset = Offset.zero;
    _controller.value = 0;
    final int? pending = _pendingIndex;
    _pendingIndex = null;
    if (pending != null) {
      widget.onIndexChanged(pending);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<TravelCity> cities = widget.cities;
    final int len = cities.length;
    final int current = widget.index.clamp(0, len - 1);
    final double progress =
        (_dragOffset.dx.abs() / _swipeThreshold).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 4, 22, 8),
      child: Column(
        children: <Widget>[
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                // 底部预留叠层露边，让后方卡片更明显。
                const double stackPeek = 28;
                final double cardW = constraints.maxWidth;
                final double cardH = math.min(
                  constraints.maxHeight - stackPeek - 8,
                  cardW * 1.32,
                );
                return Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: cardW,
                    height: cardH + stackPeek,
                    child: Stack(
                      alignment: Alignment.topCenter,
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        if (len > 2)
                          _backCard(
                            depth: 2,
                            width: cardW,
                            height: cardH,
                            progress: progress,
                            city: cities[(current + 2) % len],
                            colorIndex:
                                (current + 2) % widget.thumbColors.length,
                          ),
                        if (len > 1)
                          _backCard(
                            depth: 1,
                            width: cardW,
                            height: cardH,
                            progress: progress,
                            city: cities[(current + 1) % len],
                            colorIndex:
                                (current + 1) % widget.thumbColors.length,
                          ),
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: cardH,
                          child: GestureDetector(
                            onPanStart: _onPanStart,
                            onPanUpdate: _onPanUpdate,
                            onPanEnd: _onPanEnd,
                            onTap: () => widget.onView(cities[current]),
                            child: Transform.translate(
                              offset: _dragOffset,
                              child: Transform.rotate(
                                angle: (_dragOffset.dx / 420)
                                    .clamp(-_maxRotation, _maxRotation),
                                child: _WishlistSwipeCard(
                                  city: cities[current],
                                  thumbColor: widget.thumbColors[
                                      current % widget.thumbColors.length],
                                  subtitle: widget.subtitleBuilder(
                                    cities[current],
                                    current,
                                    len,
                                  ),
                                  onView: () =>
                                      widget.onView(cities[current]),
                                  onRemove: () =>
                                      widget.onRemove(cities[current]),
                                ),
                              ),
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
          const SizedBox(height: 10),
          Text(
            '${current + 1} / $len  ·  左右滑动切换',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF8A939C),
              letterSpacing: 0.3,
            ),
          ),
          // 避开底部打卡 FAB 遮挡
          const SizedBox(height: 36),
        ],
      ),
    );
  }

  Widget _backCard({
    required int depth,
    required double width,
    required double height,
    required double progress,
    required TravelCity city,
    required int colorIndex,
  }) {
    final double inset = depth * 16.0 - progress * 10;
    final double y = depth * 18.0 - progress * 12;
    final double scale = 1 - depth * 0.06 + progress * 0.04;
    return Positioned(
      top: y,
      left: inset.clamp(0, 36),
      right: inset.clamp(0, 36),
      child: Transform.scale(
        scale: scale,
        alignment: Alignment.topCenter,
        child: Opacity(
          opacity: depth == 1 ? 0.92 : 0.7,
          child: IgnorePointer(
            child: SizedBox(
              height: height,
              child: _WishlistSwipeCard(
                city: city,
                thumbColor: widget.thumbColors[colorIndex],
                subtitle: widget.subtitleBuilder(
                  city,
                  colorIndex,
                  widget.cities.length,
                ),
                onView: () {},
                onRemove: () {},
                interactive: false,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WishlistSwipeCard extends StatelessWidget {
  const _WishlistSwipeCard({
    required this.city,
    required this.thumbColor,
    required this.subtitle,
    required this.onView,
    required this.onRemove,
    this.interactive = true,
  });

  final TravelCity city;
  final Color thumbColor;
  final String subtitle;
  final VoidCallback onView;
  final VoidCallback onRemove;
  final bool interactive;

  static const Color _titleColor = AppTheme.title;
  static const Color _subtitleColor = Color(0xFF8A939C);
  static const Color _btnBg = AppTheme.primarySoft;
  static const Color _btnFg = AppTheme.accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: interactive
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
                BoxShadow(
                  color: Color(0x1A000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ]
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x1A000000),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: ColoredBox(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                flex: 7,
                child: _WishlistCityThumb(
                  city: city,
                  color: thumbColor,
                ),
              ),
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              city.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: _titleColor,
                                height: 1.15,
                              ),
                            ),
                          ),
                          if (interactive)
                            IconButton(
                              onPressed: onRemove,
                              tooltip: '取消想去',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 36,
                              ),
                              icon: const Icon(
                                Icons.star_rounded,
                                size: 26,
                                color: Color(0xFFFFC107),
                              ),
                            )
                          else
                            const Padding(
                              padding: EdgeInsets.only(top: 6, right: 6),
                              child: Icon(
                                Icons.star_rounded,
                                size: 22,
                                color: Color(0xFFFFC107),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: _subtitleColor,
                          height: 1.3,
                        ),
                      ),
                      const Spacer(),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Material(
                          color: _btnBg,
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            onTap: interactive ? onView : null,
                            borderRadius: BorderRadius.circular(999),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 9,
                              ),
                              child: Text(
                                '查看详情',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _btnFg,
                                ),
                              ),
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
      ),
    );
  }
}

class _WishlistCityThumb extends StatefulWidget {
  const _WishlistCityThumb({
    required this.city,
    required this.color,
  });

  final TravelCity city;
  final Color color;

  @override
  State<_WishlistCityThumb> createState() => _WishlistCityThumbState();
}

class _WishlistCityThumbState extends State<_WishlistCityThumb> {
  String? _networkUrl;
  bool _loadingNetwork = false;

  @override
  void initState() {
    super.initState();
    _maybeLoadNetworkCover();
  }

  @override
  void didUpdateWidget(covariant _WishlistCityThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.city.name != widget.city.name ||
        oldWidget.city.coordinate.latitude !=
            widget.city.coordinate.latitude ||
        oldWidget.city.coordinate.longitude !=
            widget.city.coordinate.longitude) {
      _networkUrl = null;
      _maybeLoadNetworkCover();
    }
  }

  Future<void> _maybeLoadNetworkCover() async {
    final String? assetPath = cityIconAssetPathForName(widget.city.name);
    if (assetPath != null || _loadingNetwork) {
      return;
    }
    _loadingNetwork = true;
    final String? url = await _fetchCoverUrl();
    if (!mounted) {
      return;
    }
    setState(() {
      _networkUrl = url;
      _loadingNetwork = false;
    });
  }

  Future<String?> _fetchCoverUrl() async {
    final String name = widget.city.name;
    final LatLng location = widget.city.coordinate;
    if (!isStandardAdminPlaceName(name)) {
      final CityGuide guide = await AmapCityGuideService.fetchPlaceGuide(
        placeName: name,
        location: location,
      );
      for (final CityAttraction attraction in guide.attractions) {
        final String? url = attraction.photoUrl;
        if (url != null && url.isNotEmpty) {
          return url;
        }
      }
    }
    return AmapCityGuideService.fetchCityCoverUrl(
      cityName: name,
      location: location,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? assetPath = cityIconAssetPathForName(widget.city.name);
    if (assetPath != null) {
      return Image.asset(
        assetPath,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => _networkOrPlaceholder(),
      );
    }
    return _networkOrPlaceholder();
  }

  Widget _networkOrPlaceholder() {
    final String? url = _networkUrl;
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() {
    return ColoredBox(
      color: widget.color,
      child: const Center(
        child: Icon(
          Icons.landscape_rounded,
          color: Colors.white,
          size: 56,
        ),
      ),
    );
  }
}
